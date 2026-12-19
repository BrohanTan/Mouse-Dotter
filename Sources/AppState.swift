import AppKit
import ApplicationServices
import Combine
import CoreGraphics
import Foundation

private let mouseDotterSyntheticUserData: Int64 = 0x4D44_5454

private func mouseDotterEventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let state = Unmanaged<AppState>.fromOpaque(userInfo).takeUnretainedValue()

    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        MainActor.assumeIsolated { state.reenableEventTap() }
        return Unmanaged.passUnretained(event)
    }
    let userData = event.getIntegerValueField(.eventSourceUserData)
    guard userData != mouseDotterSyntheticUserData else {
        return Unmanaged.passUnretained(event)
    }

    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
    let flags = event.flags
    MainActor.assumeIsolated {
        state.handleExternalEvent(type: type, keyCode: keyCode, flags: flags)
    }
    return Unmanaged.passUnretained(event)
}

@MainActor
final class AppState: ObservableObject {
    enum Phase: Equatable {
        case idle
        case running
        case pausedByUser
        case pausedByActivity

        var isActive: Bool { self != .idle }
        var isPaused: Bool { self == .pausedByUser || self == .pausedByActivity }
    }

    @Published var settings: AppSettings {
        didSet {
            settings.save()
            if oldValue.language != settings.language { notice = nil }
        }
    }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var totalActions = 0
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var pauseRemaining: TimeInterval = 0
    @Published private(set) var accessibilityTrusted = false
    @Published var notice: String?
    @Published private(set) var isSelecting = false

    private var nextTimer: Timer?
    private var tickTimer: Timer?
    private var motionTimer: Timer?
    private var resumeTimer: Timer?
    private var eventTap: CFMachPort?
    private var eventTapSource: CFRunLoopSource?

    private var sessionStart: Date?
    private var pauseStarted: Date?
    private var accumulatedPause: TimeInterval = 0
    private var resumeAt: Date?
    private var anchorPoint: CGPoint?
    private var suppressActivityUntil: Date = .distantPast

    private var motionToken = 0
    private var motionStep = 0
    private var motionSteps = 0
    private var motionFrom: CGPoint = .zero
    private var motionTo: CGPoint = .zero
    private var motionBend: CGFloat = 0

    var actionNoun: String { settings.text(settings.mode == .click ? "click" : "wiggle") }
    var actionNounPlural: String { settings.text(settings.mode == .click ? "clicks" : "wiggles") }
    var isPaused: Bool { phase.isPaused }

    init(settings: AppSettings = AppSettings.load()) {
        self.settings = settings
        self.accessibilityTrusted = AXIsProcessTrusted()
    }

    func text(_ key: String) -> String {
        settings.text(key)
    }

    // MARK: - Permission

    func refreshAccessibility() {
        let trusted = AXIsProcessTrusted()
        if trusted != accessibilityTrusted {
            accessibilityTrusted = trusted
        }
    }

    func requestAccessibility() {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        notice = text("Turn on Mouse Dotter in System Settings → Privacy & Security → Accessibility, then come back.")
        refreshAccessibility()
    }

    // MARK: - Selection

    func pickPoint() {
        beginSelection(.point)
    }

    func drawArea() {
        beginSelection(.area)
    }

    func clearTarget() {
        guard phase == .idle, !isSelecting else { return }
        settings.point = nil
        settings.area = nil
        notice = text("Target cleared.")
    }

