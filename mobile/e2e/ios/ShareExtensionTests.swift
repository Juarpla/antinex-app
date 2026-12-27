import XCTest

final class ShareExtensionTests: XCTestCase {
  override func setUp() {
    super.setUp()
    continueAfterFailure = false
  }

  func testShareLinkAndAudio() {
    let antinex = XCUIApplication()
    antinex.launch()
    XCTAssertTrue(antinex.staticTexts["h0-runtime-ready"].waitForExistence(timeout: 30))
    antinex.descendants(matching: .any).matching(identifier: "tab-settings").firstMatch.tap()
    antinex.descendants(matching: .any).matching(identifier: "lang-en-US").firstMatch.tap()
    XCTAssertTrue(antinex.staticTexts["Language"].waitForExistence(timeout: 6))
    antinex.terminate()

    let first = assertReceipt(for: "Share test link", expected: "Risk detected", reason: "HTTP")
    let again = assertReceipt(for: "Share test link", expected: "Risk detected", reason: "HTTP", warm: true)
    XCTAssertEqual(first, again)
    _ = assertReceipt(for: "Share test text", expected: "Inconclusive", reason: "incomplete")
    _ = assertReceipt(for: "Share H4 message", expected: "Possible scam", reason: "preliminary")
    _ = assertReceipt(for: "Share test audio", expected: "Inconclusive", reason: "too short")
    _ = assertReceipt(for: "Share H5 voice", expected: "Inconclusive", reason: "first 4 seconds")
  }

  private func assertReceipt(for fixtureButton: String, expected: String, reason: String, warm: Bool = false) -> String {
    let fixture = XCUIApplication(bundleIdentifier: "com.antinex.h0fixture")
    fixture.launch()
    XCTAssertTrue(fixture.buttons[fixtureButton].waitForExistence(timeout: 12))
    fixture.buttons[fixtureButton].tap()

    let extensionItem = fixture.descendants(matching: .any).matching(identifier: "Antinex").firstMatch
    if !extensionItem.waitForExistence(timeout: 3) {
      let more = fixture.descendants(matching: .any).matching(identifier: "More").firstMatch
      if !more.exists {
        let activity = fixture.collectionViews.firstMatch
        if activity.exists { activity.swipeLeft() }
      }
      if more.exists { more.tap() }
    }
    XCTAssertTrue(extensionItem.waitForExistence(timeout: 9), fixture.debugDescription)
    extensionItem.tap()

    let staged = fixture.staticTexts["Open Antinex to review the shared item."]
    XCTAssertTrue(staged.waitForExistence(timeout: 12))
    fixture.buttons["Done"].firstMatch.tap()

    let antinex = XCUIApplication()
    if warm { antinex.activate() }
    else { antinex.terminate(); antinex.launch() }
    let title = antinex.staticTexts["result-title"]
    XCTAssertTrue(title.waitForExistence(timeout: 15))
    XCTAssertEqual(title.label, expected)
    XCTAssertTrue(antinex.staticTexts["result-reason"].label.contains(reason))
    let identifier = antinex.staticTexts["result-time"].label
    Thread.sleep(forTimeInterval: 0.5)
    let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    image.name = reason
    image.lifetime = .keepAlways
    add(image)
    antinex.descendants(matching: .any).matching(identifier:"close").firstMatch.tap()
    return identifier
  }
}

final class ManualLinkTests: XCTestCase {
  private let app = XCUIApplication()

  private func element(_ identifier: String) -> XCUIElement {
    let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    XCTAssertTrue(target.waitForExistence(timeout: 12), "Missing \(identifier)")
    return target
  }

