import CryptoKit
import Foundation

@main
struct AudioTests {
  static func main() throws {
    let store = CheckStore()
    let root = URL(fileURLWithPath: CommandLine.arguments[1])
    let bytes = try Data(contentsOf: root.appendingPathComponent("test.ogg"))
    let sample = ShareInbox.Item(kind: "audio", payload: bytes, fileExtension: "ogg")
    let key = SymmetricKey(size: .bits256)
    let queue = root.appendingPathComponent("AudioQueue")
    try FileManager.default.createDirectory(at: queue, withIntermediateDirectories: true)
    try ShareInbox.enqueue(sample, directory: queue, key: key)
    try ShareInbox.drain(directory: queue, key: key) { item, tag in
      let id = try store.importItem(item, tag: tag)
      let again = try store.importItem(item, tag: tag)
      precondition(id == again)
    }
    let remaining = try FileManager.default.contentsOfDirectory(atPath: queue.path)
    precondition(remaining.isEmpty)
    let rows = try store.history()
    let row = rows[0]
    precondition(row["source"] as? String == "audio")
    precondition((row["version"] as? String)?.hasPrefix("AASIST-L · ") == true)
    precondition(["audioHigh","audioLow","audioUnsure"].contains(row["reason"] as? String ?? ""))
    let metadata = try JSONSerialization.data(withJSONObject: rows)
    precondition(metadata.range(of: bytes.prefix(32)) == nil && row["tag"] == nil)
    let damaged = AudioClassifier.analyze(Data(bytes.dropLast()))
    precondition(damaged.reason == "audioCorrupt")
    try Data([0]).write(to: root.appendingPathComponent("aasist-l.onnx"), options: .atomic)
    precondition(AudioClassifier.analyze(bytes).reason == "audioUnavailable")
    print("PASS Swift AASIST-L, encrypted inbox, deduplication, cleanup, damaged audio, model integrity")
  }
}