    private func beginSelection(_ kind: SelectionKind) {
        guard phase == .idle, !isSelecting else {
            notice = text("Stop the running session before choosing a new target.")
            return
        }
        isSelecting = true
        notice = nil
        NotificationCenter.default.post(name: .hideMouseDotterWindow, object: nil)

        SelectionOverlayController.shared.begin(kind: kind, language: settings.language) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                self.isSelecting = false
                if let result {
                    switch result {
                    case .point(let p):
                        self.settings.area = nil
                        self.settings.point = ScreenPoint(x: Double(p.x), y: Double(p.y))
                        self.notice = String(format: self.text("Click point set at %.0f, %.0f."), p.x, p.y)
                    case .area(let r):
                        self.settings.point = nil
                        self.settings.area = ScreenArea(
                            x: Double(r.minX),
                            y: Double(r.minY),
                            width: Double(r.width),
                            height: Double(r.height)
                        )
                        self.notice = String(format: self.text("Area set: %.0f × %.0f."), r.width, r.height)
                    }
                } else {
                    self.notice = self.text("Selection cancelled.")
                }
                NotificationCenter.default.post(name: .showMouseDotterWindow, object: nil)
            }
        }
    }

    // MARK: - Session lifecycle

    func start() {
        guard phase == .idle, !isSelecting else { return }
        refreshAccessibility()
        guard accessibilityTrusted else {
            notice = text("Accessibility access is required before Mouse Dotter can click or move the pointer.")
            requestAccessibility()
            postShowWindow()
            return
        }
        guard settings.mode != .click || settings.point != nil || settings.area != nil else {
            notice = text("Choose a click point or draw a click area first.")
            postShowWindow()
            return
        }

        var next = settings
        next.minInterval = min(max(next.minInterval, 0.05), 3600)
        next.maxInterval = min(max(next.maxInterval, next.minInterval), 3600)
        next.resumeDelay = min(max(next.resumeDelay, 0.2), 60)
        next.wiggleRadius = min(max(next.wiggleRadius, 10), 1000)
        if next.endCondition == .duration {
            next.endAfterMinutes = min(max(next.endAfterMinutes, 0.05), 1440)
        }
        if next.endCondition == .count {
            next.endAfterCount = min(max(next.endAfterCount, 1), 1_000_000)
        }
        if next != settings { settings = next }

        totalActions = 0
        elapsed = 0
        pauseRemaining = 0
        accumulatedPause = 0
        pauseStarted = nil
        resumeAt = nil
        sessionStart = Date()
        anchorPoint = settings.mode == .wiggle ? (CGEvent(source: nil)?.location ?? .zero) : nil
        notice = nil
        phase = .running

        installMonitor()
        startTicking()
        scheduleNext()
        fputs("MouseDotter run started mode=\(settings.mode.rawValue) accessibilityTrusted=\(accessibilityTrusted)\n", stderr)
        NSApp.hide(nil)
    }

    func pause() {
        guard phase == .running else { return }
        phase = .pausedByUser
        pauseStarted = Date()
        cancelPendingTimers()
        pauseRemaining = 0
    }

    func resume() {
        guard phase.isPaused else { return }
        finishPauseAndContinue()
    }

    func togglePause() {
        if phase == .running {
            pause()
        } else if phase.isPaused {
            resume()
        }
    }

    func stop(message: String? = nil) {
        guard phase.isActive else {
            if let message { notice = message }
            return
        }
        phase = .idle
        cancelPendingTimers()
        tickTimer?.invalidate()
        tickTimer = nil
        removeMonitor()
        sessionStart = nil
        pauseStarted = nil
        accumulatedPause = 0
        resumeAt = nil
        pauseRemaining = 0
        anchorPoint = nil
        notice = message
        fputs("MouseDotter run stopped actions=\(totalActions) elapsed=\(String(format: "%.2f", elapsed))\n", stderr)
        postShowWindow()
    }

    private func finishPauseAndContinue() {
        if let started = pauseStarted {
            accumulatedPause += Date().timeIntervalSince(started)
            pauseStarted = nil
        }
        pauseRemaining = 0
        resumeAt = nil
        resumeTimer?.invalidate()
        resumeTimer = nil
        phase = .running
        scheduleNext()
    }

    // MARK: - Timing

    private func scheduleNext() {
        nextTimer?.invalidate()
        nextTimer = nil
        guard phase == .running else { return }
        let lower = max(0.05, settings.minInterval)
        let upper = max(lower, settings.maxInterval)
        let delay = Double.random(in: lower...upper)
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in self?.actionFired() }
        }
        nextTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func startTicking() {
        tickTimer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        tickTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func tick() {
        guard phase != .idle, let sessionStart else { return }
        let now = Date()
        var current = now.timeIntervalSince(sessionStart) - accumulatedPause
        if let pauseStarted { current -= now.timeIntervalSince(pauseStarted) }
        elapsed = max(0, current)

        if phase == .pausedByActivity, let resumeAt {
            pauseRemaining = max(0, resumeAt.timeIntervalSince(now))
        }
        if phase == .running, settings.endCondition == .duration {
            let limit = settings.endAfterMinutes * 60
            if current >= limit {
                stop(message: text("Time limit reached — stopped."))
            }
        }
    }

    private func actionFired() {
        guard phase == .running else { return }
        if settings.endCondition == .duration, elapsed >= settings.endAfterMinutes * 60 {
            stop(message: text("Time limit reached — stopped."))
            return
        }
        switch settings.mode {
        case .click:
            performClick()
            totalActions += 1
            if settings.endCondition == .count, totalActions >= settings.endAfterCount {
                stop(message: String(format: text("Stopped after %d %@."), totalActions, actionNounPlural))
            } else {
                scheduleNext()
            }
        case .wiggle:
            beginWiggleMotion()
        }
    }

    // MARK: - Clicking

    private func performClick() {
        let target: CGPoint
        if let area = settings.area, area.width > 0, area.height > 0 {
            target = randomPoint(in: area.cgRect)
        } else if let point = settings.point {
            target = point.cgPoint
        } else {
            stop(message: text("No click target is available."))
            return
        }

        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        suppressActivityUntil = Date().addingTimeInterval(0.25)

        let move = CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: target, mouseButton: .left)
        move?.setIntegerValueField(.eventSourceUserData, value: mouseDotterSyntheticUserData)
        move?.post(tap: .cghidEventTap)

        let button = settings.button
        let downType: CGEventType = button == .left ? .leftMouseDown : .rightMouseDown
        let upType: CGEventType = button == .left ? .leftMouseUp : .rightMouseUp

        let down = CGEvent(mouseEventSource: source, mouseType: downType, mouseCursorPosition: target, mouseButton: button.cgButton)
        down?.setIntegerValueField(.mouseEventClickState, value: 1)
        down?.setIntegerValueField(.eventSourceUserData, value: mouseDotterSyntheticUserData)
        down?.post(tap: .cghidEventTap)

        usleep(25_000)

        let up = CGEvent(mouseEventSource: source, mouseType: upType, mouseCursorPosition: target, mouseButton: button.cgButton)
        up?.setIntegerValueField(.mouseEventClickState, value: 1)
        up?.setIntegerValueField(.eventSourceUserData, value: mouseDotterSyntheticUserData)
        up?.post(tap: .cghidEventTap)

        suppressActivityUntil = Date().addingTimeInterval(0.25)
    }

    private func randomPoint(in rect: CGRect) -> CGPoint {
        let inset = rect.insetBy(dx: min(2, rect.width / 4), dy: min(2, rect.height / 4))
        return CGPoint(
            x: CGFloat.random(in: inset.minX...inset.maxX),
            y: CGFloat.random(in: inset.minY...inset.maxY)
        )
    }

    // MARK: - Wiggle

    private func beginWiggleMotion() {
        guard phase == .running else { return }
        let from = CGEvent(source: nil)?.location ?? .zero
        let to = nextWiggleTarget(from: from)
        let dx = to.x - from.x
        let dy = to.y - from.y
        let length = max(1, hypot(dx, dy))

        motionFrom = from
        motionTo = to
        motionBend = CGFloat.random(in: 0.08...0.18) * length * (Bool.random() ? 1 : -1)
        motionStep = 0
        motionSteps = 20
        motionToken += 1
        let token = motionToken
        let duration = 0.30 + Double.random(in: 0...0.12)

        motionTimer?.invalidate()
        let timer = Timer(timeInterval: duration / Double(motionSteps), repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                self?.advanceWiggle(timer, token: token)
            }
        }
        motionTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func advanceWiggle(_ timer: Timer, token: Int) {
        guard phase == .running, token == motionToken else {
            timer.invalidate()
            return
        }
        motionStep += 1
        let progress = min(1.0, Double(motionStep) / Double(max(1, motionSteps)))
        let eased = progress * progress * (3 - 2 * progress)

        let dx = motionTo.x - motionFrom.x
        let dy = motionTo.y - motionFrom.y
        let length = max(1, hypot(dx, dy))
        let nx = -dy / length
        let ny = dx / length
        let offset = sin(CGFloat.pi * CGFloat(progress)) * motionBend
        let point = CGPoint(
            x: motionFrom.x + dx * CGFloat(eased) + nx * offset,
            y: motionFrom.y + dy * CGFloat(eased) + ny * offset
        )
        postMouseMove(to: point)

        if motionStep >= motionSteps {
            timer.invalidate()
            motionTimer = nil
            totalActions += 1
            if settings.endCondition == .count, totalActions >= settings.endAfterCount {
                stop(message: String(format: text("Stopped after %d %@."), totalActions, actionNounPlural))
            } else {
                scheduleNext()
            }
        }
    }

    private func nextWiggleTarget(from: CGPoint) -> CGPoint {
        if let area = settings.area, area.width > 8, area.height > 8 {
            return randomPoint(in: area.cgRect)
        }
        let base = anchorPoint ?? from
        let r = CGFloat(settings.wiggleRadius)
        let raw = CGPoint(
            x: base.x + CGFloat.random(in: -r...r),
            y: base.y + CGFloat.random(in: -r...r)
        )
        if let bounds = ScreenGeometry.displayBounds(containing: base) {
            let safe = bounds.insetBy(dx: 2, dy: 2)
            return CGPoint(
                x: min(max(raw.x, safe.minX), safe.maxX),
                y: min(max(raw.y, safe.minY), safe.maxY)
            )
        }
        return raw
    }

    private func postMouseMove(to point: CGPoint) {
        suppressActivityUntil = Date().addingTimeInterval(0.25)
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let move = CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)
        move?.setIntegerValueField(.eventSourceUserData, value: mouseDotterSyntheticUserData)
        move?.post(tap: .cghidEventTap)
    }

    // MARK: - Activity monitoring and stop key

    private func installMonitor() {
        removeMonitor()
        let types: [CGEventType] = [
            .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown,
            .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
            .scrollWheel, .keyDown
        ]
        var mask: CGEventMask = 0
        for type in types {
            mask |= CGEventMask(1) << CGEventMask(type.rawValue)
        }
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: mouseDotterEventTapCallback,
            userInfo: refcon
        ), let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            fputs("MouseDotter: could not create activity event tap\n", stderr)
            return
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
        eventTapSource = source
    }

    private func removeMonitor() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }
        if let eventTapSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), eventTapSource, .commonModes)
        }
        eventTap = nil
        eventTapSource = nil
    }

    fileprivate func reenableEventTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }

    func handleExternalEvent(type: CGEventType, keyCode: Int64, flags: CGEventFlags) {
        guard phase.isActive else { return }
        if type == .keyDown, isStopKey(keyCode: keyCode, flags: flags) {
            stop(message: text("Stopped by keyboard."))
            return
        }
        // CGEvent.post creates system-level events with the same fields as
        // hardware events on current macOS. Ignore our own burst of synthetic
        // moves/clicks by time rather than trusting eventSourceUserData.
        guard Date() >= suppressActivityUntil else { return }
        guard settings.pauseOnActivity else { return }

        if phase == .running {
            phase = .pausedByActivity
            pauseStarted = Date()
            cancelPendingTimers()
            scheduleActivityResume()
        } else if phase == .pausedByActivity {
            scheduleActivityResume()
        }
    }

    private func isStopKey(keyCode: Int64, flags: CGEventFlags) -> Bool {
        if keyCode == 53 { return true }
        let wanted: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl]
        return keyCode == 1 && flags.isSuperset(of: wanted)
    }

    private func scheduleActivityResume() {
        resumeTimer?.invalidate()
        let delay = max(0.2, settings.resumeDelay)
        resumeAt = Date().addingTimeInterval(delay)
        pauseRemaining = delay
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in self?.resumeAfterActivity() }
        }
        resumeTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func resumeAfterActivity() {
        guard phase == .pausedByActivity else { return }
        finishPauseAndContinue()
    }

    private func cancelPendingTimers() {
        nextTimer?.invalidate()
        nextTimer = nil
        motionTimer?.invalidate()
        motionTimer = nil
        motionToken += 1
        resumeTimer?.invalidate()
        resumeTimer = nil
        resumeAt = nil
    }

    private func postShowWindow() {
        NotificationCenter.default.post(name: .showMouseDotterWindow, object: nil)
    }
}
