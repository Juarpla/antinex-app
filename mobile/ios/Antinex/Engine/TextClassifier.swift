import CryptoKit
import Foundation

enum TextClassifier {
  struct Decision {
    let reason: String
    let version: String
  }

  private struct Manifest: Decodable {
    let version: String
    let bytes: Int
    let sha256: String
  }

  static func analyze(_ text: String, rules: LinkRules) throws -> Decision {
    if let signal = try rules.message(text) {
      if signal != "none" { return Decision(reason: signal, version: rules.version) }
      if try rules.evaluate(text) != nil { return Decision(reason: signal, version: rules.version) }
    }
    let unavailable = Decision(reason: "textUnavailable", version: rules.version)
    guard let info = Bundle.main.url(forResource: "text", withExtension: "json"),
          let file = Bundle.main.url(forResource: "antinex", withExtension: "ftz"),
          let config = try? JSONDecoder().decode(Manifest.self, from: Data(contentsOf: info)),
          let model = try? Data(contentsOf: file, options: .mappedIfSafe),
          model.count == config.bytes, model.count <= 2_097_152,
          SHA256.hash(data: model).map({ String(format: "%02x", $0) }).joined() == config.sha256
    else { return unavailable }
    let input = Data(text.utf8)
    let reason = input.withUnsafeBytes { raw in
      model.withUnsafeBytes { bytes in
        String(cString: antinex_text(raw.baseAddress, raw.count, bytes.baseAddress, bytes.count))
      }
    }
    return Decision(reason: reason, version: rules.version + " · " + config.version)
  }
}
