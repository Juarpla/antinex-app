import CryptoKit
import Foundation

enum AudioClassifier {
  private struct Manifest: Decodable {
    let version: String
    let bytes: Int
    let sha256: String
  }

  static func analyze(_ input: Data) -> TextClassifier.Decision {
    guard let info = Bundle.main.url(forResource: "audio", withExtension: "json"),
          let file = Bundle.main.url(forResource: "aasist-l", withExtension: "onnx"),
          let config = try? JSONDecoder().decode(Manifest.self, from: Data(contentsOf: info)),
          let model = try? Data(contentsOf: file, options: .mappedIfSafe),
          model.count == config.bytes, model.count <= 1_048_576,
          SHA256.hash(data: model).map({ String(format: "%02x", $0) }).joined() == config.sha256
    else { return .init(reason: "audioUnavailable", version: "AASIST-L") }
    let reason = input.withUnsafeBytes { raw in
      model.withUnsafeBytes { bytes in
        String(cString: antinex_audio(raw.baseAddress, raw.count, bytes.baseAddress, bytes.count, nil))
      }
    }
    return .init(reason: reason, version: config.version)
  }
}
