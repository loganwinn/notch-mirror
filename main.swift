// Notch Mirror: click the MacBook notch to drop a mirrored camera preview out of it (Hand Mirror, notch edition).
import AppKit
import AVFoundation
import ServiceManagement

let previewSize = NSSize(width: 360, height: 240)

final class HotspotView: NSView {
    var onClick: () -> Void = {}
    var onRightClick: (NSEvent) -> Void = { _ in }
    override func mouseDown(with e: NSEvent) { onClick() }
    override func rightMouseDown(with e: NSEvent) { onRightClick(e) }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
}

// Keeps the camera layer filling the panel (below the notch) at every size, including mid-animation.
final class MirrorView: NSView {
    var preview: CALayer?
    var notchHeight: CGFloat = 32
    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        preview?.frame = NSRect(x: 10, y: 10, width: max(0, bounds.width - 20), height: max(0, bounds.height - notchHeight - 20))
        CATransaction.commit()
    }
}

final class App: NSObject, NSApplicationDelegate {
    let session = AVCaptureSession()
    var hotspot: NSPanel!
    var mirror: NSPanel!
    var preview: AVCaptureVideoPreviewLayer!
    var outsideMonitor: Any?
    var keyMonitor: Any?
    var isOpen = false

    func applicationDidFinishLaunching(_ n: Notification) {
        try? SMAppService.mainApp.register() // launch at login
        buildWindows()
        NotificationCenter.default.addObserver(self, selector: #selector(layout),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        // Re-assert the hotspot on every desktop switch so it is clickable on whichever Space is active.
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    // Built-in screen with a notch, or the main screen as a fallback.
    var screen: NSScreen { NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main! }

    var notchRect: NSRect {
        let s = screen, f = s.frame
        let h = max(s.safeAreaInsets.top, NSStatusBar.system.thickness)
        if let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            return NSRect(x: f.minX + l.maxX, y: f.maxY - h, width: r.minX - l.maxX, height: h)
        }
        return NSRect(x: f.midX - 100, y: f.maxY - h, width: 200, height: h) // no notch: center of menu bar
    }

    func panel(_ rect: NSRect) -> NSPanel {
        let p = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.hidesOnDeactivate = false // panels hide when the app deactivates by default
        return p
    }

    func buildWindows() {
        hotspot = panel(notchRect)
        let hv = HotspotView()
        hv.onClick = { [weak self] in self?.toggle() }
        hv.onRightClick = { [weak self] e in self?.showMenu(e, in: hv) }
        hotspot.contentView = hv
        hotspot.ignoresMouseEvents = false // explicit false = clickable even though fully transparent
        hotspot.orderFrontRegardless()

        mirror = panel(openRect)
        mirror.hasShadow = true
        let mv = MirrorView()
        mv.wantsLayer = true
        mv.layer?.backgroundColor = NSColor.black.cgColor
        mv.layer?.cornerRadius = 22
        mv.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner] // round bottom only, top merges into notch
        mv.layer?.masksToBounds = true
        preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.cornerRadius = 14
        preview.masksToBounds = true
        mv.layer?.addSublayer(preview)
        mv.preview = preview
        mirror.contentView = mv
        selectCamera(AVCaptureDevice.default(for: .video))
    }

    var openRect: NSRect {
        let n = notchRect
        let w = max(previewSize.width, n.width + 40), h = previewSize.height + n.height + 10
        return NSRect(x: n.midX - w / 2, y: n.maxY - h, width: w, height: h)
    }

    @objc func layout() {
        hotspot.setFrame(notchRect, display: true)
        if isOpen { mirror.setFrame(openRect, display: true); layoutPreview() }
    }

    func layoutPreview() {
        let mv = mirror.contentView as! MirrorView
        mv.notchHeight = notchRect.height
        mv.needsLayout = true
    }

    @objc func spaceChanged() {
        close()
        hotspot.orderFrontRegardless()
    }

        func toggle() { isOpen ? close() : open() }

    func open() {
        guard !isOpen else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in if ok { DispatchQueue.main.async { self.open() } } }
            return
        case .denied, .restricted:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
            return
        default: break
        }
        isOpen = true
        DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
        // Grow out of the notch.
        mirror.setFrame(notchRect, display: false)
        layoutPreview()
        mirror.alphaValue = 0
        mirror.orderFrontRegardless()
        hotspot.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.28
            c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1.0)
            mirror.animator().setFrame(openRect, display: true)
            mirror.animator().alphaValue = 1
        }
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.close() }
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] e in if e.keyCode == 53 { self?.close() } }
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        [outsideMonitor, keyMonitor].compactMap { $0 }.forEach(NSEvent.removeMonitor)
        outsideMonitor = nil; keyMonitor = nil
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.2
            mirror.animator().setFrame(notchRect, display: true)
            mirror.animator().alphaValue = 0
        }, completionHandler: {
            self.mirror.orderOut(nil)
            DispatchQueue.global(qos: .userInitiated).async { self.session.stopRunning() } // camera light off
        })
    }

    func selectCamera(_ device: AVCaptureDevice?) {
        guard let device, let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        session.inputs.forEach(session.removeInput)
        if session.canAddInput(input) { session.addInput(input) }
        session.commitConfiguration()
        if let c = preview.connection, c.isVideoMirroringSupported {
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = true
        }
        UserDefaults.standard.set(device.uniqueID, forKey: "camera")
    }

    var cameras: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
                                         mediaType: .video, position: .unspecified).devices
    }

    func showMenu(_ e: NSEvent, in view: NSView) {
        let m = NSMenu()
        let current = (session.inputs.first as? AVCaptureDeviceInput)?.device.uniqueID
        for cam in cameras {
            let item = NSMenuItem(title: cam.localizedName, action: #selector(pickCamera(_:)), keyEquivalent: "")
            item.representedObject = cam
            item.target = self
            item.state = cam.uniqueID == current ? .on : .off
            m.addItem(item)
        }
        m.addItem(.separator())
        m.addItem(NSMenuItem(title: "Quit Notch Mirror", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        NSMenu.popUpContextMenu(m, with: e, for: view)
    }

    @objc func pickCamera(_ sender: NSMenuItem) { selectCamera(sender.representedObject as? AVCaptureDevice) }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
