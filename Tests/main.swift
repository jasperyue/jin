import AppKit

func testStates() {
    precondition(BatteryState.unavailable.mood == "unknown")
    for (percent, mood) in [(0, "low"), (20, "low"), (21, "normal"), (79, "normal"), (80, "high"), (100, "high")] {
        for pluggedIn in [false, true] {
            let state = BatteryState(percent: percent, charging: false, pluggedIn: pluggedIn, minutes: nil)
            precondition(state.mood == mood)
        }
        precondition(BatteryState(percent: percent, charging: true, pluggedIn: true, minutes: nil).mood == "charging")
    }
    for mask in 0..<16 {
        let enabled = ChargingAnimation.enabled(charging: mask & 1 != 0, hasBattery: mask & 2 != 0,
            sleeping: mask & 4 != 0, reduceMotion: mask & 8 != 0)
        precondition(enabled == (mask == 3))
    }
    for tick in 0...12 {
        precondition(ChargingAnimation.frame(at: tick) == tick % 2)
        precondition(ChargingAnimation.shouldBlink(at: tick) == [6, 12].contains(tick))
    }
    let actual = BatteryState.read()
    if let percent = actual.percent { precondition((0...100).contains(percent)) }
    print("PASS: power states, animation and IOKit (\(actual.percent.map(String.init) ?? "unavailable"))")
}

func testIcons() {
    let charging = BatteryState(percent: 47, charging: true, pluggedIn: true, minutes: nil)
    var images = [12, 52, 92].map {
        BatteryArt.image(BatteryState(percent: $0, charging: false, pluggedIn: false, minutes: nil))
    }
    images += [BatteryArt.image(.unavailable), BatteryArt.image(charging),
               BatteryArt.image(charging, boltOpacity: 0.35), BatteryArt.image(charging, blink: true)]
    for image in images {
        precondition(image.size == NSSize(width: 28, height: 18) && image.isTemplate)
    }
    let rendered = images.compactMap(\.tiffRepresentation)
    precondition(Set(rendered).count == images.count)
    print("PASS: five status icons and three charging frames")

    guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
          let icon = NSImage(contentsOf: url) else { preconditionFailure("Missing application icon") }
    let sizes = icon.representations.filter { $0.pixelsWide == $0.pixelsHigh }.map(\.pixelsWide)
    precondition(sizes.sorted() == [16, 32, 32, 64, 128, 256])
    print("PASS: six application icon layers")
}

func testLocalization() throws {
    let cases: [([String], String)] = [([], "en"), (["en-US", "zh-Hans"], "en"),
        (["fr-FR", "zh-Hans"], "en"), (["ja-JP"], "en"), (["zh"], "zh-Hans"),
        (["zh-CN"], "zh-Hans"), (["zh-SG"], "zh-Hans"), (["zh-Hans-TW"], "zh-Hans"),
        (["zh-TW"], "zh-Hant"), (["zh_HK"], "zh-Hant"), (["zh-Hant-CN"], "zh-Hant")]
    for (languages, expected) in cases { precondition(L10n.language(for: languages) == expected) }
    let keys: Set<String> = ["no_battery", "charging", "fully_charged", "plugged_in", "on_battery",
        "time_to_full", "time_remaining", "show_percentage", "launch_at_login", "login_approval",
        "about", "quit", "login_error_title", "login_error_body", "ok", "credits"]
    for language in ["en", "zh-Hans", "zh-Hant"] {
        let url = Bundle.main.resourceURL!.appendingPathComponent("\(language).lproj/Localizable.strings")
        let strings = try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: url))
        precondition(Set(strings.keys) == keys)
        for (key, value) in strings {
            precondition(!value.isEmpty && L10n.text(key, language: language) == value, "\(language)/\(key)")
        }
        precondition(strings["about"]!.contains("Jin") && strings["login_error_body"]!.contains("Jin.app"))
    }
    precondition(L10n.duration(minutes: 65, charging: true, language: "en") == "About 1 h 5 min until full")
    precondition(L10n.duration(minutes: 65, charging: false, language: "zh-Hans") == "预计剩余 1小时5分钟")
    precondition(L10n.text("quit", language: "unsupported") == "Quit")
    print("PASS: three languages, menu strings and duration formatting")
}

precondition(Bundle.main.bundleIdentifier == "dev.local.jin")
testStates()
testIcons()
try testLocalization()
