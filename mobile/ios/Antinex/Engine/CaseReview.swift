import Foundation
import Network
import UIKit

// Main queue owns lifecycle, network status and the single active request.
@objc final class CaseReview: NSObject, URLSessionDataDelegate, @unchecked Sendable {
  private let monitor = NWPathMonitor()
  private let endpoint: URL? = {
    guard let host = Bundle.main.object(forInfoDictionaryKey: "AntinexReviewHost") as? String else { return nil }
    #if targetEnvironment(simulator)
    if host == "localhost" { return URL(string: "http://localhost:18707/v1/case-review") }
    #endif
    guard host.range(of: #"^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+$"#, options: .regularExpression) != nil else { return nil }
    return URL(string: "https://\(host)/v1/case-review")
  }()
  private var task: URLSessionDataTask?
  private var bytes = Data()
  private var completion: ((String?, String?) -> Void)?
  private var failure: String?
  private var cancelled = false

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
    guard task == nil, UIApplication.shared.applicationState == .active, let endpoint else {
      finish(nil, "E_UNAVAILABLE")
      return
    }
    guard status() == "online" else { finish(nil, "E_OFFLINE"); return }
    guard let file = Bundle.main.url(forResource: "review", withExtension: "json"),
      let catalog = try? JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: file)),
      let summary = catalog[reason], let payload = try? JSONEncoder().encode(summary)
    else { finish(nil, "E_REVIEW"); return }
    var request = URLRequest(url: endpoint)
    request.httpMethod = "POST"
    request.httpBody = payload
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
    request.setValue("Antinex", forHTTPHeaderField: "User-Agent")
    request.setValue("*", forHTTPHeaderField: "Accept-Language")
    let config = URLSessionConfiguration.ephemeral
    config.waitsForConnectivity = false
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.httpShouldSetCookies = false
    config.urlCredentialStorage = nil
    config.timeoutIntervalForResource = 12
    config.timeoutIntervalForRequest = 12
    let session = URLSession(configuration: config, delegate: self, delegateQueue: .main)
    completion = finish
    cancelled = false
    failure = nil
    task = session.dataTask(with: request)
    task?.resume()
    session.finishTasksAndInvalidate()
  }

  @objc func cancel() {
    cancelled = true
    task?.cancel()
  }

  func urlSession(_ session: URLSession, task: URLSessionTask,
                  willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                  completionHandler: @escaping (URLRequest?) -> Void) {
    completionHandler(nil)
  }

  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                  didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
    let code = (response as? HTTPURLResponse)?.statusCode
    guard code == 200, response.mimeType == "application/json", response.expectedContentLength <= 512 else {
      failure = code == 429 ? "E_LIMIT" : "E_REVIEW"
      completionHandler(.cancel)
      return
    }
    completionHandler(.allow)
  }

  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
    guard data.count <= 512 - bytes.count else {
      failure = "E_REVIEW"
      dataTask.cancel()
      return
    }
    bytes.append(data)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    let reply = completion
    let answer = String(data: bytes, encoding: .utf8)
    bytes.removeAll()
    completion = nil
    self.task = nil
    if cancelled { reply?(nil, "E_CANCEL") }
    else if error != nil || failure != nil || answer == nil { reply?(nil, failure ?? "E_REVIEW") }
    else { reply?(answer, nil) }
  }
}
