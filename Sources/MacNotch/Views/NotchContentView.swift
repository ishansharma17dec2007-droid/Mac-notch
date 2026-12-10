import SwiftUI
import UniformTypeIdentifiers

struct NotchContentView: View {
    let canvasWidth: CGFloat
    let canvasHeight: CGFloat
    let onRequestCollapse: () -> Void
    let onRequestExpand: () -> Void
    let onOpenSettings: () -> Void

    @Bindable private var settings = NotchSettings.shared
    @Bindable private var coordinator = NotchCoordinator.shared
    private let systemMonitor = SystemMonitor.shared
    private let documentShelf = DocumentShelfManager.shared

    init(
        canvasWidth: CGFloat,
        canvasHeight: CGFloat,
        onRequestCollapse: @escaping () -> Void,
        onRequestExpand: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.onRequestCollapse = onRequestCollapse
        self.onRequestExpand = onRequestExpand
        self.onOpenSettings = onOpenSettings
    }

    static let expandedWidth: CGFloat = 390
    static let expandedHeight: CGFloat = 152

    private var collapsedHeight: CGFloat {
        CGFloat(settings.effectiveCollapsedHeight(for: NSScreen.main))
    }

    private var hasCollapsedMediaBadge: Bool {
        settings.mode == .interactive &&
        settings.showMiniBadgesWhenCollapsed &&
        systemMonitor.nowPlaying.hasActiveTrack &&
        systemMonitor.nowPlaying.isPlaying
    }

    static func collapsedTotalWidth(
        settings: NotchSettings,
        hasMediaBadge: Bool
    ) -> CGFloat {
        let ear = CGFloat(settings.topEarRadius)
        let extra: CGFloat = hasMediaBadge ? 44 : 0
        return CGFloat(settings.notchWidth) + ear * 2 + extra
    }

    private var currentEarRadius: CGFloat {
        coordinator.isExpanded ? 12 : CGFloat(settings.topEarRadius)
    }

    private var currentBottomRadius: CGFloat {
        coordinator.isExpanded ? 24 : CGFloat(settings.bottomCornerRadius)
    }

    private var currentWidth: CGFloat {
        if coordinator.isExpanded {
            return Self.expandedWidth
        }
        return Self.collapsedTotalWidth(
            settings: settings,
            hasMediaBadge: hasCollapsedMediaBadge
        )
    }

