import Foundation

@main
struct TextTests {
  static func main() throws {
    let root = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath()
    let store = CheckStore()
    let decoder = JSONDecoder()
    let fixtures = try decoder.decode([[String]].self, from: Data(contentsOf:
      URL(fileURLWithPath: "../shared/fixtures/text.json")))
    var durations: [Double] = []
    for pair in fixtures {
      let row = try store.verifyText(pair[0])
      precondition(row["reason"] as? String == pair[1], "unexpected reason \(pair[1])")
      precondition(row["source"] as? String == "message")
    }
    for _ in 0..<30 {
      let start = DispatchTime.now().uptimeNanoseconds
      let row = try store.verifyText(fixtures[0][0])
      precondition(row["reason"] as? String == "textHigh")
      durations.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6)
    }
    do {
      _ = try store.verifyText(String(repeating: "ñ", count: 4097))
      fatalError("Oversized input")
    } catch let error as NSError { precondition(error.domain == "com.antinex.invalid-text") }
    let history = try store.history()
    let data = try JSONSerialization.data(withJSONObject: history)
    precondition(data.range(of: Data("payment".utf8)) == nil)
    let model = root.appendingPathComponent("antinex.ftz")
    let valid = try Data(contentsOf: model)
    defer { try? valid.write(to: model) }
    try Data(repeating: 0, count: valid.count).write(to: model)
    let fallback = try store.verifyText(fixtures[0][0])
    precondition(fallback["reason"] as? String == "textUnavailable")
    let prior = try store.verifyText("http://example.invalid")
    precondition(prior["reason"] as? String == "http")
    print("Text PASS · \(fixtures.count) fixtures, UTF-8 bound, privacy, invalid model fallback, p95 reload + save \(durations.sorted()[28]) ms")
  }
}
