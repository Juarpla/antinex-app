import Foundation

@main
struct LinkRulesTests {
  static func main() throws {
    let shared = URL(fileURLWithPath: "../shared", isDirectory: true)
    let decoder = JSONDecoder()
    let rules = try decoder.decode(LinkRules.self,
      from: Data(contentsOf: shared.appendingPathComponent("rules/links.json")))
    let pairs = try decoder.decode([[String?]].self,
      from: Data(contentsOf: shared.appendingPathComponent("fixtures/links.json")))
    for (index, pair) in pairs.enumerated() {
      let reason = try rules.evaluate(pair[0]!)
      precondition(reason == pair[1], "failed fixture \(index)")
    }
    let messages = try decoder.decode([[String?]].self,
      from: Data(contentsOf: shared.appendingPathComponent("fixtures/messages.json")))
    for (index, pair) in messages.enumerated() {
      let reason = try rules.message(pair[0]!)
      precondition(reason == pair[1], "failed message fixture \(index)")
    }
    let oversized = try rules.message(String(repeating: "x", count: 8193))
    precondition(oversized == "partial")
    print("Swift PASS · \(messages.count) messages + size limit")
    let limit = "https://example.invalid/".padding(toLength: 4096, withPad: "a", startingAt: 0)
    let within = try rules.evaluate(limit)
    let over = try rules.evaluate(limit + "b")
    precondition(within == "none" && over == nil)
    print("Swift PASS · \(pairs.count) links + 2 size checks")
  }
}
