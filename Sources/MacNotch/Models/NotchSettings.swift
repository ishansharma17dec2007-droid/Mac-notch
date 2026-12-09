import Foundation
import AppKit
import Observation
import ServiceManagement

enum NotchMode: String, CaseIterable, Identifiable {
    case interactive = "interactive"
    case pure = "pure"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .interactive: return "Interactive Notch"
        case .pure: return "Classic Pure Notch"
        }
    }

    var subtitle: String {
        switch self {
        case .interactive: return "Expands on hover or drop with Now Playing & document shelf"
        case .pure: return "Authentic black MacBook notch overlay, click-through"
        }
    }
}

enum NotchPreset: String, CaseIterable, Identifiable {
    case menuBarFit = "menuBarFit"
    case macbookAir = "macbookAir"
    case macbookPro = "macbookPro"
    case custom = "custom"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .menuBarFit: return "Menu Bar Fit (Neo)"
        case .macbookAir: return "MacBook Air"
        case .macbookPro: return "MacBook Pro"
        case .custom: return "Custom"
        }
    }
}

@Observable
final class NotchSettings {
    static let shared = NotchSettings()

    private let defaults = UserDefaults.standard

    var isVisible: Bool {
        didSet { defaults.set(isVisible, forKey: "isVisible") }
    }

    var mode: NotchMode {
        didSet { defaults.set(mode.rawValue, forKey: "mode") }
    }

    var preset: NotchPreset {
        didSet { defaults.set(preset.rawValue, forKey: "preset") }
    }

    /// Inner body width of the collapsed notch (excluding outward top ears).
    var notchWidth: Double {
        didSet { defaults.set(notchWidth, forKey: "notchWidth") }
    }

    /// Height of the collapsed notch.
    var notchHeight: Double {
        didSet { defaults.set(notchHeight, forKey: "notchHeight") }
    }

    var bottomCornerRadius: Double {
        didSet { defaults.set(bottomCornerRadius, forKey: "bottomCornerRadius") }
    }

    var topEarRadius: Double {
        didSet { defaults.set(topEarRadius, forKey: "topEarRadius") }
    }

    var matchMenuBarHeight: Bool {
        didSet { defaults.set(matchMenuBarHeight, forKey: "matchMenuBarHeight") }
    }

    var showSubtleBorder: Bool {
        didSet { defaults.set(showSubtleBorder, forKey: "showSubtleBorder") }
    }

    var hideInFullscreen: Bool {
        didSet { defaults.set(hideInFullscreen, forKey: "hideInFullscreen") }
    }

    var openOnHover: Bool {
        didSet { defaults.set(openOnHover, forKey: "openOnHover") }
    }

    var showMiniBadgesWhenCollapsed: Bool {
        didSet { defaults.set(showMiniBadgesWhenCollapsed, forKey: "showMiniBadgesWhenCollapsed") }
    }

    var launchAtLogin: Bool {
        get {
            if #available(macOS 13.0, *) {
                return SMAppService.mainApp.status == .enabled
            }
            return false
        }
        set {
            if #available(macOS 13.0, *) {
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    // Best-effort when running unsigned or outside /Applications
                }
            }
        }
    }

    private init() {
        let initialMenuHeight = Self.detectMenuBarHeight()

        if defaults.object(forKey: "isVisible") == nil {
            self.isVisible = true
        } else {
            self.isVisible = defaults.bool(forKey: "isVisible")
        }

        if let modeRaw = defaults.string(forKey: "mode"), let parsed = NotchMode(rawValue: modeRaw) {
            self.mode = parsed
        } else {
            self.mode = .interactive
        }

        if let presetRaw = defaults.string(forKey: "preset"), let parsed = NotchPreset(rawValue: presetRaw) {
            self.preset = parsed
        } else {
            self.preset = .menuBarFit
        }

        self.notchWidth = defaults.object(forKey: "notchWidth") as? Double ?? 172
        self.notchHeight = defaults.object(forKey: "notchHeight") as? Double ?? max(25, initialMenuHeight)
        self.bottomCornerRadius = defaults.object(forKey: "bottomCornerRadius") as? Double ?? 11
        self.topEarRadius = defaults.object(forKey: "topEarRadius") as? Double ?? 8

        if defaults.object(forKey: "matchMenuBarHeight") == nil {
            self.matchMenuBarHeight = true
        } else {
            self.matchMenuBarHeight = defaults.bool(forKey: "matchMenuBarHeight")
        }

        if defaults.object(forKey: "showSubtleBorder") == nil {
            self.showSubtleBorder = true
        } else {
            self.showSubtleBorder = defaults.bool(forKey: "showSubtleBorder")
        }

        if defaults.object(forKey: "hideInFullscreen") == nil {
            self.hideInFullscreen = true
        } else {
            self.hideInFullscreen = defaults.bool(forKey: "hideInFullscreen")
        }

        if defaults.object(forKey: "openOnHover") == nil {
            self.openOnHover = true
        } else {
            self.openOnHover = defaults.bool(forKey: "openOnHover")
        }

        if defaults.object(forKey: "showMiniBadgesWhenCollapsed") == nil {
            self.showMiniBadgesWhenCollapsed = true
        } else {
            self.showMiniBadgesWhenCollapsed = defaults.bool(forKey: "showMiniBadgesWhenCollapsed")
        }
    }

    static func detectMenuBarHeight(for screen: NSScreen? = NSScreen.main) -> Double {
        let statusBarThickness = Double(NSStatusBar.system.thickness)
        if let screen = screen {
            let visibleDelta = Double(screen.frame.maxY - screen.visibleFrame.maxY)
            if visibleDelta >= 20 && visibleDelta <= 48 {
                return visibleDelta
            }
        }
        return max(24, statusBarThickness)
    }

    func effectiveCollapsedHeight(for screen: NSScreen?) -> Double {
        if matchMenuBarHeight {
            return Self.detectMenuBarHeight(for: screen)
        }
        return notchHeight
    }

    func applyPreset(_ preset: NotchPreset, screen: NSScreen? = NSScreen.main) {
        self.preset = preset
        switch preset {
        case .menuBarFit:
            matchMenuBarHeight = true
            notchWidth = 172
            notchHeight = Self.detectMenuBarHeight(for: screen)
            bottomCornerRadius = 11
            topEarRadius = 8
        case .macbookAir:
            matchMenuBarHeight = false
            notchWidth = 188
            notchHeight = 32
            bottomCornerRadius = 12
            topEarRadius = 9
        case .macbookPro:
            matchMenuBarHeight = false
            notchWidth = 204
            notchHeight = 36
            bottomCornerRadius = 13
            topEarRadius = 10
        case .custom:
            matchMenuBarHeight = false
        }
    }
}
