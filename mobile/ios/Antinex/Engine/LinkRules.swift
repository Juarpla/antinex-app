import Foundation

/// A deliberately small HTTP(S) grammar shared with Kotlin. No DNS or web requests.
struct LinkRules: Decodable {
  let version: String
  let maxBytes: Int
  let shorteners: [String]
  let urlPattern: String
  let labelPattern: String

  let maxMessageBytes: Int
  let maxLinks: Int
  let messagePattern: String
  let priority: [String]

  func message(_ input: String) throws -> String? {
    guard input.utf8.count <= maxMessageBytes else { return "partial" }
    let regex = try NSRegularExpression(pattern: messagePattern)
    let raw = input as NSString
    var signals = Set<String>()
    let matches = regex.matches(in: input, range: NSRange(location: 0, length: raw.length))
    if matches.count > maxLinks { signals.insert("partial") }
    for match in matches.prefix(maxLinks) {
      var token = raw.substring(with: match.range)
      while let last = token.last, ",;:!?)']}".contains(last) { token.removeLast() }
      if token.hasSuffix("...") || token.hasSuffix("…") {
        signals.insert("partial")
      } else {
        if token.hasSuffix(".") { token.removeLast() }
        signals.insert(try evaluate(token) ?? "partial")
      }
    }
    return priority.first(where: { signals.contains($0) })
  }

  func evaluate(_ input: String) throws -> String? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.utf8.count <= maxBytes,
          text.utf8.allSatisfy({ (33...126).contains($0) }),
          text.rangeOfCharacter(from: CharacterSet(charactersIn: "\\<>\"`{}|")) == nil,
          text.range(of: "%(?![0-9a-fA-F]{2})", options: .regularExpression) == nil
    else { return nil }
    let value = text.lowercased()
    let regex = try NSRegularExpression(pattern: urlPattern)
    let raw = value as NSString
    guard let match = regex.firstMatch(in: value, range: NSRange(location: 0, length: raw.length))
    else { return nil }
    func part(_ index: Int) -> String? {
      let range = match.range(at: index)
      return range.location == NSNotFound ? nil : raw.substring(with: range)
    }
    guard let host = part(3), host.count <= 253 else { return nil }
    let labels = host.components(separatedBy: ".")
    guard labels.count >= 2, let suffix = labels.last,
          labels.allSatisfy({ $0.range(of: labelPattern, options: .regularExpression) != nil })
    else { return nil }
    if let port = part(4), !(1...65535).contains(Int(port) ?? 0) { return nil }
    let ip = labels.allSatisfy { $0.allSatisfy(\.isNumber) }
    if ip {
      guard labels.count == 4, labels.allSatisfy({ UInt8($0) != nil && String(Int($0) ?? -1) == $0 })
      else { return nil }
    } else if !suffix.hasPrefix("xn--") && !(suffix.count >= 2 && suffix.allSatisfy(\.isLetter)) {
      return nil
    }
    if part(2) != nil { return "userinfo" }
    if ip { return "ip" }
    if part(1) == "http" { return "http" }
    if labels.contains(where: { $0.hasPrefix("xn--") }) { return "encoded" }
    if shorteners.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return "short" }
    return "none"
  }
}