  private func snapshot(_ name: String) {
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  func testGuestAccountOptions() {
    continueAfterFailure = false
    app.launch()
    element("tab-settings").tap()
    element("lang-en-US").tap()
    XCTAssertTrue(app.staticTexts["Guest"].waitForExistence(timeout: 8))
    element("account-open").tap()
    XCTAssertTrue(element("account-apple").isHittable)
    XCTAssertTrue(element("account-google").isHittable)
    snapshot("providers-en")
    element("account-cancel").tap()
    element("lang-es-419").tap()
    XCTAssertTrue(app.staticTexts["Invitado"].waitForExistence(timeout: 5))
    snapshot("guest-es")
  }

  func testLocalCheckSurvivesTermination() {
    continueAfterFailure = false
    app.launch()
    element("tab-settings").tap()
    element("lang-es-419").tap()
    XCTAssertTrue(app.staticTexts["Idioma"].waitForExistence(timeout: 5))
    snapshot("settings-es")
    element("tab-vault").tap()
    snapshot("vault-es")
    element("tab-home").tap()
    snapshot("home-es")
    element("verify").tap()
    let field = element("link-input")
    field.tap()
    // Let the software keyboard settle on a freshly booted simulator.
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 8))
    let sample = "http://example.invalid/h1-private"
    // Wait for the first controlled React Native update before typing the rest.
    field.typeText("h")
    let prefix = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "h"), object: field)
    wait(for: [prefix], timeout: 4)
    field.typeText(String(sample.dropFirst()))
    XCTAssertEqual(field.value as? String, sample)
    snapshot("input-es")
    element("analyze").tap()
    let reason = element("result-reason").label
    XCTAssertTrue(reason.contains("HTTP"))
    XCTAssertEqual(element("result-title").label, "Riesgo detectado")
    let timestamp = element("result-time").label
    XCTAssertTrue(timestamp.contains("#"))
    snapshot("result-es")
    app.terminate()
    app.launch()
    XCTAssertEqual(element("tab-history").label, "Historial")
    element("tab-history").tap()
    snapshot("history-es")
    let row = app.descendants(matching: .any).matching(
      NSPredicate(format: "identifier BEGINSWITH 'case-'")).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 10))
    row.tap()
    XCTAssertEqual(element("result-time").label, timestamp)
    XCTAssertEqual(element("result-reason").label, reason)
    element("close").tap()
    element("tab-settings").tap()
    element("lang-en-US").tap()
    XCTAssertTrue(app.staticTexts["Language"].waitForExistence(timeout: 5))
    element("tab-history").tap()
    row.tap()
    XCTAssertEqual(element("result-title").label, "Risk detected")
    XCTAssertTrue(element("result-reason").label.contains("HTTP"))
    snapshot("result-en")
  }
}

#if targetEnvironment(simulator)
final class VaultGateTests: XCTestCase {
  let app = XCUIApplication()

  private func element(_ id: String) -> XCUIElement {
    let control = app.descendants(matching: .any).matching(identifier: id).firstMatch
    XCTAssertTrue(control.waitForExistence(timeout: 8), id)
    return control
  }

  private func tap(_ id: String) { element(id).tap() }

  private func shot(_ name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  private func authenticate() {
    tap("vault-unlock")
    let auth = XCUIApplication(bundleIdentifier: "com.apple.LocalAuthenticationUIService")
    // Simulated passcode on the iPhone 17 simulator with the software keyboard.
    let field = auth.secureTextFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    field.typeText("1234\n")
    _ = element("vault-lock")
  }

  func testDeviceAuthenticationAndRelock() {
    continueAfterFailure = false
    app.launch()
    tap("tab-settings")
    tap("lang-en-US")
    shot("settings-en")
    tap("tab-home")
    tap("vault-shortcut")
    shot("locked-en")
    authenticate()
    shot("open-en")
    tap("vault-incident")
    tap("entry-add")
    let title = element("entry-title")
    title.tap()
    title.typeText("Drill")
    let body = element("entry-body")
    body.tap()
    body.typeText("Test event")
    tap("entry-save")
    _ = element("entry-0")
    shot("incident-en")
    tap("vault-lock")
    _ = element("vault-unlock")
    app.terminate()
    app.launch()
    tap("tab-settings")
    tap("lang-es-419")
    tap("tab-vault")
    shot("locked-es")
    authenticate()
    shot("open-es")
    tap("vault-incident")
    tap("entry-0")
    XCTAssertEqual(element("entry-detail").label,"Test event")
    XCUIDevice.shared.press(.home)
    app.activate()
    _ = element("vault-unlock")
    tap("tab-settings")
    tap("lang-en-US")
  }
}
#endif

#if targetEnvironment(simulator)
final class VaultLayoutTests: XCTestCase {
  func testEntryPoints() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launch()
    for id in ["tab-vault", "tab-settings"] {
      let item = app.descendants(matching: .any).matching(identifier: id).firstMatch
      XCTAssertTrue(item.waitForExistence(timeout: 8))
      item.tap()
      let snapshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
      snapshot.name = id
      snapshot.lifetime = .keepAlways
      add(snapshot)
    }
  }
}
#endif

