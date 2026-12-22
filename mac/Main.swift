import AppKit
import WebKit

final class TimerWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class DragHandle: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
}

// A native control also accepts the click that activates the clock.
final class MinimizeButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let ink = NSColor(srgbRed: 0.125, green: 0.17, blue: 0.145, alpha: 1)
        ink.setFill()
        bounds.fill()
        let fill = isHighlighted ? NSColor(srgbRed: 0.85, green: 0.60, blue: 0.22, alpha: 1)
                                 : NSColor(srgbRed: 1, green: 0.8, blue: 0.35, alpha: 1)
        fill.setFill()
        bounds.insetBy(dx: 2, dy: 2).fill()
        ink.setFill()
        NSRect(x: bounds.midX - 7, y: bounds.midY - 2, width: 14, height: 4).fill()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    var window: NSWindow!
    var webView: WKWebView!
    let clockFaces = DragHandle(frame: .zero)
    let minimizeButton = MinimizeButton(frame: .zero)
    var activity: NSObjectProtocol?
    var heartbeat: Timer?
    var currentState = "ready"
    var smokeTest = CommandLine.arguments.contains("--smoke-test")

    func applicationDidFinishLaunching(_ notification: Notification) {
        makeMenus()
        let config = WKWebViewConfiguration()
        if smokeTest { config.websiteDataStore = .nonPersistent() }
        config.mediaTypesRequiringUserActionForPlayback = []
        config.suppressesIncrementalRendering = true
        config.userContentController.add(self, name: "interval")
        if !smokeTest, let settings = UserDefaults.standard.dictionary(forKey: "timerSettings"),
           let json = try? JSONSerialization.data(withJSONObject: settings),
           let text = String(data: json, encoding: .utf8) {
            config.userContentController.addUserScript(WKUserScript(source: "window.littleIntervalSettings = \(text);", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")
        webView.allowsBackForwardNavigationGestures = false
        window = TimerWindow(contentRect: NSRect(x: 0, y: 0, width: 580, height: 310), styleMask: [.borderless, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Little Interval"
        window.isOpaque = false
        window.isMovable = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = .clear
        window.hasShadow = false
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 580, height: 310))
        window.contentView = container
        webView.frame = container.bounds
        webView.autoresizingMask = [.width, .height]
        container.addSubview(webView)
        let bridge = DragHandle(frame: NSRect(x: 271, y: 252, width: 38, height: 48))
        bridge.autoresizingMask = [.minYMargin]
        for handle in [bridge, clockFaces] {
            handle.toolTip = "Drag to move"
            container.addSubview(handle)
        }
        minimizeButton.isBordered = false
        minimizeButton.title = ""
        minimizeButton.toolTip = "Minimize (⌘M)"
        minimizeButton.setAccessibilityLabel("Minimize timer")
        minimizeButton.target = self
        minimizeButton.action = #selector(minimizeTimer)
        container.addSubview(minimizeButton)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web") else {
            fail("The timer resources could not be found.")
            return
        }
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        heartbeat = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self, self.currentState == "running" else { return }
            self.webView.evaluateJavaScript("window.littleIntervalTick?.()", completionHandler: nil)
        }
        RunLoop.main.add(heartbeat!, forMode: .common)
        if smokeTest {
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self.fail("Native app check timed out.") }
        }
    }

    func makeMenus() {
        let menu = NSMenu()
        NSApp.mainMenu = menu
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu(title: "Little Interval")
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "About Little Interval", action: #selector(about), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Little Interval", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Little Interval", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let timerItem = NSMenuItem()
        menu.addItem(timerItem)
        let timerMenu = NSMenu(title: "Timer")
        timerItem.submenu = timerMenu
        timerMenu.addItem(withTitle: "Start / Pause", action: #selector(toggleTimer), keyEquivalent: "\r")
        timerMenu.addItem(withTitle: "Reset Session", action: #selector(resetTimer), keyEquivalent: "n")
        timerMenu.addItem(withTitle: "Skip Interval", action: #selector(skipTimer), keyEquivalent: "]")
        timerMenu.addItem(.separator())
        // Use the shifted character so Toggle Sound leaves plain ⌘M to Minimize.
        timerMenu.addItem(withTitle: "Toggle Sound", action: #selector(toggleSound), keyEquivalent: "M")
        timerMenu.addItem(withTitle: "Settings…", action: #selector(toggleSettings), keyEquivalent: ",")
        for item in timerMenu.items { item.target = self }

        let editItem = NSMenuItem()
        menu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let windowItem = NSMenuItem()
        menu.addItem(windowItem)
        let windowMenu = NSMenu(title: "Window")
        windowItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "Minimize", action: #selector(minimizeTimer), keyEquivalent: "m").target = self
        NSApp.windowsMenu = windowMenu
    }

    @objc func about() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Little Interval",
            .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1",
            .credits: NSAttributedString(string: "Work and rest interval timer.")
        ])
    }
    func click(_ id: String) { webView.evaluateJavaScript("document.getElementById('\(id)').click()", completionHandler: nil) }
    @objc func toggleTimer() { click("start") }
    @objc func resetTimer() { click("reset") }
    @objc func skipTimer() { click("skip") }
    @objc func toggleSound() { click("sound") }
    @objc func toggleSettings() { click("settings-toggle") }
    @objc func minimizeTimer() {
        // performMiniaturize needs a title-bar button, which this window doesn't have.
        if !window.isMiniaturized { window.miniaturize(nil) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        return false
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        if type == "close" { window.close(); return }
        if type == "resize", let height = body["height"] as? Double, height.isFinite,
           let faces = body["faces"] as? [Double], faces.count == 4,
           let button = body["minimize"] as? [Double], button.count == 4 {
            let newHeight = CGFloat(max(240, min(760, height)))
            var frame = window.frame
            frame.origin.y += frame.height - newHeight
            frame.size.height = newHeight
            if let screen = window.screen, frame.minY < screen.visibleFrame.minY { frame.origin.y = screen.visibleFrame.minY }
            window.setFrame(frame, display: true)
            // AppKit's content origin is at the bottom left. Keep the controls
            // aligned when the settings drawer changes the window height.
            func nativeFrame(_ rect: [Double]) -> NSRect {
                NSRect(x: rect[0], y: newHeight - rect[1] - rect[3], width: rect[2], height: rect[3])
            }
            clockFaces.frame = nativeFrame(faces)
            minimizeButton.frame = nativeFrame(button)
            return
        }
        if type == "settings", let settings = body["settings"] as? [String: Any], !smokeTest {
            UserDefaults.standard.set(settings, forKey: "timerSettings")
        }
        if type == "state", let state = body["state"] as? String {
            currentState = state
            let time = body["time"] as? String ?? ""
            let phase = body["phase"] as? String == "rest" ? "Rest" : "Work"
            window.title = state == "ready" ? "Little Interval" : state == "complete" ? "Complete — Little Interval" : "\(time) · \(phase)\(state == "paused" ? " · Paused" : "") — Little Interval"
            NSApp.dockTile.badgeLabel = state == "running" ? time : state == "paused" ? "Ⅱ" : nil
            if state == "running", activity == nil {
                activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .idleSystemSleepDisabled], reason: "Running a work and rest timer")
            } else if state != "running", let active = activity {
                ProcessInfo.processInfo.endActivity(active)
                activity = nil
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url,
              let root = Bundle.main.resourceURL?.appendingPathComponent("Web").standardizedFileURL,
              url.isFileURL,
              url.standardizedFileURL.path.hasPrefix(root.path + "/") else {
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard smokeTest else { return }
        let script = """
        (() => {
          const $ = id => document.getElementById(id);
          if (typeof IntervalTimer !== 'function') throw Error('Timing engine did not load');
          if (document.querySelectorAll('.digital-time svg rect').length < 56) throw Error('Clock digits did not render');
          if (getComputedStyle(document.body).backgroundColor !== 'rgba(0, 0, 0, 0)') throw Error('Background is not transparent');
          if (getComputedStyle($('timer-panel')).width !== '580px') throw Error('Chess clock layout did not load');
          $('settings-toggle').click();
          if ($('settings').hidden) throw Error('Settings did not open');
          const soundWasOn = $('sound').getAttribute('aria-pressed') === 'true';
          if(soundWasOn) $('sound').click();
          $('work-paddle').click();
          if (!$('timer-panel').classList.contains('running')) throw Error('Start failed');
          $('start').click();
          if ($('start-label').textContent !== 'Resume') throw Error('Pause failed');
          $('work-paddle').click();
          $('work-paddle').click();
          if (!$('rest-display').classList.contains('active')) throw Error('Paddle switching failed');
          if (!$('work-paddle').disabled || $('rest-paddle').disabled) throw Error('Paddle state failed');
          $('start').click();
          $('skip').click();
          if (!$('work-display').classList.contains('active') && $('status').textContent !== 'COMPLETE') throw Error('Skip failed');
          $('reset').click();
          if ($('workMin').disabled) throw Error('Reset failed');
          $('settings-toggle').click();
          if (!$('settings').hidden) throw Error('Settings did not close');
          if(soundWasOn) $('sound').click();
          return 'PASS: native WKWebView loaded all resources; start, pause, skip, reset, and sound controls work.';
        })()
        """
        webView.evaluateJavaScript(script) { result, error in
            if let error = error { self.fail(error.localizedDescription); return }
            guard self.currentState == "ready", self.activity == nil else { self.fail("Native state bridge failed."); return }
            guard !self.window.isOpaque, self.window.backgroundColor.alphaComponent == 0, !self.window.styleMask.contains(.titled) else { self.fail("Native window is not transparent and borderless."); return }
            print(result ?? "PASS")
            print("PASS: native state bridge and activity lifecycle.")
            Task { @MainActor in
                do { try await self.checkWindowControls() }
                catch { self.fail(error.localizedDescription) }
            }
        }
    }

    // Exercise the actual window as well as the web content. Use only this
    // app's menu and controls so the test needs no system accessibility access.
    @MainActor private func checkWindowControls() async throws {
        func pressCommandM(shift: Bool = false) {
            let key = shift ? "M" : "m"
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: shift ? [.command, .shift] : .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 46),
                NSApp.mainMenu?.performKeyEquivalent(with: event) == true
            else { return fail("Menu shortcut was not handled.") }
        }
        pressCommandM(shift: true)
        try await Task.sleep(nanoseconds: 250_000_000)
        let sound = try await webView.evaluateJavaScript("document.getElementById('sound').getAttribute('aria-pressed')")
        guard sound as? String == "false", !window.isMiniaturized else { return fail("Shift-Command-M failed.") }
        toggleTimer()
        for useShortcut in [false, true] {
            let trigger = useShortcut ? "Command-M" : "Yellow button"
            if useShortcut { toggleSettings() }
            try await Task.sleep(nanoseconds: 300_000_000)
            guard let content = window.contentView, window.isMovable,
                  clockFaces.acceptsFirstMouse(for: nil), minimizeButton.acceptsFirstMouse(for: nil)
            else { return fail("Clock cannot respond to the first mouse click.") }
            func target(_ x: CGFloat, _ y: CGFloat) -> NSView? {
                content.hitTest(NSPoint(x: x, y: content.bounds.height - y))
            }
            guard target(150, 155) === clockFaces, target(430, 155) === clockFaces, target(290, 250) === clockFaces,
                  target(150, 25)?.isDescendant(of: webView) == true,
                  target(290, 285)?.isDescendant(of: webView) == true,
                  target(81, 285) === minimizeButton
            else { return fail("Drag or button target is misaligned.") }
            if useShortcut { pressCommandM() } else { minimizeButton.performClick(nil) }
            try await Task.sleep(nanoseconds: 800_000_000)
            guard window.isMiniaturized, currentState == "running", activity != nil
            else { return fail("\(trigger): minimized=\(window.isMiniaturized), visible=\(window.isVisible), session=\(currentState), activity=\(activity != nil)") }
            let badge = NSApp.dockTile.badgeLabel
            try await Task.sleep(nanoseconds: 1_400_000_000)
            guard window.isMiniaturized, badge != nil, badge != NSApp.dockTile.badgeLabel
            else { return fail("Countdown did not advance in the Dock.") }
            _ = applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
            try await Task.sleep(nanoseconds: 900_000_000)
            guard window.isVisible, !window.isMiniaturized, currentState == "running"
            else { return fail("Restoring a running timer failed.") }
        }
        print("PASS: drag and button targets, Shift-Command-M, minimize button, Command-M, Dock countdown and restore.")
        fflush(stdout)
        NSApp.terminate(nil)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error.localizedDescription) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }
    func fail(_ message: String) {
        if smokeTest {
            fputs("FAIL: \(message)\n", stderr)
            exit(1)
        }
        let alert = NSAlert()
        alert.messageText = "Little Interval couldn’t open"
        alert.informativeText = message
        alert.runModal()
        NSApp.terminate(nil)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) {
        heartbeat?.invalidate()
        if let activity = activity { ProcessInfo.processInfo.endActivity(activity) }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
