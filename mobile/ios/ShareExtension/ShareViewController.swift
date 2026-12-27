import OSLog
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
  private let statusLabel = UILabel()
  private let closeButton = UIButton(type: .system)
  private var staged = false
  private let logger = Logger(subsystem: "com.antinex", category: "h0")

  private func copy(_ name: String, comment: String) -> String {
    let preference = UserDefaults(suiteName: "group.com.antinex")?.string(forKey: "language")
    let language = preference?.hasPrefix("es") == true ? "es" : "en"
    guard preference != nil, let path = Bundle.main.path(forResource: language, ofType: "lproj"),
          let bundle = Bundle(path: path) else { return NSLocalizedString(name, comment: comment) }
    return bundle.localizedString(forKey: name, value: nil, table: nil)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground

    statusLabel.text = self.copy("share.receiving", comment: "Share status")
    statusLabel.font = .preferredFont(forTextStyle: .headline)
    statusLabel.adjustsFontForContentSizeCategory = true
    statusLabel.numberOfLines = 0
    statusLabel.textAlignment = .center

    closeButton.setTitle(self.copy("share.done", comment: "Dismiss share extension"), for: .normal)
    closeButton.addTarget(self, action: #selector(finish), for: .touchUpInside)
    closeButton.isEnabled = false

    let stack = UIStackView(arrangedSubviews: [statusLabel, closeButton])
    stack.axis = .vertical
    stack.spacing = 16
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
      stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24),
      stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
      closeButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])

    guard let item = extensionContext?.inputItems.compactMap({ $0 as? NSExtensionItem }).first,
      let provider = item.attachments?.first(where: Self.supports) else {
      complete(.failure(ShareInboxError.invalidItem))
      return
    }
    receive(provider)
  }

  private static func supports(_ provider: NSItemProvider) -> Bool {
    provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) ||
      audioType(in: provider) != nil || provider.hasItemConformingToTypeIdentifier(UTType.url.identifier)
  }

  private static func audioType(in provider: NSItemProvider) -> String? {
    provider.registeredTypeIdentifiers.first {
      UTType($0)?.conforms(to: .audio) == true || ["org.xiph.ogg", "org.xiph.ogg-audio"].contains($0)
    }
  }

  private func receive(_ provider: NSItemProvider) {
    if let type = Self.audioType(in: provider) {
      provider.loadFileRepresentation(forTypeIdentifier: type) { [weak self] url, _ in
        // The provider removes its temporary file when this callback returns.
        let result = Result(catching: {
          guard let url else { throw ShareInboxError.invalidItem }
          try ShareInbox.stageAudio(url, typedAsAudio: true)
        })
        self?.complete(result)
      }
      return
    }

    if !provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
      provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] value, _ in
        self?.complete(Result(catching: {
          if let text = value as? String { try ShareInbox.stageText(text) }
          else if let data = value as? Data, data.count <= 8192, let text = String(data: data, encoding: .utf8) {
            try ShareInbox.stageText(text)
          } else { throw ShareInboxError.invalidItem }
        }))
      }
      return
    }
    let type = provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
      ? UTType.fileURL.identifier : UTType.url.identifier
    provider.loadItem(forTypeIdentifier: type, options: nil) { [weak self] item, _ in
      let result = Result(catching: {
        guard let url = item as? URL else { throw ShareInboxError.invalidItem }
        if url.isFileURL {
          let opened = url.startAccessingSecurityScopedResource()
          defer { if opened { url.stopAccessingSecurityScopedResource() } }
          try ShareInbox.stageAudio(url, typedAsAudio: false)
        } else {
          try ShareInbox.stageLink(url)
        }
      })
      self?.complete(result)
    }
  }

  private func complete(_ result: Result<Void, Error>) {
    DispatchQueue.main.async {
      switch result {
      case .success:
        self.staged = true
        self.statusLabel.text = self.copy("share.received", comment: "Item staged")
        #if DEBUG
        self.logger.notice("share_staged")
        #endif
      case .failure(let error):
        if case ShareInboxError.tooLarge = error {
          self.statusLabel.text = self.copy("share.tooLarge", comment: "Audio exceeds size limit")
        } else {
          self.statusLabel.text = self.copy("share.failed", comment: "Unable to stage item")
        }
        #if DEBUG
        if case ShareInboxError.keychain(let status) = error {
          self.logger.error("share_stage_keychain_error status=\(status, privacy: .public)")
        } else {
          self.logger.error("share_stage_failed")
        }
        #endif
      }
      self.closeButton.isEnabled = true
    }
  }

  @objc private func finish() {
    if staged {
      extensionContext?.completeRequest(returningItems: nil)
    } else {
      extensionContext?.cancelRequest(withError: ShareInboxError.unavailable)
    }
  }
}