final class ManualTextTests: XCTestCase {
  let app = XCUIApplication()

  private func target(_ id: String) -> XCUIElement {
    let item = app.descendants(matching: .any).matching(identifier: id).firstMatch
    XCTAssertTrue(item.waitForExistence(timeout: 10), id)
    return item
  }

  private func capture(_ name: String) {
    Thread.sleep(forTimeInterval: 0.5)
    let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    image.name = name
    image.lifetime = .keepAlways
    add(image)
  }

  // Seed the optional package on a dedicated simulator before this test.
  func testOfflineGuidance() throws {
    continueAfterFailure = false
    app.launch()
    target("tab-settings").tap()
    target("lang-es-419").tap()
    guard target("assist-state").label.contains("Lista sin internet") else {
      capture("package-es")
      throw XCTSkip("Prepare the offline package first")
    }
    capture("ready-es")
    target("assist-ask").tap()
    XCTAssertTrue(target("assist-answer").label.contains("familia") || target("assist-answer").label.contains("contacto"))
    capture("outage-es")
    app.terminate()
    app.launch()
    target("tab-settings").tap()
    target("lang-en-US").tap()
    target("assist-ask").tap()
    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertTrue(target("assist-error").label.contains("stopped"))
    capture("interrupted-en")
    target("assist-ask").tap()
    XCTAssertTrue(target("assist-answer").label.contains("contact") || target("assist-answer").label.contains("family"))
    capture("outage-en")
    target("tab-history").tap()
    let row = app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'case-'")).firstMatch
    if row.waitForExistence(timeout: 3) {
      row.tap()
      let title = target("result-title").label
      if !target("assist-ask").isHittable { app.scrollViews.firstMatch.swipeUp() }
      target("assist-ask").tap()
      XCTAssertFalse(target("assist-answer").label.isEmpty)
      capture("case-en")
      XCTAssertEqual(target("result-title").label, title)
    }
  }

  // Run only on an isolated simulator seeded with a same-size invalid package.
  func testInvalidPackageAndInterruptedDownload() throws {
    guard ProcessInfo.processInfo.environment["ANTINEX_CORRUPT_FIXTURE"] == "1" else {
      throw XCTSkip("Requires a disposable corrupted package")
    }
    continueAfterFailure = false
    app.launch()
    target("tab-settings").tap()
    target("lang-es-419").tap()
    target("assist-ask").tap()
    XCTAssertTrue(target("assist-install").exists)
    XCTAssertTrue(target("assist-state").label.contains("inválido"))
    capture("invalid-es")
    target("assist-install").tap()
    let cancel = target("assist-cancel")
    Thread.sleep(forTimeInterval: 2)
    capture("downloading-es")
    cancel.tap()
    XCTAssertTrue(target("assist-install").exists)
    target("tab-history").tap()
    let row = app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'case-'")).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 3))
    row.tap()
    XCTAssertFalse(target("result-reason").label.isEmpty)
    capture("retained-es")
  }

