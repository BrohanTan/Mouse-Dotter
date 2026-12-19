import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState

    private func t(_ key: String) -> String {
        state.text(key)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    permissionBanner
                    noticeBanner
                    modeCard
                    targetCard
                    timingCard
                    stoppingCard
                    pauseCard
                    footerHint
                }
                .padding(22)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            bottomBar
        }
        .frame(width: 560, height: 740)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [Color.green, Color(red: 0.05, green: 0.45, blue: 0.25)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                Image(systemName: "cursorarrow")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text("Mouse Dotter")
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                Text(t("Local auto-clicker & mouse jiggler"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Text(statusBadgeText)
                    .font(.system(size: 11, weight: .bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .foregroundStyle(statusColor)
                    .background(Capsule().fill(statusColor.opacity(0.14)))

                Picker(t("Language"), selection: $state.settings.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.shortName).tag(language)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 108)
                .accessibilityLabel(Text(t("Language")))
            }
        }
    }

    private var statusBadgeText: String {
        switch state.phase {
        case .idle: return t("READY")
        case .running: return t("RUNNING")
        case .pausedByUser, .pausedByActivity: return t("PAUSED")
        }
    }

    // MARK: - Permission and notices

    @ViewBuilder
    private var permissionBanner: some View {
        if state.accessibilityTrusted {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                Text(t("Accessibility permission granted"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.green.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        } else {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(t("Accessibility permission is required"))
                        .font(.headline)
                    Text(t("Mouse Dotter needs it to send clicks, move the pointer, and pause when you take over."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Button(t("Open System Settings")) { state.requestAccessibility() }
                        Button(t("Re-check")) { state.refreshAccessibility() }
                    }
                    .controlSize(.small)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color.orange.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.35), lineWidth: 1))
        }
    }

    @ViewBuilder
    private var noticeBanner: some View {
        if let notice = state.notice, !notice.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(.secondary)
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(Color.primary.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - Mode

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("Mode")).font(.headline)
            Picker("Mode", selection: $state.settings.mode) {
                ForEach(RunMode.allCases) { mode in
                    Text(t(mode.title)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Text(modeExplanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var modeExplanation: String {
        switch state.settings.mode {
        case .click:
            return t("Click repeatedly at a chosen point, or at random points inside an area you draw. A random pause separates every click.")
        case .wiggle:
            return t("Move the pointer along a short, smooth, random path without clicking. It can stay near the pointer's start position, or move inside a chosen area.")
        }
    }

    // MARK: - Target

    private var targetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("Target")).font(.headline)

            HStack(spacing: 8) {
                if state.settings.mode == .click {
                    Button(t("Pick Point")) { state.pickPoint() }
                        .disabled(controlsLocked)
                }
                Button(t(state.settings.mode == .click ? "Draw Click Area" : "Draw Wiggle Area")) { state.drawArea() }
                    .disabled(controlsLocked)
                Spacer()
                Button(t("Clear")) { state.clearTarget() }
                    .disabled(controlsLocked || (state.settings.point == nil && state.settings.area == nil))
            }
            .controlSize(.small)

            targetSummary

            if state.settings.mode == .click {
                HStack(spacing: 8) {
                    Text(t("Mouse button"))
                        .foregroundStyle(.secondary)
                    Picker("Mouse button", selection: $state.settings.button) {
                        ForEach(MouseButtonKind.allCases) { button in
                            Text(t(button.title)).tag(button)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .disabled(controlsLocked)
                }
                .font(.caption)
            } else {
                HStack(spacing: 8) {
                    Text(t("Random walk radius"))
                        .foregroundStyle(.secondary)
                    Spacer()
                    NumberField(value: $state.settings.wiggleRadius, suffix: t("px"))
                        .disabled(controlsLocked)
                }
                .font(.caption)
            }

            Text(targetExplanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    @ViewBuilder
    private var targetSummary: some View {
        if let area = state.settings.area {
            HStack(spacing: 6) {
                Image(systemName: "rectangle.dashed")
                    .foregroundStyle(.green)
                Text(t(state.settings.mode == .click ? "Click area" : "Wiggle area"))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(area.label)
                    .font(.system(.caption, design: .monospaced))
            }
            .font(.caption)
        } else if let point = state.settings.point {
            HStack(spacing: 6) {
                Image(systemName: "scope")
                    .foregroundStyle(.green)
                Text(t("Click point"))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(point.label)
                    .font(.system(.caption, design: .monospaced))
            }
            .font(.caption)
        } else {
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle")
                    .foregroundStyle(.secondary)
                Text(t(state.settings.mode == .click ? "No click point or area selected yet" : "No area selected"))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .font(.caption)
        }
    }

    private var targetExplanation: String {
        switch state.settings.mode {
        case .click:
            return t("Pick a single screen point, or draw a safe rectangle. With an area selected, each click lands at a random point inside it.")
        case .wiggle:
            return t("The selected area becomes the movement bounds. With no area, the pointer moves around its start position using the radius above.")
        }
    }

    // MARK: - Timing

    private var timingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t(state.settings.mode == .click ? "Click timing" : "Wiggle timing"))
                .font(.headline)
            HStack(spacing: 16) {
                NumberField(label: t("Min"), value: $state.settings.minInterval, suffix: t("s"))
                NumberField(label: t("Max"), value: $state.settings.maxInterval, suffix: t("s"))
                Spacer()
            }
            Text(t("Each action waits a random time between Min and Max."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - Stopping

    private var stoppingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("Stopping")).font(.headline)
            Picker("Stopping", selection: $state.settings.endCondition) {
                ForEach(EndCondition.allCases) { condition in
                    Text(t(condition.title)).tag(condition)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch state.settings.endCondition {
            case .never:
                Text(t("Runs until you pause or stop it."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .duration:
                HStack {
                    Text(t("Stop after"))
                        .foregroundStyle(.secondary)
                    NumberField(value: $state.settings.endAfterMinutes, suffix: t("minutes"))
                    Spacer()
                }
                .font(.caption)
            case .count:
                Stepper(value: $state.settings.endAfterCount, in: 1...1_000_000) {
                    Text(String(format: t("Stop after %d %@"), state.settings.endAfterCount, state.actionNounPlural))
                        .font(.caption)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - Activity pause

    private var pauseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(t("Pause when I use the mouse or keyboard"), isOn: $state.settings.pauseOnActivity)
                .toggleStyle(.switch)
            if state.settings.pauseOnActivity {
                Stepper(value: $state.settings.resumeDelay, in: 0.5...60, step: 0.5) {
                    Text(String(format: t("Resume %.1f s after activity stops"), state.settings.resumeDelay))
                        .font(.caption)
                }
            }
            Text(t("Mouse Dotter's own click and pointer moves are ignored. Any real input pauses the run."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var footerHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "keyboard")
            Text(t("While running, press Esc or ⌃⌥⌘S to stop. The main window hides when a run starts."))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // MARK: - Bottom status and controls

    private var bottomBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 3) {
                    Text(statusHeadline).font(.headline)
                    Text(statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if state.phase.isActive {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(state.totalActions)")
                            .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                        Text(state.actionNounPlural)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 10) {
                if state.phase.isActive {
                    Button(t(state.phase == .running ? "Pause" : "Resume")) {
                        state.togglePause()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .frame(minWidth: 86)
                }

                Button(t(state.phase == .idle ? "Start" : "Stop")) {
                    if state.phase == .idle {
                        state.start()
                    } else {
                        state.stop()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(state.phase == .idle ? Color.green : Color.red)
                .controlSize(.large)
                .frame(minWidth: 122)
                .disabled(state.isSelecting)

                Spacer()
                Text(t(state.phase == .idle ? "Esc stops a run" : "Esc / ⌃⌥⌘S stops"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(.regularMaterial)
    }

    private var controlsLocked: Bool {
        state.phase != .idle || state.isSelecting
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(Color.primary.opacity(0.045))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
    }

    private var statusColor: Color {
        switch state.phase {
        case .idle: return .gray
        case .running: return .green
        case .pausedByUser, .pausedByActivity: return .orange
        }
    }

    private var statusHeadline: String {
        switch state.phase {
        case .idle: return t("Ready")
        case .running:
            return t(state.settings.mode == .click ? "Running — clicking" : "Running — wiggling")
        case .pausedByUser: return t("Paused")
        case .pausedByActivity: return t("Paused by your activity")
        }
    }

    private var statusDetail: String {
        switch state.phase {
        case .idle:
            if state.totalActions > 0 {
                return String(
                    format: t("Last session: %d %@ in %@."),
                    state.totalActions,
                    state.actionNounPlural,
                    formatTime(state.elapsed)
                )
            }
            return t("Configure a target and press Start.")
        case .running:
            return String(format: t("Elapsed %@."), formatTime(state.elapsed))
        case .pausedByUser:
            return String(
                format: t("%d %@ so far · elapsed %@."),
                state.totalActions,
                state.actionNounPlural,
                formatTime(state.elapsed)
            )
        case .pausedByActivity:
            return String(format: t("Resuming in %.1f s — more input resets the wait."), state.pauseRemaining)
        }
    }

    private func formatTime(_ value: TimeInterval) -> String {
        let total = max(0, Int(value))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

private struct NumberField: View {
    var label: String = ""
    @Binding var value: Double
    var suffix: String = ""

    var body: some View {
        HStack(spacing: 6) {
            if !label.isEmpty {
                Text(label).foregroundStyle(.secondary)
            }
            TextField("", value: $value, format: .number.precision(.fractionLength(0...2)))
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit())
                .frame(width: 62)
            if !suffix.isEmpty {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
    }
}
