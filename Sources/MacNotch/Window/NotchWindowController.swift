import AppKit
import SwiftUI
import Observation
import UniformTypeIdentifiers

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@Observable
final class NotchCoordinator {
    static let shared = NotchCoordinator()

    var isExpanded: Bool = false
    var isHoveringNotch: Bool = false
    var isHiddenForFullscreen: Bool = false
    var isDraggingOver: Bool = false
    var showingDocuments: Bool = false

    private init() {}
}

final class NotchWindowController: NSObject {
    static let shared = NotchWindowController()

    private var panel: NotchPanel?
    private let settings = NotchSettings.shared
    private let coordinator = NotchCoordinator.shared
    private let systemMonitor = SystemMonitor.shared

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var hoverTimer: Timer?
    private var collapseTimer: Timer?
    private var stateSyncTimer: Timer?
    private var lastManualExpandAt: Date = .distantPast
    private var lastManualCollapseAt: Date = .distantPast

    /// Generous fixed panel size anchored top-center so SwiftUI spring animations never clip.
    private let canvasWidth: CGFloat = 560
    private let canvasHeight: CGFloat = 290

    private override init() {
        super.init()
    }

    func start() {
        setupPanel()
        positionPanel()
        installMonitors()
        updateVisibilityAndInteraction()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeSpaceOrAppChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeSpaceOrAppChanged),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )

        // Lightweight sync for settings, fullscreen check, drag-over-notch detection, and mouse guard
        stateSyncTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            self?.periodicSync()
        }
    }

    func stop() {
        hoverTimer?.invalidate()
        collapseTimer?.invalidate()
        stateSyncTimer?.invalidate()
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        panel?.close()
        panel = nil
    }

    func refreshLayout() {
        positionPanel()
        updateVisibilityAndInteraction()
    }

    func collapse() {
        hoverTimer?.invalidate()
        collapseTimer?.invalidate()
        lastManualCollapseAt = Date()
        coordinator.isDraggingOver = false
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            coordinator.isExpanded = false
            coordinator.isHoveringNotch = false
        }
        panel?.resignKey()
        systemMonitor.startMonitoring(fast: false)
        updateMousePassthrough()
    }

    func expand(showDocuments: Bool = false) {
        guard settings.mode == .interactive else { return }
        hoverTimer?.invalidate()
        collapseTimer?.invalidate()
        if showDocuments {
            coordinator.showingDocuments = true
        }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
            coordinator.isExpanded = true
        }
        systemMonitor.startMonitoring(fast: true)
        updateMousePassthrough()
    }

    private func expandFromTrigger(withGrace: Bool, showDocuments: Bool = false) {
        if withGrace {
            lastManualExpandAt = Date()
        }
        expand(showDocuments: showDocuments)
    }

    // MARK: - Panel Setup

    private func setupPanel() {
        let contentRect = NSRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight)
        let panel = NotchPanel(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.acceptsMouseMovedEvents = true
        panel.ignoresMouseEvents = true

        let rootView = NotchContentView(
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight,
            onRequestCollapse: { [weak self] in self?.collapse() },
            onRequestExpand: { [weak self] in self?.expand() },
            onOpenSettings: { AppDelegate.shared?.openSettingsWindow() }
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = contentRect
        hostingView.autoresizingMask = NSView.AutoresizingMask([.width, .height])
        panel.contentView = hostingView
        panel.orderFrontRegardless()

        self.panel = panel
    }

    private func targetScreen() -> NSScreen? {
        // Prefer the built-in / primary screen (origin 0,0) or NSScreen.main
        if let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
            return primary
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func positionPanel() {
        guard let panel, let screen = targetScreen() else { return }
        let frame = screen.frame
        let x = round(frame.midX - canvasWidth / 2.0)
        let y = round(frame.maxY - canvasHeight)
        panel.setFrame(NSRect(x: x, y: y, width: canvasWidth, height: canvasHeight), display: true)
    }

    // MARK: - Mouse & Interaction Tracking

    private func installMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp, .scrollWheel, .directTouch]
        ) { [weak self] event in
            DispatchQueue.main.async {
                self?.handleMouseActivity(eventType: event.type, scrollDeltaY: event.type == .scrollWheel ? event.scrollingDeltaY : 0)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp, .scrollWheel, .directTouch, .keyDown]
        ) { [weak self] event in
            if event.type == .keyDown && event.keyCode == 53 { // Escape
                self?.collapse()
                return nil
            }
            let scrollDelta = event.type == .scrollWheel ? event.scrollingDeltaY : 0
            self?.handleMouseActivity(eventType: event.type, scrollDeltaY: scrollDelta)
            return event
        }
    }

    private func handleMouseActivity(eventType: NSEvent.EventType, scrollDeltaY: CGFloat = 0) {
        guard settings.isVisible, !coordinator.isHiddenForFullscreen else {
            panel?.ignoresMouseEvents = true
            return
        }

        if settings.mode == .pure {
            panel?.ignoresMouseEvents = true
            if coordinator.isExpanded {
                collapse()
            }
            return
        }

        let mouse = NSEvent.mouseLocation
        let isMouseDown = (NSEvent.pressedMouseButtons & 1) != 0
        let activeRect = currentHitRect(extraMargin: coordinator.isExpanded ? 14 : (isMouseDown ? 28 : 8))
        let touchingTopEdge = !coordinator.isExpanded && isTouchingTopEdge(mouse)
        let isInside = activeRect.contains(mouse) || touchingTopEdge

        if (eventType == .leftMouseDown || eventType == .directTouch) && !isInside && coordinator.isExpanded {
            collapse()
            return
        }

        if isInside {
            collapseTimer?.invalidate()
            collapseTimer = nil
            panel?.ignoresMouseEvents = false

            if !coordinator.isHoveringNotch {
                withAnimation(.easeOut(duration: 0.16)) {
                    coordinator.isHoveringNotch = true
                }
            }

            if !coordinator.isExpanded {
                if eventType == .leftMouseDragged && isDraggingFile() {
                    expandFromTrigger(withGrace: true, showDocuments: true)
                    return
                }
                // Immediate drop-down when clicking/tapping, touching the top screen edge, or scrolling down
                if eventType == .leftMouseDown || eventType == .directTouch {
                    expandFromTrigger(withGrace: true)
                    return
                }
                guard Date().timeIntervalSince(lastManualCollapseAt) >= 0.6 else { return }
                if touchingTopEdge || (eventType == .scrollWheel && scrollDeltaY < -1.5) {
                    expandFromTrigger(withGrace: false)
                    return
                }
                if settings.openOnHover && hoverTimer == nil {
                    hoverTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: false) { [weak self] _ in
                        guard let self else { return }
                        self.hoverTimer = nil
                        let currentMouse = NSEvent.mouseLocation
                        if self.currentHitRect(extraMargin: 10).contains(currentMouse) || self.isTouchingTopEdge(currentMouse) {
                            self.expand()
                        }
                    }
                }
            } else {
                if eventType == .leftMouseDragged && isDraggingFile() && !coordinator.showingDocuments {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        coordinator.showingDocuments = true
                    }
                } else if eventType == .scrollWheel && scrollDeltaY > 3.0 {
                    collapse()
                }
            }
        } else {
            hoverTimer?.invalidate()
            hoverTimer = nil

            if coordinator.isHoveringNotch {
                withAnimation(.easeOut(duration: 0.16)) {
                    coordinator.isHoveringNotch = false
                }
            }

            if !coordinator.isExpanded {
                panel?.ignoresMouseEvents = true
            } else if !coordinator.isDraggingOver && !isMouseDown && Date().timeIntervalSince(lastManualExpandAt) >= 0.7 && collapseTimer == nil {
                collapseTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    self.collapseTimer = nil
                    let currentMouse = NSEvent.mouseLocation
                    if !self.currentHitRect(extraMargin: 16).contains(currentMouse) && !self.coordinator.isDraggingOver && (NSEvent.pressedMouseButtons & 1) == 0 {
                        self.collapse()
                    }
                }
            }
        }
    }

    private func isDraggingFile() -> Bool {
        guard (NSEvent.pressedMouseButtons & 1) != 0 else { return false }
        let pb = NSPasteboard(name: .drag)
        return pb.canReadItem(withDataConformingToTypes: [UTType.fileURL.identifier])
    }

    private func isTouchingTopEdge(_ mouse: NSPoint) -> Bool {
        guard let screen = targetScreen() else { return false }
        let frame = screen.frame
        let halfSpan = max(CGFloat(settings.notchWidth) / 2.0 + 40, 140)
        return mouse.y >= frame.maxY - 2.0 &&
            mouse.x >= frame.midX - halfSpan &&
            mouse.x <= frame.midX + halfSpan
    }

    private func currentHitRect(extraMargin: CGFloat) -> CGRect {
        guard let screen = targetScreen() else { return .zero }
        let frame = screen.frame

        let width: CGFloat
        let height: CGFloat
        if coordinator.isExpanded {
            width = NotchContentView.expandedWidth
            height = NotchContentView.expandedHeight
        } else {
            let hasMediaBadge = settings.mode == .interactive &&
                settings.showMiniBadgesWhenCollapsed &&
                systemMonitor.nowPlaying.hasActiveTrack &&
                systemMonitor.nowPlaying.isPlaying
            width = NotchContentView.collapsedTotalWidth(
                settings: settings,
                hasMediaBadge: hasMediaBadge
            )
            height = CGFloat(settings.effectiveCollapsedHeight(for: screen))
        }

        return CGRect(
            x: frame.midX - width / 2.0 - extraMargin,
            y: frame.maxY - height - extraMargin,
            width: width + extraMargin * 2,
            height: height + extraMargin * 2
        )
    }

    private func updateMousePassthrough() {
        guard settings.isVisible,
              !coordinator.isHiddenForFullscreen,
              settings.mode == .interactive else {
            panel?.ignoresMouseEvents = true
            return
        }
        let mouse = NSEvent.mouseLocation
        let dragMargin: CGFloat = isDraggingFile() ? 28 : 8
        let inside = currentHitRect(extraMargin: coordinator.isExpanded ? 14 : dragMargin).contains(mouse)
            || (!coordinator.isExpanded && isTouchingTopEdge(mouse))
        panel?.ignoresMouseEvents = !inside
    }

    // MARK: - Fullscreen & Periodic Sync

    @objc private func screenParametersChanged() {
        positionPanel()
        updateVisibilityAndInteraction()
    }

    @objc private func activeSpaceOrAppChanged() {
        updateVisibilityAndInteraction()
    }

    private func periodicSync() {
        updateVisibilityAndInteraction()
        updateMousePassthrough()
        guard settings.isVisible,
              !coordinator.isHiddenForFullscreen,
              settings.mode == .interactive else {
            return
        }
        let mouse = NSEvent.mouseLocation
        if !coordinator.isExpanded {
            if isDraggingFile() && (currentHitRect(extraMargin: 28).contains(mouse) || isTouchingTopEdge(mouse)) {
                expandFromTrigger(withGrace: true, showDocuments: true)
            } else if Date().timeIntervalSince(lastManualCollapseAt) >= 0.6, isTouchingTopEdge(mouse) {
                expandFromTrigger(withGrace: false)
            }
        } else if isDraggingFile() && !coordinator.showingDocuments && currentHitRect(extraMargin: 16).contains(mouse) {
            withAnimation(.easeInOut(duration: 0.18)) {
                coordinator.showingDocuments = true
            }
        }
    }

    private func updateVisibilityAndInteraction() {
        guard let panel else { return }

        if !settings.isVisible {
            panel.orderOut(nil)
            return
        }

        let fullscreenNow = settings.hideInFullscreen && isFullscreenAppActive()
        if coordinator.isHiddenForFullscreen != fullscreenNow {
            coordinator.isHiddenForFullscreen = fullscreenNow
        }

        if fullscreenNow {
            if coordinator.isExpanded {
                collapse()
            }
            panel.orderOut(nil)
        } else {
            if !panel.isVisible {
                positionPanel()
                panel.orderFrontRegardless()
            }
        }
    }

    private func isFullscreenAppActive() -> Bool {
        guard let screen = targetScreen() else { return false }
        let screenFrame = screen.frame

        guard let infoList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return false
        }

        let ownPID = ProcessInfo.processInfo.processIdentifier
        for info in infoList {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != ownPID,
                  let owner = info[kCGWindowOwnerName as String] as? String,
                  owner != "Finder" && owner != "Dock" && owner != "Window Server",
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict) else {
                continue
            }

            // A layer-0 window occupying the full screen width & height indicates native fullscreen
            if abs(bounds.width - screenFrame.width) < 2 &&
                abs(bounds.height - screenFrame.height) < 2 {
                return true
            }
        }
        return false
    }
}