  func testVoicePicker() {
    continueAfterFailure = false
    app.launch()
    target("tab-settings").tap()
    target("lang-es-419").tap()
    target("tab-home").tap()
    capture("voice-home-es")
    target("verify").tap()
    target("mode-audio").tap()
    capture("voice-picker-es")
    target("pick-audio").tap()
    let cancel = app.buttons["Cancel"].firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 8), app.debugDescription)
    cancel.tap()
    XCTAssertTrue(target("pick-audio").isEnabled)
    target("close").tap()
    target("tab-settings").tap()
    target("lang-en-US").tap()
  }

  // Optional standalone test. Seed the simulator's On My iPhone folder first.
  func testLocalVoiceFile() throws {
    continueAfterFailure = false
    app.launch()
    target("tab-settings").tap()
    target("lang-es-419").tap()
    target("tab-home").tap()
    target("verify").tap()
    target("mode-audio").tap()
    target("pick-audio").tap()
    let browse = app.buttons["Browse"].firstMatch
    if browse.waitForExistence(timeout: 3) { browse.tap() }
    let local = app.descendants(matching: .any).matching(identifier: "On My iPhone").firstMatch
    if local.waitForExistence(timeout: 2) { local.tap() }
    let sample = app.descendants(matching: .any).matching(
      NSPredicate(format: "label BEGINSWITH 'AntinexH5Demo'")).firstMatch
    guard sample.waitForExistence(timeout: 5) else {
      capture("file-unavailable")
      throw XCTSkip("Seed AntinexH5Demo.wav in On My iPhone")
    }
    sample.tap()
    XCTAssertEqual(target("result-source").label, "Audio importado")
    XCTAssertTrue(target("result-reason").label.contains("4 segundos"))
    capture("voice-file-es")
  }

  func testBilingualText() {
    continueAfterFailure = false
    app.launch()
    target("tab-settings").tap()
    target("lang-es-419").tap()
    target("tab-home").tap()
    capture("home-es")
    target("verify").tap()
    target("mode-message").tap()
    capture("message-es")
    let field = target("message-input")
    field.tap()
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 6))
    field.typeText("Se requiere pago urgente hoy")
    XCTAssertEqual(field.value as? String, "Se requiere pago urgente hoy")
    if !target("analyze").isHittable { app.scrollViews.firstMatch.swipeUp() }
    target("analyze").tap()
    XCTAssertEqual(target("result-title").label, "Posible estafa")
    XCTAssertTrue(target("result-reason").label.contains("preliminar"))
    capture("risk-es")
    app.terminate()
    app.launch()
    target("tab-settings").tap()
    target("lang-en-US").tap()
    target("tab-history").tap()
    let row = app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'case-'")).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 5))
    row.tap()
    XCTAssertEqual(target("result-title").label, "Possible scam")
    XCTAssertTrue(target("result-reason").label.contains("preliminary"))
    capture("history-en")
  }
}

// Exercise only the local test server. A production build must never spend
// provider quota just because the UI tests are running.
final class CaseReviewTests: XCTestCase {
  private let app = XCUIApplication()

  private func target(_ id: String) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: id).firstMatch
  }

  private func tap(_ id: String) {
    let element = target(id)
    XCTAssertTrue(element.waitForExistence(timeout: 8), id)
    if !element.isHittable { app.scrollViews.firstMatch.swipeUp() }
    element.tap()
  }

  private func shot(_ name: String) {
    Thread.sleep(forTimeInterval: 0.55)
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.lifetime = .keepAlways
    attachment.name = name
    add(attachment)
  }

  func testLocalReview() throws {
    guard ProcessInfo.processInfo.environment["ANTINEX_QA_REVIEW"] == "localhost" else {
      throw XCTSkip("Use the local H7 test fixture")
    }
    continueAfterFailure = false
    app.launch()
    tap("tab-settings")
    tap("lang-en-US")
    tap("tab-home")
    tap("verify")
    tap("link-input")
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 7))
    let field = target("link-input")
    field.typeText("h")
    XCTAssertEqual(field.value as? String, "h")
    // Reading the full field value makes XCTest echo it to the simulator log.
    // Check the derived signal below instead. Use only synthetic input here.
    field.typeText("ttp://example.invalid/h7-probe")
    tap("analyze")
    XCTAssertTrue(target("result-title").waitForExistence(timeout: 6))
    let stamp = target("result-time").label
    tap("review-preview")
    XCTAssertEqual(target("review-signal").label, "Unencrypted HTTP")
    shot("preview-en")
    tap("review-cancel")
    tap("review-preview")
    tap("review-send")
    XCTAssertTrue(target("review-assessment").waitForExistence(timeout: 8))
    XCTAssertEqual(target("review-assessment").label, "Proceed with caution")
    XCTAssertEqual(target("result-time").label, stamp)
    shot("opinion-en")
    app.terminate()
    app.launch()
    tap("tab-history")
    let row=app.descendants(matching: .any).matching(NSPredicate(format:"identifier BEGINSWITH 'case-'")).firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 8))
    row.tap()
    XCTAssertTrue(target("result-title").waitForExistence(timeout: 6))
    XCTAssertEqual(target("result-time").label,stamp)
    XCTAssertFalse(target("review-assessment").exists)
  }
}
