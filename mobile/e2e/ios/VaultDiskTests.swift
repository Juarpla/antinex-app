import CryptoKit
import Foundation

@main
struct VaultDiskTests {
  static func main() throws {
    let disk = VaultDisk(file: URL(fileURLWithPath: CommandLine.arguments[1]))
    let key = SymmetricKey(size: .bits256)
    let sample = "DummyRecordH2"
    try disk.save(sample, using: key)
    let stored = try Data(contentsOf: disk.file)
    precondition(stored.range(of: Data(sample.utf8)) == nil)
    let reopened = VaultDisk(file: disk.file)
    let recovered = try reopened.read(using: key)
    precondition(recovered == sample)
    let separateKey = SymmetricKey(size: .bits256)
    precondition((try? reopened.read(using: separateKey)) == nil)
    do {
      try reopened.save(String(repeating: "a", count: 1_048_577), using: key)
      fatalError("Unexpected write")
    } catch CocoaError.fileWriteOutOfSpace {}
    let unchanged = try Data(contentsOf: disk.file)
    precondition(stored == unchanged)
    try stored.dropLast().write(to: disk.file)
    precondition((try? reopened.read(using: key)) == nil)
    print("Vault PASS · restore, isolated key, storage limit, truncated file")
  }
}
