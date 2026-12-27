import Foundation

// Run twice in an isolated test home. A separate process must read the same data.
@main
struct CheckStoreTests {
  static func main() throws {
    let root = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath()
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: false)
    precondition(support.resolvingSymlinksInPath().path.hasPrefix(root.path + "/"))
    let store = CheckStore()
    if CommandLine.arguments[2] == "write" {
      for _ in 0..<50 { _ = try store.verify("https://example.invalid/") }
      let item = try store.verify("http://example.invalid/h1-private")
      try JSONSerialization.data(withJSONObject: item).write(to: root.appendingPathComponent("expected"))
    } else {
      let items = try store.history()
      let expected = try JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent("expected"))) as! NSDictionary
      precondition(items.count == 50 && expected.isEqual(to: items[0]))
      precondition(Set(items[0].keys) == ["id", "createdAt", "reason", "version"])
      precondition(items[0]["reason"] as? String == "http")
      print("Swift PASS · persisted after restart · 50 checks")
    }
  }
}
