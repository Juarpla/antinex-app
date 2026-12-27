import CryptoKit
import Foundation
import UIKit

private struct Package: Decodable {
  let version: String
  let url: URL
  let bytes: Int64
  let sha256: String

  func destination() throws -> URL {
    let manager = FileManager.default
    var root = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                               appropriateFor: nil, create: true).appendingPathComponent("Assistant")
    try manager.createDirectory(at: root, withIntermediateDirectories: true)
    var attributes = URLResourceValues()
    attributes.isExcludedFromBackup = true
    try root.setResourceValues(attributes)
    return root.appendingPathComponent(version + ".gguf")
  }

  func matches(_ file: URL, ticket: UInt64) throws -> Bool {
    guard try file.resourceValues(forKeys: [.fileSizeKey]).fileSize == Int(bytes) else { return false }
    var hash = SHA256()
    let stream = try FileHandle(forReadingFrom: file)
    defer { try? stream.close() }
    while ticket == antinex_ticket() {
      guard let data = try stream.read(upToCount: 262144), !data.isEmpty else { break }
      hash.update(data: data)
    }
    return ticket == antinex_ticket() && hash.finalize().map { String(format: "%02x", $0) }.joined() == sha256
  }
}

// The bridge, lifecycle callbacks and download state run on the main queue.
// Digest verification and the CPU session run on a private serial worker.
@objc final class LocalAssistant: NSObject {
  private let worker = DispatchQueue(label: "com.antinex.assistant", qos: .userInitiated)
  private let package: Package? = {
    guard let info = Bundle.main.url(forResource: "assistant", withExtension: "json") else { return nil }
    return try? JSONDecoder().decode(Package.self, from: Data(contentsOf: info))
  }()
  private var failure: String?
  private var download: URLSessionDownloadTask?
  private var cancelled = false
  private var active = false

  override init() {
    super.init()
    NotificationCenter.default.addObserver(self, selector: #selector(stop),
      name: UIApplication.willResignActiveNotification, object: nil)
  }

  @objc func status() -> [String: Any] {
    guard let package, let url = try? package.destination() else {
      return ["state": "unsupported", "version": "", "percent": 0]
    }
    let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
    let state = download != nil ? "downloading" : failure ??
      (size == nil ? "missing" : size == Int(package.bytes) ? "ready" : "invalid")
    return ["state": state, "version": package.version,
            "percent": min(100, max(0, download?.countOfBytesReceived ?? 0) * 100 / package.bytes)]
  }

  @objc func install(_ finish: @escaping (Bool) -> Void) {
    guard download == nil, !active, let package, let file = try? package.destination()
    else { finish(false); return }
    let prior = failure
    failure = nil
    cancelled = false
    let config = URLSessionConfiguration.ephemeral
    config.httpCookieStorage = nil
    config.urlCache = nil
    config.timeoutIntervalForResource = 900
    let session = URLSession(configuration: config)
    let token = antinex_ticket()
    let task = session.downloadTask(with: package.url) { temp, response, error in
      // URLSession deletes its temporary file when this completion handler returns.
      let http = response as? HTTPURLResponse
      let valid = error == nil && http?.statusCode == 200 && http?.url?.scheme == "https"
        && temp.map { (try? package.matches($0, ticket: token)) == true } == true
      DispatchQueue.main.sync {
        defer { self.download = nil; finish(self.failure == nil) }
        guard !self.cancelled else { self.failure = prior; return }
        guard valid, let temp else {
          self.failure = error != nil || http?.statusCode != 200 ? "failed" : "invalid"
          return
        }
        do {
          try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: temp.path)
          if FileManager.default.fileExists(atPath: file.path) {
            _ = try FileManager.default.replaceItemAt(file, withItemAt: temp)
          } else {
            try FileManager.default.moveItem(at: temp, to: file)
          }
        } catch { self.failure = "failed" }
      }
    }
    download = task
    task.resume()
    session.finishTasksAndInvalidate()
  }

  @objc func cancelInstall() {
    guard let download else { return }
    cancelled = true
    antinex_stop()
    download.cancel()
  }

  @objc func remove() -> Bool {
    guard !active, download == nil, let file = try? package?.destination() else { return false }
    do {
      if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
      failure = nil
      return true
    } catch { return false }
  }

  @objc func stop() { if active { antinex_stop() } }

  @objc func assist(_ reason: String, locale: String, finish: @escaping (String?, String?) -> Void) {
    guard UIApplication.shared.applicationState == .active, !active, download == nil,
          let package, let file = try? package.destination() else { finish(nil, "E_BUSY"); return }
    active = true
    let token = antinex_ticket()
    worker.async {
      let valid = (try? package.matches(file, ticket: token)) == true
      var result: String?
      if valid, let answer = antinex_explain(file.path, reason, locale == "es-419" ? 1 : 0, token, nil) {
        result = String(cString: answer)
      }
      let message = result
      DispatchQueue.main.async {
        self.active = false
        guard token == antinex_ticket() else { finish(nil, "E_CANCEL"); return }
        if !valid { self.failure = "invalid" }
        finish(message, message == nil ? "E_ASSIST" : nil)
      }
    }
  }
}
