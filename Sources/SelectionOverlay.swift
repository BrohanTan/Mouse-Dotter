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

final class SelectionSession {
    let kind: SelectionKind
    let language: AppLanguage
    var dragStart: CGPoint?
    var dragCurrent: CGPoint?

    init(kind: SelectionKind, language: AppLanguage) {
        self.kind = kind
        self.language = language
    }

    var selectionRect: CGRect? {
        guard let start = dragStart, let current = dragCurrent else { return nil }
        return CGRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
    }
}

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class SelectionView: NSView {
    let session: SelectionSession
    let screenFrame: NSRect

    init(frame: NSRect, screenFrame: NSRect, session: SelectionSession) {
        self.screenFrame = screenFrame
        self.session = session
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { false }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSColor.black.withAlphaComponent(0.30).setFill()
        NSBezierPath(rect: bounds).fill()

        if let selection = session.selectionRect, selection.width > 0, selection.height > 0 {
            let local = localRect(forCG: selection)
            let clipped = local.intersection(bounds)
            if !clipped.isNull, clipped.width > 0, clipped.height > 0 {
                NSColor.systemGreen.withAlphaComponent(0.22).setFill()
                NSBezierPath(rect: clipped).fill()

                NSColor.systemGreen.setStroke()
                let border = NSBezierPath(rect: local.insetBy(dx: 1, dy: 1))
                border.lineWidth = 3
                border.stroke()

                drawText(
                    String(format: "%.0f × %.0f", selection.width, selection.height),
                    at: NSPoint(x: local.minX + 12, y: local.minY + 12),
                    fontSize: 16,
                    background: true
                )
            }
        }

        let instructionKey = session.kind == .point
            ? "Click anywhere to choose the click point · Esc to cancel"
            : "Drag a rectangle to choose the click area · Esc to cancel"
        let instruction = L10n.text(instructionKey, language: session.language)
        drawText(instruction, at: NSPoint(x: bounds.midX, y: bounds.maxY - 76), fontSize: 22, centered: true, background: true)
    }

    /// Convert a CoreGraphics global rectangle to this view's local coordinates.
    private func localRect(forCG rect: CGRect) -> NSRect {
        let appKit = ScreenGeometry.appKitRect(fromCG: rect)
        return appKit.offsetBy(dx: -screenFrame.minX, dy: -screenFrame.minY)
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

/// One overlay window per screen. A single window spanning the union of all
/// screens is not reliable: macOS can reposition or constrain it, and mixed
/// display scales make its coordinate mapping unpredictable.
final class SelectionOverlayController {
    static let shared = SelectionOverlayController()

    private var windows: [OverlayWindow] = []
    private var views: [SelectionView] = []
    private var session: SelectionSession?
    private var completion: ((SelectionResult?) -> Void)?
    private var monitor: Any?

    private init() {}

    func begin(kind: SelectionKind, language: AppLanguage, completion: @escaping (SelectionResult?) -> Void) {
        guard session == nil else { return }
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            completion(nil)
            return
        }

        let session = SelectionSession(kind: kind, language: language)
        self.session = session
        self.completion = completion

        for screen in screens {
            let window = OverlayWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.ignoresMouseEvents = false
            window.acceptsMouseMovedEvents = true
            window.isReleasedWhenClosed = false
            window.setFrame(screen.frame, display: false)

            let view = SelectionView(
                frame: NSRect(origin: .zero, size: screen.frame.size),
                screenFrame: screen.frame,
                session: session
            )
            window.contentView = view
            window.initialFirstResponder = view
            windows.append(window)
            views.append(view)
        }

        NSApp.activate(ignoringOtherApps: true)
        for (index, window) in windows.enumerated() {
            if index == 0 {
                window.makeKeyAndOrderFront(nil)
            } else {
                window.orderFront(nil)
            }
        }

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .keyDown]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
    }

    private func globalPoint(for event: NSEvent) -> CGPoint {
        if let window = event.window {
            let point = window.convertToScreen(NSRect(origin: event.locationInWindow, size: .zero)).origin
            return ScreenGeometry.cgPoint(fromAppKit: point)
        }
        return ScreenGeometry.cgPoint(fromAppKit: NSEvent.mouseLocation)
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard let session else { return event }

        switch event.type {
        case .keyDown:
            if event.keyCode == 53 {
                finish(nil)
            }
            return nil

        case .leftMouseDown:
            let point = globalPoint(for: event)
            if session.kind == .point {
                finish(.point(point))
                return nil
            }
            session.dragStart = point
            session.dragCurrent = point
            refresh()

        case .leftMouseDragged:
            guard session.dragStart != nil else { return nil }
            session.dragCurrent = globalPoint(for: event)
            refresh()

        case .leftMouseUp:
            guard let start = session.dragStart else { return nil }
            let end = globalPoint(for: event)
            session.dragStart = nil
            session.dragCurrent = nil
            let rect = CGRect(
                x: min(start.x, end.x),
                y: min(start.y, end.y),
                width: abs(end.x - start.x),
                height: abs(end.y - start.y)
            )
            if rect.width < 8 || rect.height < 8 {
                NSSound.beep()
                refresh()
                return nil
            }
            finish(.area(rect))

        default:
            return event
        }
        return nil
    }

    private func refresh() {
        for view in views {
            view.needsDisplay = true
        }
    }

    private func finish(_ result: SelectionResult?) {
        guard let completion else { return }
        self.completion = nil
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        for window in windows {
            window.orderOut(nil)
            window.close()
        }
        windows.removeAll()
        views.removeAll()
        session = nil
        completion(result)
    }
}