    private var currentHeight: CGFloat {
        coordinator.isExpanded ? Self.expandedHeight : collapsedHeight
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .frame(width: canvasWidth, height: canvasHeight)

            notchContainer
                .frame(width: currentWidth, height: currentHeight, alignment: .top)
                .animation(.spring(response: 0.35, dampingFraction: 0.78), value: coordinator.isExpanded)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: currentWidth)
                .animation(.easeOut(duration: 0.15), value: coordinator.isHoveringNotch)
        }
        .frame(width: canvasWidth, height: canvasHeight, alignment: .top)
    }

    private var notchContainer: some View {
        let shape = NotchShape(
            topEarRadius: currentEarRadius,
            bottomCornerRadius: currentBottomRadius
        )

        return ZStack(alignment: .top) {
            shape
                .fill(Color.black)
                .overlay {
                    if settings.showSubtleBorder || coordinator.isExpanded || coordinator.isDraggingOver {
                        shape.stroke(
                            coordinator.isDraggingOver
                                ? Color.accentColor.opacity(0.9)
                                : Color.white.opacity(coordinator.isExpanded ? 0.14 : 0.08),
                            lineWidth: coordinator.isDraggingOver ? 1.5 : 0.75
                        )
                    }
                }
                .shadow(
                    color: Color.black.opacity(coordinator.isExpanded ? 0.45 : 0.0),
                    radius: coordinator.isExpanded ? 18 : 0,
                    x: 0,
                    y: 6
                )

            if coordinator.isExpanded {
                expandedContent
                    .padding(.horizontal, currentEarRadius + 16)
                    .padding(.top, 14)
                    .padding(.bottom, 14)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            } else {
                collapsedContent
                    .padding(.horizontal, currentEarRadius + 10)
                    .frame(height: currentHeight)
            }
        }
        .contentShape(shape)
        .onTapGesture {
            guard settings.mode == .interactive else { return }
            if !coordinator.isExpanded {
                onRequestExpand()
            }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $coordinator.isDraggingOver) { providers in
            guard settings.mode == .interactive else { return false }
            handleFileDrop(providers: providers)
            return true
        }
    }

    // MARK: - Collapsed Content

    private var collapsedContent: some View {
        HStack(spacing: 6) {
            if hasCollapsedMediaBadge {
                Group {
                    if let artwork = systemMonitor.nowPlaying.artwork {
                        Image(nsImage: artwork)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        LinearGradient(
                            colors: [Color.indigo, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .overlay {
                            Image(systemName: "music.note")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: max(14, collapsedHeight - 9), height: max(14, collapsedHeight - 9))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }

            Spacer(minLength: 0)

            if hasCollapsedMediaBadge {
                MiniEqualizerView()
                    .transition(.opacity)
            }
        }
    }

    // MARK: - Expanded Content

    private var expandedContent: some View {
        Group {
            if coordinator.showingDocuments || coordinator.isDraggingOver {
                documentsView
            } else {
                mediaView
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var mediaView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Group {
                    if let artwork = systemMonitor.nowPlaying.artwork {
                        Image(nsImage: artwork)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        ZStack {
                            LinearGradient(
                                colors: [Color.indigo.opacity(0.8), Color.purple.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            Image(systemName: systemMonitor.nowPlaying.isPlaying ? "waveform" : "music.note")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(systemMonitor.nowPlaying.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                    Text(systemMonitor.nowPlaying.artist)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                    if !systemMonitor.nowPlaying.album.isEmpty {
                        Text(systemMonitor.nowPlaying.album)
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.45))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                utilityButtons
            }

            if systemMonitor.nowPlaying.hasActiveTrack && systemMonitor.nowPlaying.duration > 0 {
                MediaProgressView(nowPlaying: systemMonitor.nowPlaying)
            } else {
                Spacer(minLength: 0)
            }

            HStack(spacing: 16) {
                Button { systemMonitor.previousTrack() } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)

                Button { systemMonitor.togglePlayPause() } label: {
                    Image(systemName: systemMonitor.nowPlaying.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 24))
                }
                .buttonStyle(.plain)

                Button { systemMonitor.nextTrack() } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 9) {
                    Button { systemMonitor.volumeDown() } label: {
                        Image(systemName: "speaker.wave.1.fill")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)

                    Button { systemMonitor.toggleMute() } label: {
                        Image(systemName: "speaker.slash.fill")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)

                    Button { systemMonitor.volumeUp() } label: {
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    private var documentsView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("Documents")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))

                if !documentShelf.items.isEmpty {
                    Text("\(documentShelf.items.count)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.white.opacity(0.12)))

                    Button("Clear") {
                        documentShelf.clearAll()
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .buttonStyle(.plain)
                }

                Spacer()

                utilityButtons
            }

            if documentShelf.items.isEmpty || coordinator.isDraggingOver {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        coordinator.isDraggingOver ? Color.accentColor : Color.white.opacity(0.22),
                        style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(coordinator.isDraggingOver ? Color.accentColor.opacity(0.14) : Color.white.opacity(0.04))
                    )
                    .overlay {
                        VStack(spacing: 4) {
                            Image(systemName: "arrow.down.doc.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(coordinator.isDraggingOver ? Color.accentColor : .white.opacity(0.6))
                            Text(coordinator.isDraggingOver ? "Release to drop in notch" : "Drag & drop documents onto the notch")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.68))
                        }
                    }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(documentShelf.items) { item in
                            DocumentChipView(
                                item: item,
                                onOpen: { documentShelf.openItem(item) },
                                onReveal: { documentShelf.revealInFinder(item) },
                                onCopyPath: { documentShelf.copyPath(item) },
                                onRemove: { documentShelf.remove(item) }
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var utilityButtons: some View {
        HStack(spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    coordinator.showingDocuments.toggle()
                }
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: coordinator.showingDocuments ? "music.note" : "doc.on.doc.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.white.opacity(coordinator.showingDocuments ? 0.18 : 0.08)))

                    if !coordinator.showingDocuments && !documentShelf.items.isEmpty {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 6, height: 6)
                            .offset(x: 1, y: -1)
                    }
                }
            }
            .buttonStyle(.plain)
            .help(coordinator.showingDocuments ? "Show Now Playing" : "Show Dropped Documents")

            Button {
                onRequestCollapse()
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .help("Notch Settings")

            Button {
                onRequestCollapse()
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .help("Collapse Notch")
        }
    }

    // MARK: - Drop Handler

    private func handleFileDrop(providers: [NSItemProvider]) {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    var resolvedURL: URL?
                    if let data = item as? Data {
                        resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let url = item as? URL {
                        resolvedURL = url
                    } else if let str = item as? String {
                        resolvedURL = URL(string: str)
                    }
                    if let url = resolvedURL {
                        DispatchQueue.main.async {
                            documentShelf.addURLs([url])
                            coordinator.showingDocuments = true
                            if !coordinator.isExpanded {
                                onRequestExpand()
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Helper Views

private struct DocumentChipView: View {
    let item: ShelvedDocument
    let onOpen: () -> Void
    let onReveal: () -> Void
    let onCopyPath: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Image(nsImage: item.icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 34, height: 34)
                    .padding(.top, 4)

                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.7), Color.black.opacity(0.6))
                }
                .buttonStyle(.plain)
                .offset(x: 6, y: -2)
            }

            Text(item.name)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.88))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 72)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture(perform: onOpen)
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider(object: item.url as NSURL)
        }
        .contextMenu {
            Button("Open", action: onOpen)
            Button("Reveal in Finder", action: onReveal)
            Button("Copy File Path", action: onCopyPath)
            Divider()
            Button("Remove from Notch", role: .destructive, action: onRemove)
        }
        .help("\(item.name) — Click to open or drag out to another app")
    }
}

private struct MiniEqualizerView: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.28)) { context in
            let tick = Int(context.date.timeIntervalSince1970 * 3.5)
            HStack(spacing: 1.5) {
                ForEach(0..<3, id: \.self) { idx in
                    let heights: [CGFloat] = [4, 9, 6, 11, 5, 8]
                    let h = heights[(tick + idx * 2) % heights.count]
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.green)
                        .frame(width: 2, height: h)
                        .animation(.easeInOut(duration: 0.22), value: h)
                }
            }
        }
    }
}

private struct MediaProgressView: View {
    let nowPlaying: NowPlayingInfo

    var body: some View {
        TimelineView(.periodic(from: .now, by: nowPlaying.isPlaying ? 1.0 : 60.0)) { context in
            let elapsed = nowPlaying.currentElapsed(at: context.date)
            let progress = nowPlaying.duration > 0 ? min(1, max(0, elapsed / nowPlaying.duration)) : 0

            VStack(spacing: 3) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.14))
                        Capsule()
                            .fill(Color.white.opacity(0.85))
                            .frame(width: max(3, geo.size.width * progress))
                    }
                }
                .frame(height: 3)

                HStack {
                    Text(Self.formatDuration(elapsed))
                    Spacer()
                    Text(Self.formatDuration(nowPlaying.duration))
                }
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
            }
        }
    }

    private static func formatDuration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
