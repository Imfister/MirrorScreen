import AppKit
import Carbon.HIToolbox
import ScreenCaptureKit
import AVFoundation

let flip = CATransform3DMakeScale(-1, 1, 1)
let signature: OSType = 0x4D495252

func shortcut(_ key: Int, _ modifiers: Int, _ id: UInt32) -> EventHotKeyRef? {
    var ref: EventHotKeyRef?
    RegisterEventHotKey(UInt32(key), UInt32(modifiers),
                        EventHotKeyID(signature: signature, id: id),
                        GetApplicationEventTarget(), 0, &ref)
    return ref
}

final class Feed: NSObject, SCStreamOutput, SCStreamDelegate {
    let layer = AVSampleBufferDisplayLayer()
    var failed: ((Error) -> Void)?
    var started: (() -> Void)?

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        failed?(error)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard sample.isValid, sample.imageBuffer != nil else { return }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true) {
            let frame = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(frame, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        let renderer = layer.sampleBufferRenderer
        if let error = renderer.error { failed?(error); return }
        guard renderer.isReadyForMoreMediaData else { return }
        renderer.enqueue(sample)
        started?()
        started = nil
    }
}

final class Mirror: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var toggleKey: EventHotKeyRef?
    var escapeKey: EventHotKeyRef?
    var panel: NSPanel?
    var stream: SCStream?
    var currentFeed: Feed?
    var session: UUID?

    func applicationDidFinishLaunching(_ notification: Notification) {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                  eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var key = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard key.signature == signature else { return OSStatus(eventNotHandledErr) }
            if key.id == 1 { mirror.toggle() } else { mirror.stop() }
            return noErr
        }, 1, &event, nil, nil)
        toggleKey = shortcut(kVK_ANSI_M, optionKey, 1)
        let menu = NSMenu()
        menu.addItem(actionItem)
        actionItem.target = self
        actionItem.keyEquivalentModifierMask = [.option]
        if toggleKey != nil { actionItem.keyEquivalent = "m" }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit MirrorScreen", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        item.menu = menu
        refresh()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(stop),
            name: NSWorkspace.screensDidSleepNotification, object: nil)
    }

    let actionItem = NSMenuItem(title: "", action: #selector(toggle), keyEquivalent: "")

    // Scale the app icon's two panels to the menu bar, with a slightly thicker divider.
    private let menuIcon = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSColor.white.setFill()
        NSBezierPath(roundedRect: NSRect(x: 8.25, y: 0.5, width: 1.5, height: 17),
                     xRadius: 0.75, yRadius: 0.75).fill()
        let transform = NSAffineTransform()
        transform.translateX(by: 9, yBy: 9)
        transform.scale(by: 0.029)
        transform.translateX(by: -512, yBy: -512)
        transform.concat()
        for side: CGFloat in [-1,1] {
            func p(_ x:CGFloat,_ y:CGFloat)->NSPoint { NSPoint(x:512+side*x,y:y) }
            let wing=NSBezierPath()
            wing.move(to:p(70,305))
            wing.line(to:p(70,719))
            wing.curve(to:p(106,744),controlPoint1:p(70,743),controlPoint2:p(87,752))
            wing.line(to:p(278,669))
            wing.curve(to:p(300,632),controlPoint1:p(295,661),controlPoint2:p(300,653))
            wing.line(to:p(300,392))
            wing.curve(to:p(278,355),controlPoint1:p(300,371),controlPoint2:p(295,363))
            wing.line(to:p(106,280))
            wing.curve(to:p(70,305),controlPoint1:p(87,272),controlPoint2:p(70,281))
            wing.close()
            wing.fill()
        }
        return true
    }

    func refresh() {
        let active = session != nil
        let title = active ? "Restore Screen" : "Flip Screen"
        menuIcon.isTemplate = false
        menuIcon.accessibilityDescription = title
        item.button?.image = menuIcon
        actionItem.title = title
        item.button?.toolTip = title + (toggleKey == nil ? "" : "  ⌥M")
    }

    @objc func stop() {
        session = nil
        panel?.orderOut(nil)
        panel = nil
        if let escapeKey { UnregisterEventHotKey(escapeKey) }
        escapeKey = nil
        stream?.stopCapture(completionHandler: nil)
        stream = nil
        currentFeed = nil
        refresh()
    }

    func alert(_ title: String, _ details: String, settings: Bool = false) {
        stop()
        let box = NSAlert()
        box.messageText = title
        box.informativeText = details
        if settings { box.addButton(withTitle: "Open Settings") }
        box.addButton(withTitle: "Close")
        NSApp.activate(ignoringOtherApps: true)
        if box.runModal() == .alertFirstButtonReturn, settings {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        }
    }

    @objc func toggle() {
        guard session == nil else { stop(); return }
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            alert("Allow Screen Recording for MirrorScreen",
                  "Allow access in Privacy & Security, then restart MirrorScreen. Frames stay on your Mac and are never saved.", settings: true)
            return
        }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main,
              let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { return }
        let token = UUID()
        session = token
        escapeKey = shortcut(kVK_Escape, 0, 2)
        refresh()
        let window = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                     backing: .buffered, defer: false)
        window.setFrame(screen.frame, display: false)
        window.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
        window.collectionBehavior = [.canJoinAllApplications, .canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.hasShadow = false
        window.backgroundColor = .clear
        window.isOpaque = false
        panel = window
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now()+8) { [weak self] in
            guard let self, self.session == token, self.currentFeed?.layer.isReadyForDisplay != true else { return }
            self.alert("No image received", "Check Screen Recording access in System Settings.", settings: true)
        }
        Task { @MainActor [self, window] in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                guard session == token else { return }
                guard let display = content.displays.first(where: { $0.displayID == id }) else {
                    alert("Display unavailable", "Try flipping the screen again.")
                    return
                }
                let filter: SCContentFilter
                if let overlay = content.windows.first(where: { $0.windowID == CGWindowID(window.windowNumber) }) {
                    filter = SCContentFilter(display: display, excludingWindows: [overlay])
                } else if let app = content.applications.first(where: { $0.processID == getpid() }) {
                    filter = SCContentFilter(display: display, excludingApplications: [app], exceptingWindows: [])
                } else {
                    alert("Could not exclude the mirror window", "Restart MirrorScreen.")
                    return
                }
                let config = SCStreamConfiguration()
                config.width = Int(screen.frame.width * screen.backingScaleFactor)
                config.height = Int(screen.frame.height * screen.backingScaleFactor)
                config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
                config.showsCursor = false
                config.capturesAudio = false
                config.queueDepth = 3
                let feed = Feed()
                currentFeed = feed
                let view = window.contentView!
                view.wantsLayer = true
                feed.layer.frame = view.bounds
                feed.layer.transform = flip
                feed.layer.videoGravity = .resize
                view.layer?.addSublayer(feed.layer)
                feed.started = { [weak self, weak window] in
                    if self?.session == token { window?.backgroundColor = .black }
                }
                feed.failed = { [weak self] error in
                    DispatchQueue.main.async {
                        guard self?.session == token else { return }
                        self?.alert("Screen mirroring stopped", error.localizedDescription)
                    }
                }
                let capture = SCStream(filter: filter, configuration: config, delegate: feed)
                try capture.addStreamOutput(feed, type: .screen, sampleHandlerQueue: .main)
                stream = capture
                try await capture.startCapture()
                if session != token { try? await capture.stopCapture() }
            } catch {
                if session == token { alert("Could not flip the screen", error.localizedDescription) }
            }
        }
    }
}

let mirror = Mirror()
NSApplication.shared.delegate = mirror
NSApplication.shared.run()
