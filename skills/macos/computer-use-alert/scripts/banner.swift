// cu-banner: a click-through "Claude is using the computer" overlay for macOS.
//
// Draws a coloured frame around every connected screen plus a banner at the top.
// The windows ignore the mouse, never take focus and sit above normal windows, so
// computer-use clicks and the user's own clicks pass straight through.
//
// It exits on its own when the heartbeat file has not been touched for
// `idle` seconds (the hook touches it on every computer-use call), so a crashed
// or forgotten session never leaves the frame on screen.
//
// Usage: cu-banner <text> <heartbeat-file> <idle-seconds> [hex-colour]

import Cocoa

let args = CommandLine.arguments
let text = args.count > 1 ? args[1] : "Claude is using the computer"
let heartbeat = args.count > 2 ? args[2] : ""
let idle = args.count > 3 ? Double(args[3]) ?? 180 : 180
let hex = args.count > 4 ? args[4] : "#FF3B30"

func colour(_ h: String) -> NSColor {
    var s = h.trimmingCharacters(in: .whitespaces)
    if s.hasPrefix("#") { s.removeFirst() }
    guard s.count == 6, let v = UInt32(s, radix: 16) else { return .systemRed }
    return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
                   green: CGFloat((v >> 8) & 0xFF) / 255,
                   blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}
let accent = colour(hex)

final class FrameView: NSView {
    let label: String
    init(frame: NSRect, label: String) { self.label = label; super.init(frame: frame) }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirty: NSRect) {
        accent.withAlphaComponent(0.85).setStroke()
        let frame = NSBezierPath(rect: bounds.insetBy(dx: 6, dy: 6))
        frame.lineWidth = 12
        frame.stroke()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 30),
            .foregroundColor: NSColor.white,
        ]
        let s = NSAttributedString(string: label, attributes: attrs)
        let size = s.size()
        let w = min(size.width + 60, bounds.width - 40), h = size.height + 28
        let box = NSRect(x: (bounds.width - w) / 2, y: bounds.height - h - 60, width: w, height: h)
        accent.withAlphaComponent(0.92).setFill()
        NSBezierPath(roundedRect: box, xRadius: 14, yRadius: 14).fill()
        s.draw(at: NSPoint(x: box.minX + 30, y: box.minY + 14))
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // no Dock icon, never becomes the active app

var panels: [NSPanel] = []
func buildPanels() {
    panels.forEach { $0.orderOut(nil) }
    panels = NSScreen.screens.map { screen in
        let p = NSPanel(contentRect: screen.frame,
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.level = .screenSaver
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.contentView = FrameView(frame: NSRect(origin: .zero, size: screen.frame.size), label: text)
        p.setFrame(screen.frame, display: true)
        p.orderFrontRegardless()
        return p
    }
}
buildPanels()

// Monitors plugged in or removed while the banner is up: redraw on every screen.
NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                       object: nil, queue: .main) { _ in buildPanels() }

// Idle watchdog: exit when the heartbeat file goes stale (or disappears).
Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
    guard !heartbeat.isEmpty else { return }
    let attrs = try? FileManager.default.attributesOfItem(atPath: heartbeat)
    guard let m = attrs?[.modificationDate] as? Date else { exit(0) }
    if Date().timeIntervalSince(m) > idle { exit(0) }
}

signal(SIGTERM) { _ in exit(0) }
signal(SIGINT) { _ in exit(0) }
app.run()
