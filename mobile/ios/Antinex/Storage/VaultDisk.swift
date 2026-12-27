import CryptoKit
import Foundation

struct VaultDisk {
  static let header = Data("AXV1".utf8)
  let file: URL

  static func local() throws -> VaultDisk {
    let fs = FileManager.default
    let base = try fs.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    var directory = base.appendingPathComponent("Vault", isDirectory: true)
    try fs.createDirectory(at: directory, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    return VaultDisk(file: directory.appendingPathComponent("vault.axv"))
  }

  func read(using key: SymmetricKey) throws -> String {
    let data: Data
    do {
      data = try Data(contentsOf: file)
    } catch CocoaError.fileReadNoSuchFile {
      return ""
    }
    guard data.starts(with: Self.header), data.count <= 1_048_608 else { throw CocoaError(.fileReadCorruptFile) }
    let box = try AES.GCM.SealedBox(combined: data.dropFirst(Self.header.count))
    let bytes = try AES.GCM.open(box, using: key, authenticating: Self.header)
    guard let value = String(data: bytes, encoding: .utf8), !value.isEmpty else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return value
  }

  func save(_ value: String, using key: SymmetricKey) throws {
    let bytes = Data(value.utf8)
    guard !bytes.isEmpty, bytes.count <= 1_048_576 else { throw CocoaError(.fileWriteOutOfSpace) }
    let box = try AES.GCM.seal(bytes, using: key, authenticating: Self.header)
    guard let sealed = box.combined else { throw CocoaError(.fileWriteUnknown) }
    try (Self.header + sealed).write(to: file, options: [.atomic, .completeFileProtection])
  }
}
