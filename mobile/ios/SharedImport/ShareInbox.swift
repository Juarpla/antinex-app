import CryptoKit
import Foundation
import Security

enum ShareInboxError: Error {
  case unavailable
  case invalidItem
  case tooLarge
  case keychain(OSStatus)
}

enum ShareInbox {
  static let maxAudioBytes = 8 * 1024 * 1024

  private static let groupID = "group.com.antinex"
  private static let lifetime: TimeInterval = 60 * 60
  private static let supportedAudioExtensions: Set<String> = [
    "aac", "aif", "aiff", "caf", "flac", "m4a", "mp3", "oga", "ogg", "opus", "wav",
  ]

  struct Item: Codable {
    let kind: String
    let payload: Data
    let fileExtension: String?
  }

  static func stageLink(_ url: URL) throws {
    guard let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
      let host = url.host, !host.isEmpty else {
      throw ShareInboxError.invalidItem
    }

    let payload = Data(url.absoluteString.utf8)
    guard payload.count <= 4096 else { throw ShareInboxError.tooLarge }
    try stage(Item(kind: "link", payload: payload, fileExtension: nil))
  }

  static func readAudio(_ url: URL, typedAsAudio: Bool) throws -> Item {
    let extensionName = url.pathExtension.lowercased()
    let properties = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    guard typedAsAudio || supportedAudioExtensions.contains(extensionName),
      properties.isRegularFile == true, let size = properties.fileSize, size > 0 else {
      throw ShareInboxError.invalidItem
    }
    guard size <= maxAudioBytes else { throw ShareInboxError.tooLarge }

    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    guard let payload = try file.read(upToCount: maxAudioBytes + 1), payload.count == size else {
      throw ShareInboxError.invalidItem
    }

    let safeExtension = supportedAudioExtensions.contains(extensionName) ? extensionName : nil
    return Item(kind: "audio", payload: payload, fileExtension: safeExtension)
  }

  static func stageAudio(_ url: URL, typedAsAudio: Bool) throws {
    try stage(readAudio(url, typedAsAudio: typedAsAudio))
  }

  static func stageText(_ text: String) throws {
    let data = Data(text.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
    guard !data.isEmpty else { throw ShareInboxError.invalidItem }
    guard data.count <= 8192 else { throw ShareInboxError.tooLarge }
    try stage(Item(kind: "link", payload: data, fileExtension: nil))
  }

  private static func stage(_ item: Item) throws {
    try enqueue(item, directory: inboxDirectory(), key: inboxKey())
  }

  static func enqueue(_ item: Item, directory: URL, key: SymmetricKey) throws {
    guard try currentItems(in: directory).count < 12 else { throw ShareInboxError.unavailable }
    let contents = try JSONEncoder().encode(item)
    let sealed = try AES.GCM.seal(contents, using: key)
    guard let bytes = sealed.combined else { throw ShareInboxError.unavailable }
    let destination = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension("sealed")
    try bytes.write(to: destination, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }

  static func consume(_ commit: (Item, String) throws -> Void) throws {
    let directory = try inboxDirectory()
    if try currentItems(in: directory).isEmpty { return }
    try drain(directory: directory, key: inboxKey(), commit)
  }

  // The atomic history write comes before deletion. A retry has the same per-installation tag.
  static func drain(directory: URL, key: SymmetricKey, _ commit: (Item, String) throws -> Void) throws {
    let tagKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: key, info: Data("intake-v1".utf8), outputByteCount: 32)
    var damaged = false
    for url in try currentItems(in: directory).reversed() {
      let item: Item
      do {
        guard let length = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              length > 0, length < 12 * 1024 * 1024 else { throw ShareInboxError.invalidItem }
        let box = try AES.GCM.SealedBox(combined: Data(contentsOf: url))
        item = try JSONDecoder().decode(Item.self, from: AES.GCM.open(box, using: key))
        guard ["audio", "link"].contains(item.kind), !item.payload.isEmpty,
              item.payload.count <= (item.kind == "audio" ? maxAudioBytes : 8192) else {
          throw ShareInboxError.invalidItem
        }
      } catch let error as CocoaError {
        // Temporary file protection and I/O errors must leave the envelope available for retry.
        throw error
      } catch {
        try FileManager.default.removeItem(at: url)
        damaged = true
        continue
      }
      var mac = HMAC<SHA256>(key: tagKey)
      mac.update(data: Data(item.kind.utf8))
      mac.update(data: item.payload)
      try commit(item, Data(mac.finalize()).base64EncodedString())
      try FileManager.default.removeItem(at: url)
    }
    if damaged { throw ShareInboxError.invalidItem }
  }

  private static func inboxDirectory() throws -> URL {
    guard let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) else {
      throw ShareInboxError.unavailable
    }

    var directory = group.appendingPathComponent("ShareInbox", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    return directory
  }

  private static func currentItems(in directory: URL) throws -> [URL] {
    let resources: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey]
    let files = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: Array(resources), options: [.skipsHiddenFiles]
    )

    let expiry = Date().addingTimeInterval(-lifetime)
    var readable: [(URL, Date)] = []
    for file in files where file.pathExtension == "sealed" {
      guard let values = try? file.resourceValues(forKeys: resources),
        values.isRegularFile == true, let modified = values.contentModificationDate else { continue }
      if modified < expiry {
        try FileManager.default.removeItem(at: file)
      } else {
        readable.append((file, modified))
      }
    }
    return readable.sorted { $0.1 > $1.1 }.map { $0.0 }
  }

  private static func inboxKey() throws -> SymmetricKey {
    let identity: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.antinex.share-inbox",
      kSecAttrAccount as String: "v1",
      kSecAttrAccessGroup as String: groupID,
    ]
    var query = identity
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    query[kSecReturnData as String] = true

    var existing: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &existing)
    if status == errSecSuccess, let data = existing as? Data, data.count == 32 {
      return SymmetricKey(data: data)
    }
    guard status == errSecItemNotFound else { throw ShareInboxError.keychain(status) }

    let key = SymmetricKey(size: .bits256)
    var attributes = identity
    attributes[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    let added = SecItemAdd(attributes as CFDictionary, nil)
    if added == errSecDuplicateItem {
      var concurrent: CFTypeRef?
      let read = SecItemCopyMatching(query as CFDictionary, &concurrent)
      guard read == errSecSuccess, let data = concurrent as? Data, data.count == 32 else {
        throw ShareInboxError.keychain(read)
      }
      return SymmetricKey(data: data)
    }
    guard added == errSecSuccess else { throw ShareInboxError.keychain(added) }
    return key
  }
}
