import AuthenticationServices
import Network
import Security
import UIKit

// Only the account label and local network state cross the JS bridge.
@objc
final class Accounts: NSObject, ASWebAuthenticationPresentationContextProviding,
  URLSessionTaskDelegate, @unchecked Sendable
{
  private let monitor = NWPathMonitor()
  private var browser: ASWebAuthenticationSession?
  private var anchor: UIWindow?
  private var busy = false
  private struct Session: Codable {
    let provider: String
    let email: String?
    let session: String
    let expires: TimeInterval
  }
  private struct Start: Decodable {
    let proof: String
    let url: URL
  }
  private struct Removed: Decodable { let deleted: Bool }
  private enum Issue: String, Error {
    case unavailable = "E_ACCOUNT"
    case offline = "E_OFFLINE"
    case cancelled = "E_CANCEL"
    case expired = "E_EXPIRED"
    case limit = "E_LIMIT"
  }
  private let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.antinex.login.v1",
    kSecAttrAccount as String: "session",
  ]
  override init() {
    super.init()
    monitor.start(queue: .main)
  }
  deinit { monitor.cancel() }

  private func clear() throws {
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else { throw Issue.unavailable }
  }
  private func read() throws -> Session? {
    var params = query
    params[kSecReturnData as String] = true
    var item: CFTypeRef?
    let result = SecItemCopyMatching(params as CFDictionary, &item)
    if result == errSecItemNotFound { return nil }
    guard result == errSecSuccess, let data = item as? Data else { throw Issue.unavailable }
    let value = try JSONDecoder().decode(Session.self, from: data)
    if value.expires <= Date().timeIntervalSince1970 {
      try clear()
      return nil
    }
    return value
  }
  private func store(_ session: Session) throws {
    var params = query
    params[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    params[kSecValueData as String] = try JSONEncoder().encode(session)
    let status = SecItemAdd(params as CFDictionary, nil)
    if status == errSecDuplicateItem {
      guard
        SecItemUpdate(
          query as CFDictionary,
          [kSecValueData as String: try JSONEncoder().encode(session)] as CFDictionary)
          == errSecSuccess
      else { throw Issue.unavailable }
    } else if status != errSecSuccess {
      throw Issue.unavailable
    }
  }

  @MainActor private func snapshot(_ session: Session?) -> NSDictionary {
    [
      "provider": session?.provider ?? "", "email": session?.email ?? "",
      "online": monitor.currentPath.status == .satisfied,
    ]
  }

  @objc(perform:finish:) func perform(
    _ action: String, finish: @escaping (NSDictionary?, String?) -> Void
  ) {
    Task { @MainActor in
      guard !busy else {
        finish(nil, "E_BUSY")
        return
      }
      busy = true
      defer { busy = false }
      do {
        let saved = try read()
        if action == "status" {
          finish(snapshot(saved), nil)
          return
        }
        if action == "me", let saved {
          let data = try await post("me", [:], saved.session)
          guard let profile = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            profile["provider"] as? String == saved.provider
          else { throw Issue.unavailable }
          let fresh = Session(
            provider: saved.provider, email: profile["email"] as? String,
            session: saved.session, expires: saved.expires)
          try store(fresh)
          finish(snapshot(fresh), nil)
          return
        }
        if action == "logout" {
          try clear()
          finish(snapshot(nil), nil)
          if let token = saved?.session, monitor.currentPath.status == .satisfied {
            Task { _ = try? await post("logout", [:], token) }
          }
          return
        }
        let deleting = action == "delete"
        guard deleting == (saved != nil), deleting || ["apple", "google"].contains(action) else {
          throw Issue.unavailable
        }
        let provider = saved?.provider ?? action
        let startData = try await post(deleting ? "delete-start" : "start", ["provider": provider], saved?.session)
        let start = try JSONDecoder().decode(Start.self, from: startData)
        guard start.url.scheme == "https",
          start.url.host == (provider == "apple" ? "appleid.apple.com" : "accounts.google.com")
        else { throw Issue.unavailable }
        let ticket = try await authenticate(start.url)
        let result = try await post(
          deleting ? "delete-finish" : "finish", ["proof": start.proof, "ticket": ticket], saved?.session)
        if deleting {
          guard try JSONDecoder().decode(Removed.self, from: result).deleted else {
            throw Issue.unavailable
          }
          try clear()
          finish(snapshot(nil), nil)
        } else {
          let session = try JSONDecoder().decode(Session.self, from: result)
          guard session.provider == provider, session.session.count == 43 else {
            throw Issue.unavailable
          }
          try store(session)
          finish(snapshot(session), nil)
        }
      } catch { finish(nil, (error as? Issue)?.rawValue ?? "E_ACCOUNT") }
    }
  }

  @MainActor private func authenticate(_ url: URL) async throws -> String {
    anchor =
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first {
        $0.activationState == .foregroundActive
      }?.keyWindow
    guard anchor != nil else { throw Issue.cancelled }
    defer {
      browser = nil
      anchor = nil
    }
    return try await withCheckedThrowingContinuation { continuation in
      let auth = ASWebAuthenticationSession(url: url, callbackURLScheme: "com.antinex.login") {
        response, error in
        guard let response, error == nil, response.host == "return",
          response.lastPathComponent.count == 43,
          response.absoluteString == "com.antinex.login://return/" + response.lastPathComponent
        else {
          continuation.resume(throwing: Issue.cancelled)
          return
        }
        continuation.resume(returning: response.lastPathComponent)
      }
      auth.presentationContextProvider = self
      auth.prefersEphemeralWebBrowserSession = true
      browser = auth
      if !auth.start() { continuation.resume(throwing: Issue.unavailable) }
    }
  }
  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    anchor!
  }

  private func post(_ path: String, _ body: [String: String], _ token: String?) async throws -> Data
  {
    guard monitor.currentPath.status == .satisfied else { throw Issue.offline }
    let url = URL(string: "https://antinex-api.juarpla.workers.dev/v1/account/" + path)!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
    request.httpBody = try JSONEncoder().encode(body)
    let config = URLSessionConfiguration.ephemeral
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.timeoutIntervalForResource = 19
    let client = URLSession(configuration: config, delegate: self, delegateQueue: .main)
    defer { client.invalidateAndCancel() }
    let (body, response) = try await client.data(for: request)
    guard let status = (response as? HTTPURLResponse)?.statusCode else { throw Issue.unavailable }
    if status == 401 {
      if token != nil && path != "logout" { try clear() }
      throw Issue.expired
    }
    if status == 429 { throw Issue.limit }
    guard status == 200, body.count <= 8192 else { throw Issue.unavailable }
    return body
  }
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}
