import AppKit
import CoreGraphics

enum SelectionKind {
    case point
    case area
}

enum SelectionResult {
    case point(CGPoint)
    case area(CGRect)
}

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class SelectionView: NSView {
    let kind: SelectionKind
    var onFinish: ((SelectionResult?) -> Void)?

    private var dragStart: CGPoint?
    private var dragCurrent: CGPoint?
    private var hoverPoint: CGPoint?
    private var trackingArea: NSTrackingArea?

    init(frame: NSRect, kind: SelectionKind) {
        self.kind = kind
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    private func localPoint(for event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    private func cgPoint(forLocal local: CGPoint) -> CGPoint {
        guard let window else { return .zero }
        let windowPoint = convert(local, to: nil)
        let screenPoint = window.convertToScreen(NSRect(origin: windowPoint, size: .zero)).origin
        return ScreenGeometry.cgPoint(fromAppKit: screenPoint)
    }

    override func mouseMoved(with event: NSEvent) {
        hoverPoint = localPoint(for: event)
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let local = localPoint(for: event)
        if kind == .point {
            onFinish?(.point(cgPoint(forLocal: local)))
            return
        }
        dragStart = local
        dragCurrent = local
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard kind == .area, dragStart != nil else { return }
        dragCurrent = localPoint(for: event)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard kind == .area, let start = dragStart else { return }
        let end = localPoint(for: event)
        let a = cgPoint(forLocal: start)
        let b = cgPoint(forLocal: end)
        let rect = CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
        dragStart = nil
        dragCurrent = nil
        if rect.width < 8 || rect.height < 8 {
            NSSound.beep()
            needsDisplay = true
            return
        }
        onFinish?(.area(rect))
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onFinish?(nil)
            return
        }
        super.keyDown(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSColor.black.withAlphaComponent(0.30).setFill()
        NSBezierPath(rect: bounds).fill()

        if kind == .point, let hover = hoverPoint {
            drawCrosshair(at: hover)
        }

        if kind == .area, let start = dragStart, let current = dragCurrent {
            let rect = NSRect(
                x: min(start.x, current.x),
                y: min(start.y, current.y),
                width: abs(current.x - start.x),
                height: abs(current.y - start.y)
            )
            NSColor.systemGreen.withAlphaComponent(0.22).setFill()
            NSBezierPath(rect: rect).fill()
            NSColor.systemGreen.setStroke()
            let border = NSBezierPath(rect: rect.insetBy(dx: 1, dy: 1))
            border.lineWidth = 3
            border.stroke()
            drawText(
                String(format: "%.0f × %.0f", rect.width, rect.height),
                at: NSPoint(x: rect.minX + 12, y: rect.minY + 12),
                fontSize: 16,
                background: true
            )
        }

        let instruction: String
        switch kind {
        case .point:
            instruction = "Click anywhere to choose the click point    ·    Esc to cancel"
        case .area:
            instruction = "Drag a rectangle to choose the click area    ·    Esc to cancel"
        }
        drawText(instruction, at: NSPoint(x: bounds.midX, y: bounds.maxY - 76), fontSize: 22, centered: true, background: true)
    }

    private func drawCrosshair(at point: CGPoint) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: point.x - 18, y: point.y))
        path.line(to: NSPoint(x: point.x + 18, y: point.y))
        path.move(to: NSPoint(x: point.x, y: point.y - 18))
        path.line(to: NSPoint(x: point.x, y: point.y + 18))
        path.lineWidth = 2
        NSColor.white.setStroke()
        path.stroke()

        NSColor.systemGreen.withAlphaComponent(0.8).setStroke()
        let ring = NSBezierPath(ovalIn: NSRect(x: point.x - 10, y: point.y - 10, width: 20, height: 20))
        ring.lineWidth = 2
        ring.stroke()
    }

    private func drawText(
        _ text: String,
        at point: NSPoint,
        fontSize: CGFloat,
        centered: Bool = false,
        background: Bool = false
    ) {
        let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white
        ]
        let string = NSAttributedString(string: text, attributes: attrs)
        let size = string.size()
        var origin = point
        if centered {
            origin.x -= size.width / 2
        }

        if background {
            let box = NSRect(
                x: origin.x - 18,
                y: origin.y - 10,
                width: size.width + 36,
                height: size.height + 20
            )
            NSColor.black.withAlphaComponent(0.66).setFill()
            NSBezierPath(roundedRect: box, xRadius: 12, yRadius: 12).fill()
        }

        string.draw(at: origin)
    }
}

final class SelectionOverlayController {
    static let shared = SelectionOverlayController()

    private var window: OverlayWindow?
    private var completion: ((SelectionResult?) -> Void)?
    private var keyMonitor: Any?

    private init() {}

    func begin(kind: SelectionKind, completion: @escaping (SelectionResult?) -> Void) {
        guard window == nil else { return }
        self.completion = completion

        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            completion(nil)
            self.completion = nil
            return
        }

        let union = screens.dropFirst().reduce(screens[0].frame) { $0.union($1.frame) }
        let overlay = OverlayWindow(
            contentRect: union,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = false
        overlay.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))
        overlay.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        overlay.ignoresMouseEvents = false
        overlay.acceptsMouseMovedEvents = true
        overlay.isReleasedWhenClosed = false

        let view = SelectionView(frame: NSRect(origin: .zero, size: union.size), kind: kind)
        view.onFinish = { [weak self] result in
            self?.finish(result)
        }
        overlay.contentView = view
        overlay.makeFirstResponder(view)

        window = overlay
        NSApp.activate(ignoringOtherApps: true)
        overlay.makeKeyAndOrderFront(nil)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.window != nil else { return event }
            if event.keyCode == 53 {
                self.finish(nil)
                return nil
            }
            return event
        }
    }

    private func finish(_ result: SelectionResult?) {
        guard let overlay = window else { return }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        completion?(result)
        completion = nil
        overlay.orderOut(nil)
        overlay.close()
        window = nil
    }
}
