import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static private(set) var shared: AppDelegate?

    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private let settings = NotchSettings.shared

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMenuBarItem()
        NotchWindowController.shared.start()
        SystemMonitor.shared.startMonitoring(fast: false)
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotchWindowController.shared.stop()
        SystemMonitor.shared.stopMonitoring()
    }

    // MARK: - Menu Bar Icon & Menu

    private func setupMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = makeMenuBarNotchIcon()
            button.toolTip = "MacNotch"
        }

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
        rebuildMenu(menu)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu(menu)
    }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggleItem = NSMenuItem(
            title: settings.isVisible ? "Hide Notch" : "Show Notch",
            action: #selector(toggleVisibility),
            keyEquivalent: "n"
        )
        toggleItem.keyEquivalentModifierMask = [.command, .shift]
        toggleItem.target = self
        menu.addItem(toggleItem)

        if settings.mode == .interactive && settings.isVisible {
            let expandItem = NSMenuItem(
                title: NotchCoordinator.shared.isExpanded ? "Collapse Notch" : "Expand Notch",
                action: #selector(toggleExpand),
                keyEquivalent: ""
            )
            expandItem.target = self
            menu.addItem(expandItem)
        }

        menu.addItem(.separator())

        let modeHeader = NSMenuItem(title: "Mode", action: nil, keyEquivalent: "")
        modeHeader.isEnabled = false
        menu.addItem(modeHeader)

        for mode in NotchMode.allCases {
            let item = NSMenuItem(
                title: mode.title,
                action: #selector(selectMode(_:)),
                keyEquivalent: ""
            )
            item.representedObject = mode.rawValue
            item.state = settings.mode == mode ? .on : .off
            item.target = self
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let presetSubmenu = NSMenu()
        for preset in [NotchPreset.menuBarFit, .macbookAir, .macbookPro] {
            let item = NSMenuItem(
                title: preset.title,
                action: #selector(selectPreset(_:)),
                keyEquivalent: ""
            )
            item.representedObject = preset.rawValue
            item.state = settings.preset == preset ? .on : .off
            item.target = self
            presetSubmenu.addItem(item)
        }
        let presetMenuItem = NSMenuItem(title: "Size Preset", action: nil, keyEquivalent: "")
        presetMenuItem.submenu = presetSubmenu
        menu.addItem(presetMenuItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Customize Notch...",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit MacNotch",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func toggleVisibility() {
        settings.isVisible.toggle()
        NotchWindowController.shared.refreshLayout()
    }

    @objc private func toggleExpand() {
        if NotchCoordinator.shared.isExpanded {
            NotchWindowController.shared.collapse()
        } else {
            NotchWindowController.shared.expand()
        }
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = NotchMode(rawValue: raw) else { return }
        settings.mode = mode
        NotchWindowController.shared.refreshLayout()
    }

    @objc private func selectPreset(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let preset = NotchPreset(rawValue: raw) else { return }
        settings.applyPreset(preset)
        NotchWindowController.shared.refreshLayout()
    }

    @objc private func openSettingsAction() {
        openSettingsWindow()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    func openSettingsWindow() {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 560),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "MacNotch Settings"
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView())
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }

    private func makeMenuBarNotchIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            // Outer display frame
            let outerRect = NSRect(x: 1.5, y: 3.0, width: 15.0, height: 12.0)
            let outer = NSBezierPath(roundedRect: outerRect, xRadius: 2.5, yRadius: 2.5)
            outer.lineWidth = 1.4
            outer.stroke()

            // Top notch cutout inside display
            let notchRect = NSRect(x: 6.0, y: 11.4, width: 6.0, height: 3.6)
            let notch = NSBezierPath(roundedRect: notchRect, xRadius: 1.2, yRadius: 1.2)
            notch.fill()

            return true
        }
        image.isTemplate = true
        return image
    }
}
