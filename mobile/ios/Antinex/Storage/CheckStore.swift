import Foundation
#if os(iOS)
import UserNotifications
import UIKit
import UniformTypeIdentifiers
#endif

private struct Check: Codable {
  let id: String
  let createdAt: Double
  let reason: String
  let version: String

  var source: String?
  var tag: String?

  var fields: [String: Any] {
    var row: [String: Any] = ["id": id, "createdAt": createdAt, "reason": reason, "version": version]
    row["source"] = source
    return row
  }
}

@objc final class CheckStore: NSObject {
  private static let queue = DispatchQueue(label: "com.antinex.checks")

  private func file() throws -> URL {
    let manager = FileManager.default
    let root = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                               appropriateFor: nil, create: true)
    var folder = root.appendingPathComponent("Checks", isDirectory: true)
    try manager.createDirectory(at: folder, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try folder.setResourceValues(values)
    return folder.appendingPathComponent("checks-v1.json")
  }

  private func read(_ url: URL) throws -> [Check] {
    do {
      return try JSONDecoder().decode([Check].self, from: Data(contentsOf: url))
    } catch CocoaError.fileReadNoSuchFile {
      return []
    }
  }

  @objc func history() throws -> [[String: Any]] {
    try Self.queue.sync { try read(file()).map(\.fields) }
  }

  private func rules() throws -> LinkRules {
    guard let url = Bundle.main.url(forResource: "links", withExtension: "json")
    else { throw CocoaError(.fileReadNoSuchFile) }
    return try JSONDecoder().decode(LinkRules.self, from: Data(contentsOf: url))
  }

  private func save(_ reason: String, version: String, source: String? = nil,
                    tag: String? = nil) throws -> Check {
    let target = try file()
    let previous = try read(target)
    let now = floor(Date().timeIntervalSince1970 * 1000)
    if let tag, let existing = previous.first(where: {
      $0.tag == tag && $0.version == version && (0...3600000).contains(now - $0.createdAt)
    }) { return existing }
    let check = Check(id: UUID().uuidString, createdAt: now, reason: reason, version: version,
                      source: source, tag: tag)
    let items = [check] + previous.prefix(49)
    try JSONEncoder().encode(items).write(to: target, options: [.atomic, .completeFileProtection])
    #if os(iOS)
    if source == "share" && ["http", "ip", "userinfo"].contains(reason) { Self.alert(check.id) }
    #endif
    return check
  }

  @objc func verify(_ input: String) throws -> [String: Any] {
    try Self.queue.sync {
      let rules = try rules()
      guard let reason = try rules.evaluate(input) else {
        throw NSError(domain: "com.antinex.invalid-link", code: 1)
      }
      return try save(reason, version: rules.version).fields
    }
  }

  @objc func verifyText(_ input: String) throws -> [String: Any] {
    try Self.queue.sync {
      guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, input.utf8.count <= 8192 else {
        throw NSError(domain: "com.antinex.invalid-text", code: 1)
      }
      let result = try TextClassifier.analyze(input, rules: rules())
      return try save(result.reason, version: result.version, source: "message").fields
    }
  }

  func importItem(_ item: ShareInbox.Item, tag: String) throws -> String {
    if item.kind == "audio" {
      return try checkAudio(item.payload, tag: tag).id
    }
    return try Self.queue.sync {
      let rules = try rules()
      let result = try TextClassifier.analyze(String(decoding: item.payload, as: UTF8.self), rules: rules)
      return try save(result.reason, version: result.version, source: "share", tag: tag).id
    }
  }

  private func checkAudio(_ input: Data, tag: String?) throws -> Check {
    let result = AudioClassifier.analyze(input)
    return try Self.queue.sync {
      try save(result.reason, version: result.version, source: tag == nil ? "file" : "audio", tag: tag)
    }
  }

  #if os(iOS)
  private var picked: (([String: Any]?, String?) -> Void)?
  #endif
  private static let imports = DispatchQueue(label: "com.antinex.imports")
  @objc func syncInbox(_ completion: @escaping (String?) -> Void) {
    Self.imports.async {
      do {
        var latest = ""
        try ShareInbox.consume { item, tag in latest = try self.importItem(item, tag: tag) }
        completion(latest)
      } catch { completion(nil) }
    }
  }

  #if os(iOS)
  private static func alert(_ id: String) {
    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      guard [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus) else { return }
      let locale = UserDefaults.standard.string(forKey: "language") ?? Locale.preferredLanguages.first ?? "en"
      let es = locale.hasPrefix("es")
      let content = UNMutableNotificationContent()
      content.title = es ? "Riesgo detectado en un enlace" : "Risk detected in a link"
      content.body = es ? "Revisa el hallazgo en el historial de Antinex." : "Review the finding in Antinex history."
      center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil), withCompletionHandler: nil)
    }
  }
  #endif
}

#if os(iOS)
extension CheckStore: UIDocumentPickerDelegate {
  @objc func pickAudio(_ completion: @escaping ([String: Any]?, String?) -> Void) {
    guard picked == nil,
          let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
          var host = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
    else { completion(nil, "E_FILE"); return }
    while let modal = host.presentedViewController { host = modal }
    guard !host.isBeingDismissed, host.view.window != nil else { completion(nil, "E_FILE"); return }
    let types = ["opus", "oga", "ogg"].compactMap { UTType(filenameExtension: $0) }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.audio] + types, asCopy: false)
    picker.delegate = self
    picker.modalPresentationStyle = .fullScreen
    picked = completion
    host.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let callback = picked
    picked = nil
    callback?(nil, "E_CANCEL")
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let callback = picked else { return }
    picked = nil
    Self.imports.async {
      guard let url = urls.first, url.isFileURL else { callback(nil, "E_FILE"); return }
      let access = url.startAccessingSecurityScopedResource()
      defer { if access { url.stopAccessingSecurityScopedResource() } }
      guard let item = try? ShareInbox.readAudio(url, typedAsAudio: true) else {
        callback(nil, "E_FILE")
        return
      }
      do { callback(try self.checkAudio(item.payload, tag: nil).fields, nil) }
      catch { callback(nil, "E_LOCAL") }
    }
  }
}
#endif
