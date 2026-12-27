import Foundation
import Network
import DeviceCheck
import CryptoKit
import UIKit

// Main queue owns lifecycle, network status and the single active request.
@objc final class CaseReview: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  private let monitor = NWPathMonitor()
  private let endpoint: URL? = {
    guard let host = Bundle.main.object(forInfoDictionaryKey: "AntinexReviewHost") as? String else { return nil }
    #if targetEnvironment(simulator)
    if host == "localhost" { return URL(string: "http://localhost:18707/v1/case-review") }
    #endif
    guard host.range(of: #"^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+$"#, options: .regularExpression) != nil else { return nil }
    return URL(string: "https://\(host)/v1/case-review")
  }()
  private var work: Task<Void, Never>?
  private enum Issue: String, Error {
    case auth = "E_AUTH", network = "E_REVIEW", quota = "E_DAILY", rate = "E_LIMIT"
    case offline = "E_OFFLINE", stopped = "E_CANCEL"
  }
  private struct Challenge: Decodable { let nonce: String; let enroll: Bool }
  private struct Installation: Codable { let key: String; var attested: Bool }

  override init() {
    super.init()
    if endpoint != nil { monitor.start(queue: .main) }
    NotificationCenter.default.addObserver(self, selector: #selector(cancel),
      name: UIApplication.willResignActiveNotification, object: nil)
  }
  deinit { monitor.cancel() }

  @objc func status() -> String {
    guard endpoint != nil else { return "disabled" }
    return monitor.currentPath.status == .satisfied ? "online" : "offline"
  }

  @objc func request(_ reason: String, finish: @escaping (String?, String?) -> Void) {
    guard work == nil, UIApplication.shared.applicationState == .active, let endpoint else {
      finish(nil, "E_UNAVAILABLE")
      return
    }
    work = Task { @MainActor in
      defer { work = nil }
      do {
        try ready()
        guard let file = Bundle.main.url(forResource: "review", withExtension: "json") else { throw Issue.network }
        let catalog = try JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: file))
        guard let summary = catalog[reason] else { throw Issue.network }
        let payload = try JSONEncoder().encode(summary)
        let data = try await review(endpoint, payload)
        try ready()
        finish(String(data: data, encoding: .utf8), nil)
      } catch {
        let code: Issue = Task.isCancelled ? .stopped : ((error as? Issue) ?? .network)
        finish(nil, code.rawValue)
      }
    }
  }

  @objc func cancel() { work?.cancel() }

  @MainActor private func ready() throws {
    guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { throw Issue.stopped }
    guard status() == "online" else { throw Issue.offline }
  }

  @MainActor private func review(_ url: URL, _ body: Data) async throws -> Data {
    #if targetEnvironment(simulator)
    if url.host == "localhost" { return try await post(url, body, [:]) }
    #endif
    let service = DCAppAttestService.shared
    guard service.isSupported else { throw Issue.auth }
    var folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true).appendingPathComponent("Review", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var attributes = URLResourceValues()
    attributes.isExcludedFromBackup = true
    try folder.setResourceValues(attributes)
    let file = folder.appendingPathComponent("key-v1")
    func save(_ record: Installation) throws {
      try JSONEncoder().encode(record).write(to: file, options: [.atomic, .completeFileProtection])
    }

    var record: Installation
    if FileManager.default.fileExists(atPath: file.path) {
      record = try JSONDecoder().decode(Installation.self, from: Data(contentsOf: file))
    } else {
      do { record = Installation(key: try await service.generateKey(), attested: false) }
      catch { throw Issue.auth }
      try save(record)
    }
    let id = record.key.replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    var headers = ["X-Antinex-Platform": "ios", "X-Antinex-Installation": id]
    let start = url.deletingLastPathComponent().appendingPathComponent("review-challenge")
    let data = try await post(start, Data(), headers)
    let challenge = try JSONDecoder().decode(Challenge.self, from: data)
    guard challenge.nonce.range(of: #"^[A-Za-z0-9_-]{43}$"#, options: .regularExpression) != nil else {
      throw Issue.auth
    }
    // A successful attestation is one-time. If the server expired the key,
    // generate another only on the next explicit request.
    if challenge.enroll && record.attested {
      try FileManager.default.removeItem(at: file)
      throw Issue.auth
    }
    var input = Data("antinex-review-v1\nios\n\(id)\n\(challenge.nonce)\n".utf8)
    input.append(body)
    let hash = Data(SHA256.hash(data: input))
    try ready()
    let proof: Data
    do {
      if challenge.enroll {
        proof = try await service.attestKey(record.key, clientDataHash: hash)
        record.attested = true
        try save(record)
      } else {
        proof = try await service.generateAssertion(record.key, clientDataHash: hash)
      }
    } catch {
      if (error as? DCError)?.code == .invalidKey { try? FileManager.default.removeItem(at: file) }
      throw Issue.auth
    }
    headers["X-Antinex-Nonce"] = challenge.nonce
    headers["X-Antinex-Proof"] = proof.base64EncodedString()
    return try await post(url, body, headers)
  }

  @MainActor private func post(_ url: URL, _ payload: Data, _ headers: [String: String]) async throws -> Data {
    try ready()
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.httpBody = payload
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
    request.setValue("Antinex", forHTTPHeaderField: "User-Agent")
    request.setValue("*", forHTTPHeaderField: "Accept-Language")
    for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
    let config = URLSessionConfiguration.ephemeral
    config.waitsForConnectivity = false
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.httpShouldSetCookies = false
    config.urlCredentialStorage = nil
    config.timeoutIntervalForResource = 18
    config.timeoutIntervalForRequest = 18
    let session = URLSession(configuration: config, delegate: self, delegateQueue: .main)
    defer { session.invalidateAndCancel() }
    let (stream, response) = try await session.bytes(for: request)
    guard let http = response as? HTTPURLResponse else { throw Issue.network }
    if http.statusCode == 429 {
      throw http.value(forHTTPHeaderField: "X-Antinex-Limit") == "daily" ? Issue.quota : Issue.rate
    }
    if [401, 403].contains(http.statusCode) { throw Issue.auth }
    guard http.statusCode == 200, http.mimeType == "application/json", http.expectedContentLength <= 512
      else { throw Issue.network }
    var data = Data()
    for try await byte in stream {
      guard data.count < 512 else { throw Issue.network }
      data.append(byte)
    }
    return data
  }

  func urlSession(_ session: URLSession, task: URLSessionTask,
                  willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                  completionHandler: @escaping (URLRequest?) -> Void) {
    completionHandler(nil)
  }
}
