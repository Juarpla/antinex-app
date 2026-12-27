import CryptoKit
import LocalAuthentication
import Security
import UIKit
import UniformTypeIdentifiers
import UserNotifications

private enum VaultKey {
  enum Failure: Error { case missing, denied }

  static func load(_ context: LAContext, disk: VaultDisk) throws -> SymmetricKey {
    // The host's default Keychain access group is private to the main app.
    let identity: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.antinex.private-vault",
      kSecAttrAccount as String: "v1",
      kSecAttrSynchronizable as String: false,
    ]
    var query = identity
    query[kSecReturnData as String] = true
    query[kSecUseAuthenticationContext as String] = context
    var existing: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &existing)
    if status == errSecSuccess, let data = existing as? Data, data.count == 32 {
      return SymmetricKey(data: data)
    }
    guard status == errSecItemNotFound else { throw Failure.denied }
    guard !FileManager.default.fileExists(atPath: disk.file.path) else { throw Failure.missing }
    guard let acl = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                     .userPresence, nil) else { throw Failure.denied }
    let key = SymmetricKey(size: .bits256)
    var attributes = identity
    attributes[kSecAttrAccessControl as String] = acl
    attributes[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
    guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else { throw Failure.denied }
    return key
  }
}

@objc final class VaultStore: NSObject, UIDocumentPickerDelegate {
  static let shared = VaultStore()
  private struct Session {
    let token = UUID().uuidString
    let disk: VaultDisk
    let key: SymmetricKey
    let expires = ProcessInfo.processInfo.systemUptime + 300
  }

  private let queue = DispatchQueue(label: "com.antinex.vault")
  private var session: Session?
  private var pending: LAContext?
  private var picked: ((String?, String?) -> Void)?

  // All public entries are dispatched on main. Only the serial queue handles keys.
  @objc static func instance() -> VaultStore { shared }

  @objc func lock() {
    pending?.invalidate()
    pending = nil
    queue.sync { session = nil }
  }

  @objc func unlock(_ reason: String, completion: @escaping (NSDictionary?, String?) -> Void) {
    guard pending == nil, picked == nil else { completion(nil, "E_BUSY"); return }
    lock()
    let context = LAContext()
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
      completion(nil, "E_SETUP"); return
    }
    pending = context
    context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, error in
      DispatchQueue.main.async {
        guard self.pending === context else { completion(nil, "E_CANCEL"); return }
        guard ok else {
          self.pending = nil
          let code = (error as? LAError)?.code
          completion(nil, code == .userCancel || code == .systemCancel || code == .appCancel ? "E_CANCEL" : "E_ACCESS")
          return
        }
        self.queue.async {
          do {
            let disk = try VaultDisk.local()
            let key = try VaultKey.load(context, disk: disk)
            let payload = try disk.read(using: key)
            let active = Session(disk: disk, key: key)
            let token = active.token
            self.session = active
            self.queue.asyncAfter(deadline: .now() + 300) {
              if self.session?.token == token { self.session = nil }
            }
            DispatchQueue.main.async {
              guard self.pending === context, UIApplication.shared.applicationState != .background else {
                completion(nil, "E_CANCEL"); return
              }
              self.pending = nil
              context.invalidate()
              completion(["token": token, "payload": payload], nil)
            }
          } catch {
            DispatchQueue.main.async {
              if self.pending === context { self.pending = nil }
              context.invalidate()
              completion(nil, error is VaultKey.Failure && (error as? VaultKey.Failure) == .missing ? "E_KEY" : "E_ACCESS")
            }
          }
        }
      }
    }
  }

  @objc func save(_ token: String, payload: String, completion: @escaping (String?) -> Void) {
    queue.async {
      guard let current = self.session, current.token == token,
            ProcessInfo.processInfo.systemUptime < current.expires else {
        completion("E_LOCKED"); return
      }
      do {
        try current.disk.save(payload, using: current.key)
        completion(nil)
      } catch {
        completion("E_WRITE")
      }
    }
  }

  @objc func review(_ completion: @escaping (NSDictionary) -> Void) {
    let secured = LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let enabled = [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
      completion(["secured": secured, "notifications": enabled])
    }
  }

  @objc func pickText(_ completion: @escaping (String?, String?) -> Void) {
    guard picked == nil, pending == nil, queue.sync(execute: { session == nil }),
      let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive }),
      let host = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController,
      host.presentedViewController == nil else { completion(nil, "E_BUSY"); return }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.plainText], asCopy: false)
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
    queue.async {
      do {
        guard let url = urls.first, url.isFileURL else { throw CocoaError(.fileReadUnknown) }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, let count = info.fileSize, (1...65536).contains(count)
        else { throw CocoaError(.fileReadTooLarge) }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let bytes = try file.read(upToCount: 65537), bytes.count == count,
          let text = String(data: bytes, encoding: .utf8), !text.contains("\0"),
          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { throw CocoaError(.fileReadCorruptFile) }
        callback(text, nil)
      } catch { callback(nil, "E_FILE") }
    }
  }
}
