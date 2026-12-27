import CryptoKit
import Foundation

@main
struct InboxTests {
  enum Interruption: Error { case beforeCleanup }

  static func main() throws {
    let root = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath()
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: false)
    precondition(support.resolvingSymlinksInPath().path.hasPrefix(root.path + "/"))
    let store = CheckStore()
    let inbox = root.appendingPathComponent("PendingItems")
    let fm = FileManager.default
    try fm.createDirectory(at: inbox, withIntermediateDirectories: true)
    func files() throws -> [URL] { try fm.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil) }
    let seed = root.appendingPathComponent("test-key")
    let key: SymmetricKey
    let record = root.appendingPathComponent("test-id")
    let sample = Data("Share http://example.invalid/offline-secret".utf8)
    let link = ShareInbox.Item(kind: "link", payload: sample, fileExtension: nil)
    if CommandLine.arguments[2] == "interrupt" {
      key = SymmetricKey(size: .bits256)
      try key.withUnsafeBytes { try Data($0).write(to: seed) }
      try ShareInbox.enqueue(link, directory: inbox, key: key)
      let encrypted = try Data(contentsOf: files()[0])
      precondition(encrypted.range(of: sample) == nil)
      do {
        try ShareInbox.drain(directory: inbox, key: key) { item, tag in
          let id = try store.importItem(item, tag: tag)
          try Data(id.utf8).write(to: record)
          throw Interruption.beforeCleanup
        }
        fatalError("Expected interruption")
      } catch Interruption.beforeCleanup {}
      let pending = try files()
      precondition(pending.count == 1)
      return
    }
    key = SymmetricKey(data: try Data(contentsOf: seed))
    let expected = try String(contentsOf: record, encoding: .utf8)
    try ShareInbox.enqueue(link, directory: inbox, key: key)
    var recovered: [String] = []
    try ShareInbox.drain(directory: inbox, key: key) { item, tag in
      recovered.append(try store.importItem(item, tag: tag))
    }
    let rows = try store.history()
    precondition(recovered == [expected, expected])
    precondition(rows.filter { ($0["id"] as? String) == expected }.count == 1)
    precondition(rows[0]["reason"] as? String == "http")
    let history = try Data(contentsOf: support.appendingPathComponent("Checks/checks-v1.json"))
    precondition(history.range(of: Data("offline-secret".utf8)) == nil)
    try ShareInbox.enqueue(link, directory: inbox, key: key)
    let expired = try files()[0]
    try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3700)], ofItemAtPath: expired.path)
    try Data([1,2,3]).write(to: inbox.appendingPathComponent("truncated.sealed"))
    do {
      try ShareInbox.drain(directory: inbox, key: key) { _, _ in fatalError("Unexpected item") }
      fatalError("Expected damaged item")
    } catch ShareInboxError.invalidItem {}
    let remaining = try files()
    precondition(remaining.isEmpty)
    print("Inbox PASS · encrypted staging, interrupted commit, restart, duplicate, expiry, damaged file, zero leftovers")
  }
}
