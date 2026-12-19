import AppKit
import CoreGraphics
import Foundation

enum RunMode: String, Codable, CaseIterable, Identifiable {
    case click
    case wiggle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .click: return "Click"
        case .wiggle: return "Wiggle"
        }
    }
}

enum MouseButtonKind: String, Codable, CaseIterable, Identifiable {
    case left
    case right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .left: return "Left click"
        case .right: return "Right click"
        }
    }

    var cgButton: CGMouseButton {
        switch self {
        case .left: return .left
        case .right: return .right
        }
    }
}

enum EndCondition: String, Codable, CaseIterable, Identifiable {
    case never
    case duration
    case count

    var id: String { rawValue }

    var title: String {
        switch self {
        case .never: return "Off"
        case .duration: return "After time"
        case .count: return "After count"
        }
    }
}

struct ScreenPoint: Codable, Equatable {
    var x: Double
    var y: Double

    var cgPoint: CGPoint { CGPoint(x: x, y: y) }
    var label: String { String(format: "x %.0f, y %.0f", x, y) }
}

struct ScreenArea: Codable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var cgRect: CGRect { CGRect(x: x, y: y, width: width, height: height) }
    var label: String { String(format: "%.0f × %.0f @ %.0f, %.0f", width, height, x, y) }
}

struct AppSettings: Codable, Equatable {
    var mode: RunMode = .click
    var button: MouseButtonKind = .left
    var minInterval: Double = 1.0
    var maxInterval: Double = 2.0
    var endCondition: EndCondition = .never
    var endAfterMinutes: Double = 5.0
    var endAfterCount: Int = 100
    var pauseOnActivity: Bool = true
    var resumeDelay: Double = 2.0
    var wiggleRadius: Double = 80.0
    var point: ScreenPoint? = nil
    var area: ScreenArea? = nil
    var language: AppLanguage = AppLanguage.systemDefault

    enum CodingKeys: String, CodingKey {
        case mode, button, minInterval, maxInterval, endCondition
        case endAfterMinutes, endAfterCount, pauseOnActivity, resumeDelay
        case wiggleRadius, point, area, language
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mode = try container.decodeIfPresent(RunMode.self, forKey: .mode) ?? .click
        button = try container.decodeIfPresent(MouseButtonKind.self, forKey: .button) ?? .left
        minInterval = try container.decodeIfPresent(Double.self, forKey: .minInterval) ?? 1.0
        maxInterval = try container.decodeIfPresent(Double.self, forKey: .maxInterval) ?? 2.0
        endCondition = try container.decodeIfPresent(EndCondition.self, forKey: .endCondition) ?? .never
        endAfterMinutes = try container.decodeIfPresent(Double.self, forKey: .endAfterMinutes) ?? 5.0
        endAfterCount = try container.decodeIfPresent(Int.self, forKey: .endAfterCount) ?? 100
        pauseOnActivity = try container.decodeIfPresent(Bool.self, forKey: .pauseOnActivity) ?? true
        resumeDelay = try container.decodeIfPresent(Double.self, forKey: .resumeDelay) ?? 2.0
        wiggleRadius = try container.decodeIfPresent(Double.self, forKey: .wiggleRadius) ?? 80.0
        point = try container.decodeIfPresent(ScreenPoint.self, forKey: .point)
        area = try container.decodeIfPresent(ScreenArea.self, forKey: .area)
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? AppLanguage.systemDefault
    }

    static let storageKey = "MouseDotter.settings.v1"

    static func load() -> AppSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        else { return AppSettings() }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }
}

/// AppKit screen coordinates have their origin at the lower-left of the main
/// screen. CGEvent uses a top-left origin. This converts between the two for
/// the whole virtual desktop.
enum ScreenGeometry {
    private static var mainTop: CGFloat {
        if let main = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
            return main.frame.maxY
        }
        return NSScreen.main?.frame.maxY ?? 0
    }

    static func cgPoint(fromAppKit point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: mainTop - point.y)
    }

    static func appKitPoint(fromCG point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: mainTop - point.y)
    }

    static func cgRect(fromAppKit rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: mainTop - rect.maxY, width: rect.width, height: rect.height)
    }

    static func appKitRect(fromCG rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: mainTop - rect.maxY, width: rect.width, height: rect.height)
    }

    static func cgBounds(of screen: NSScreen) -> CGRect {
        cgRect(fromAppKit: screen.frame)
    }

    static func displayBounds(containing point: CGPoint) -> CGRect? {
        NSScreen.screens
            .map { cgBounds(of: $0) }
            .first { $0.contains(point) }
    }
}

extension Notification.Name {
    static let showMouseDotterWindow = Notification.Name("MouseDotter.showWindow")
    static let hideMouseDotterWindow = Notification.Name("MouseDotter.hideWindow")
}
