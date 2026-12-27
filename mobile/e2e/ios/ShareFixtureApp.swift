import UIKit

@main
final class FixtureApp: UIResponder, UIApplicationDelegate {
  var window: UIWindow?

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    let window = UIWindow(frame: UIScreen.main.bounds)
    window.rootViewController = FixtureViewController()
    window.makeKeyAndVisible()
    self.window = window
    return true
  }
}

final class FixtureViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    let stack = UIStackView(arrangedSubviews: [
      makeButton("Share test link", action: #selector(shareLink)),
      makeButton("Share test text", action: #selector(shareText)),
      makeButton("Share H4 message", action: #selector(shareMessage)),
      makeButton("Share test audio", action: #selector(shareAudio)),
      makeButton("Share H5 voice", action: #selector(shareVoice)),
    ])
    stack.axis = .vertical
    stack.spacing = 20
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])
  }

  private func makeButton(_ title: String, action: Selector) -> UIButton {
    let button = UIButton(type: .system)
    button.setTitle(title, for: .normal)
    button.addTarget(self, action: action, for: .touchUpInside)
    return button
  }

  @objc private func shareLink() {
    guard let link = URL(string: "http://example.invalid/antinex-h3") else { return }
    present(UIActivityViewController(activityItems: [link], applicationActivities: nil), animated: true)
  }

  @objc private func shareText() {
    present(UIActivityViewController(activityItems: ["Mira https://example.inv…"], applicationActivities: nil), animated: true)
  }

  @objc private func shareMessage() {
    present(UIActivityViewController(activityItems: ["Urgent payment required today"], applicationActivities: nil), animated: true)
  }

  @objc private func shareVoice() {
    let file = Bundle.main.url(forResource: "voice", withExtension: "ogg")!
    present(UIActivityViewController(activityItems: [file], applicationActivities: nil), animated: true)
  }

  @objc private func shareAudio() {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("antinex-h0-silence.wav")
    // 0.1 seconds of PCM silence at 8 kHz, 16 bit mono. No external audio.
    let header: [UInt8] = [
      82, 73, 70, 70, 100, 6, 0, 0, 87, 65, 86, 69, 102, 109, 116, 32,
      16, 0, 0, 0, 1, 0, 1, 0, 64, 31, 0, 0, 128, 62, 0, 0, 2, 0, 16, 0,
      100, 97, 116, 97, 64, 6, 0, 0,
    ]
    var wave = Data(header)
    wave.append(Data(repeating: 0, count: 1600))
    do {
      try wave.write(to: path, options: .atomic)
      present(UIActivityViewController(activityItems: [path], applicationActivities: nil), animated: true)
    } catch {
      assertionFailure("Could not create fixture")
    }
  }
}
