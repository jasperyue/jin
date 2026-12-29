import AppKit
import IOKit.ps
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private var powerSource: CFRunLoopSource?
    private var state = BatteryState.unavailable
    private var screensSleeping = false
    private var systemSleeping = false
    private var showPercentage = UserDefaults.standard.object(forKey: "showPercentage") as? Bool ?? true

    private var animationTimer: Timer?
    private var blinkEnd: DispatchWorkItem?
    private var chargingFrames: [NSImage] = []
    private var animationTick = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        item.menu = NSMenu()
        item.menu?.delegate = self

        // 电源事件接入主线程，静止时不轮询。
        powerSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<AppDelegate>.fromOpaque(context).takeUnretainedValue().refresh()
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source = powerSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.accessibilityDisplayOptionsDidChangeNotification] {
            center.addObserver(self, selector: #selector(workspaceChanged), name: name, object: nil)
        }
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopAnimation()
        if let source = powerSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func workspaceChanged(_ notification: Notification) {
        switch notification.name {
        case NSWorkspace.screensDidSleepNotification: screensSleeping = true
        case NSWorkspace.screensDidWakeNotification: screensSleeping = false
        case NSWorkspace.willSleepNotification: systemSleeping = true
        case NSWorkspace.didWakeNotification: systemSleeping = false
        default: break
        }
        refresh()
    }

    private func refresh() {
        let previous = state
        state = .read()
        guard let button = item.button else { return }
        let iconChanged = button.image == nil || previous.percent != state.percent || previous.charging != state.charging
        let animate = ChargingAnimation.enabled(
            charging: state.charging, hasBattery: state.percent != nil,
            sleeping: screensSleeping || systemSleeping,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        if animate {
            if iconChanged || chargingFrames.isEmpty {
                chargingFrames = [BatteryArt.image(state),
                                  BatteryArt.image(state, boltOpacity: 0.35),
                                  BatteryArt.image(state, blink: true)]
                showAnimationFrame()
            }
            startAnimation()
        } else if iconChanged || animationTimer != nil {
            stopAnimation()
            button.image = BatteryArt.image(state)
        }
        // 仅剩余时间变化时，菜单会使用新值，菜单栏本身无需更新。
        guard iconChanged || previous.pluggedIn != state.pluggedIn else { return }
        updateTitle()
        let label = "Jin · \(statusText)"
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    private func updateTitle() {
        item.button?.title = showPercentage ? " \(state.percent.map { "\($0)%" } ?? "—")" : ""
    }

    private func startAnimation() {
        guard animationTimer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.animationTick = self.animationTick % 6 + 1
            if ChargingAnimation.shouldBlink(at: self.animationTick) {
                let end = DispatchWorkItem { [weak self] in
                    self?.blinkEnd = nil
                    self?.showAnimationFrame()
                }
                self.blinkEnd = end
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: end)
            }
            self.showAnimationFrame()
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func showAnimationFrame() {
        guard chargingFrames.count == 3 else { return }
        item.button?.image = chargingFrames[blinkEnd != nil ? 2 : ChargingAnimation.frame(at: animationTick)]
    }

    private func stopAnimation() {
        animationTimer?.invalidate()
        animationTimer = nil
        blinkEnd?.cancel()
        blinkEnd = nil
        animationTick = 0
        chargingFrames = []
    }

    private var statusText: String {
        guard let percent = state.percent else { return L10n.text("no_battery") }
        let key = state.charging ? "charging" : (state.pluggedIn ? (percent == 100 ? "fully_charged" : "plugged_in") : "on_battery")
        return "\(percent)% · \(L10n.text(key))"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        menu.removeAllItems()
        add("Jin", to: menu)
        add(statusText, to: menu)
        if let minutes = state.minutes, state.charging || !state.pluggedIn {
            add(L10n.duration(minutes: minutes, charging: state.charging), to: menu)
        }
        menu.addItem(.separator())
        let percent = add(L10n.text("show_percentage"), action: #selector(togglePercentage), to: menu)
        percent.state = showPercentage ? .on : .off
        let loginStatus = SMAppService.mainApp.status
        let loginKey = loginStatus == .requiresApproval ? "login_approval" : "launch_at_login"
        let login = add(L10n.text(loginKey), action: #selector(toggleLogin), to: menu)
        login.state = loginStatus == .enabled || loginStatus == .requiresApproval ? .on : .off
        menu.addItem(.separator())
        add(L10n.text("about"), action: #selector(about), to: menu)
        add(L10n.text("quit"), action: #selector(quit), to: menu).keyEquivalent = "q"
    }

    @discardableResult
    private func add(_ title: String, action: Selector? = nil, to menu: NSMenu) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        menu.addItem(entry)
        return entry
    }

    @objc private func togglePercentage() {
        showPercentage.toggle()
        UserDefaults.standard.set(showPercentage, forKey: "showPercentage")
        updateTitle()
    }

    @objc private func toggleLogin() {
        do {
            switch SMAppService.mainApp.status {
            case .enabled: try SMAppService.mainApp.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = L10n.text("login_error_title")
            alert.informativeText = L10n.text("login_error_body") + "\n" + error.localizedDescription
            alert.addButton(withTitle: L10n.text("ok"))
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func about() {
        NSApp.activate(ignoringOtherApps: true)
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .credits: NSAttributedString(string: L10n.text("credits"))
        ]
        // 系统自动生成的深色图标会降低电量条对比度。只在打开面板时读取原图。
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            options[.applicationIcon] = icon
        }
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
