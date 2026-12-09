import Foundation
import AppKit
import Observation

struct NowPlayingInfo: Equatable {
    var appName: String = ""
    var title: String = "Not Playing"
    var artist: String = "System Media"
    var album: String = ""
    var isPlaying: Bool = false
    var hasActiveTrack: Bool = false
    var duration: Double = 0
    var elapsedTime: Double = 0
    var timestamp: Date = Date()
    var playbackRate: Double = 0
    var artworkIdentifier: String = ""
    var artwork: NSImage?

    static func == (lhs: NowPlayingInfo, rhs: NowPlayingInfo) -> Bool {
        lhs.appName == rhs.appName &&
        lhs.title == rhs.title &&
        lhs.artist == rhs.artist &&
        lhs.album == rhs.album &&
        lhs.isPlaying == rhs.isPlaying &&
        lhs.hasActiveTrack == rhs.hasActiveTrack &&
        lhs.duration == rhs.duration &&
        lhs.elapsedTime == rhs.elapsedTime &&
        lhs.timestamp == rhs.timestamp &&
        lhs.playbackRate == rhs.playbackRate &&
        lhs.artworkIdentifier == rhs.artworkIdentifier &&
        (lhs.artwork != nil) == (rhs.artwork != nil)
    }

    func currentElapsed(at date: Date = Date()) -> Double {
        guard duration > 0 else { return 0 }
        let base = elapsedTime
        let delta = (isPlaying && playbackRate > 0) ? date.timeIntervalSince(timestamp) * playbackRate : 0
        return min(duration, max(0, base + delta))
    }
}

private struct BridgePayload: Decodable {
    let title: String
    let artist: String
    let album: String
    let duration: Double
    let elapsed: Double
    let timestamp: Double
    let rate: Double
    let isPlaying: Bool
    let artworkKey: String
    let artworkBase64: String?
}

@Observable
final class SystemMonitor {
    static let shared = SystemMonitor()

    var nowPlaying = NowPlayingInfo()

    private var timer: Timer?
    private var isActivePolling = false

    // MediaRemote Perl bridge process
    private var bridgeProcess: Process?
    private var bridgeInputPipe: Pipe?
    private var bridgeOutputBuffer = Data()
    private var cachedArtworkKey: String = ""
    private var cachedArtwork: NSImage?
    private var isBridgeRunning = false

    private init() {
        startMediaBridge()
        refresh()
    }

    func startMonitoring(fast: Bool = false) {
        timer?.invalidate()
        isActivePolling = fast
        let interval: TimeInterval = fast ? 2.0 : 5.0
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        if !isBridgeRunning {
            startMediaBridge()
        } else if fast {
            sendBridgeCommand("refresh")
        }
        refresh()
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        stopMediaBridge()
    }

    func refresh() {
        if !isBridgeRunning {
            fallbackAppleScriptNowPlaying()
        }
    }

    func refreshNowPlaying() {
        if isBridgeRunning {
            sendBridgeCommand("refresh")
        } else {
            fallbackAppleScriptNowPlaying()
        }
    }

    // MARK: - Persistent Perl MediaRemote Bridge

    private func bridgeDylibPath() -> String? {
        if let bundled = Bundle.main.path(forResource: "libMediaRemoteBridge", ofType: "dylib"),
           FileManager.default.fileExists(atPath: bundled) {
            return bundled
        }
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let devPath = repoRoot
            .appendingPathComponent("build/MacNotch.app/Contents/Resources/libMediaRemoteBridge.dylib")
            .path
        if FileManager.default.fileExists(atPath: devPath) {
            return devPath
        }
        return nil
    }

    private func startMediaBridge() {
        guard !isBridgeRunning, let dylibPath = bridgeDylibPath() else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        let escapedPath = dylibPath.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let perlScript = """
        use Foundation;
        use DynaLoader;
        DynaLoader::dl_load_file("\(escapedPath)") or die DynaLoader::dl_error();
        @MRBridge::ISA = qw(PerlObjCBridge);
        MRBridge->start();
        NSRunLoop->mainRunLoop->run();
        """
        process.arguments = ["-MFoundation", "-e", perlScript]

        let outPipe = Pipe()
        let inPipe = Pipe()
        process.standardOutput = outPipe
        process.standardInput = inPipe
        process.standardError = FileHandle.nullDevice

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            self?.processBridgeData(chunk)
        }

        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.isBridgeRunning = false
                self?.bridgeProcess = nil
                self?.bridgeInputPipe = nil
            }
        }

        do {
            try process.run()
            bridgeProcess = process
            bridgeInputPipe = inPipe
            isBridgeRunning = true
        } catch {
            isBridgeRunning = false
        }
    }

    private func stopMediaBridge() {
        bridgeInputPipe?.fileHandleForWriting.closeFile()
        if let process = bridgeProcess, process.isRunning {
            process.terminate()
        }
        bridgeProcess = nil
        bridgeInputPipe = nil
        isBridgeRunning = false
    }

    private func sendBridgeCommand(_ command: String) {
        guard isBridgeRunning, let handle = bridgeInputPipe?.fileHandleForWriting else { return }
        if let data = (command + "\n").data(using: .utf8) {
            try? handle.write(contentsOf: data)
        }
    }

    private func processBridgeData(_ chunk: Data) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.bridgeOutputBuffer.append(chunk)

            let newline = UInt8(ascii: "\n")
            while let idx = self.bridgeOutputBuffer.firstIndex(of: newline) {
                let lineData = self.bridgeOutputBuffer.subdata(in: 0..<idx)
                self.bridgeOutputBuffer.removeSubrange(0...idx)
                if !lineData.isEmpty {
                    self.handleBridgeLine(lineData)
                }
            }
        }
    }

    private func handleBridgeLine(_ lineData: Data) {
        guard let payload = try? JSONDecoder().decode(BridgePayload.self, from: lineData) else {
            return
        }

        if payload.title.isEmpty {
            cachedArtworkKey = ""
            cachedArtwork = nil
            nowPlaying = NowPlayingInfo()
            return
        }

        var artworkImage: NSImage?
        if payload.artworkKey.isEmpty {
            cachedArtworkKey = ""
            cachedArtwork = nil
            artworkImage = nil
        } else if payload.artworkKey == cachedArtworkKey, let cached = cachedArtwork {
            artworkImage = cached
        } else if let b64 = payload.artworkBase64,
                  let data = Data(base64Encoded: b64),
                  let image = NSImage(data: data) {
            cachedArtworkKey = payload.artworkKey
            cachedArtwork = image
            artworkImage = image
        } else {
            artworkImage = cachedArtwork
        }

        nowPlaying = NowPlayingInfo(
            appName: "Now Playing",
            title: payload.title,
            artist: payload.artist.isEmpty ? (payload.album.isEmpty ? "Unknown Artist" : payload.album) : payload.artist,
            album: payload.album,
            isPlaying: payload.isPlaying,
            hasActiveTrack: true,
            duration: payload.duration,
            elapsedTime: payload.elapsed,
            timestamp: Date(timeIntervalSince1970: payload.timestamp),
            playbackRate: payload.rate > 0 ? payload.rate : (payload.isPlaying ? 1.0 : 0.0),
            artworkIdentifier: payload.artworkKey,
            artwork: artworkImage
        )
    }

    // MARK: - Media Controls

    func sendMediaKey(_ keyCode: Int32) {
        func postKey(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = Int((keyCode << 16) | (down ? 0xa00 : 0xb00))
            if let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ) {
                event.cgEvent?.post(tap: .cghidEventTap)
            }
        }
        postKey(down: true)
        postKey(down: false)
    }

    func togglePlayPause() {
        if isBridgeRunning {
            sendBridgeCommand("toggle")
            nowPlaying.isPlaying.toggle()
        } else {
            sendMediaKey(16)
            nowPlaying.isPlaying.toggle()
        }
    }

    func nextTrack() {
        if isBridgeRunning {
            sendBridgeCommand("next")
        } else {
            sendMediaKey(17)
        }
    }

    func previousTrack() {
        if isBridgeRunning {
            sendBridgeCommand("prev")
        } else {
            sendMediaKey(18)
        }
    }

    func volumeUp() {
        sendMediaKey(0)
    }

    func volumeDown() {
        sendMediaKey(1)
    }

    func toggleMute() {
        sendMediaKey(7)
    }

    // MARK: - Desktop AppleScript Fallback

    private func fallbackAppleScriptNowPlaying() {
        let runningBundleIDs = Set(
            NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier }
        )

        DispatchQueue.global(qos: .utility).async { [weak self] in
            var result = NowPlayingInfo()

            if runningBundleIDs.contains("com.spotify.client") {
                if let info = self?.queryAppleScript(
                    """
                    tell application "Spotify"
                        if player state is playing or player state is paused then
                            set tName to name of current track
                            set tArtist to artist of current track
                            set pState to (player state is playing) as string
                            return tName & "||" & tArtist & "||" & pState
                        end if
                    end tell
                    """,
                    appName: "Spotify"
                ) {
                    result = info
                }
            } else if runningBundleIDs.contains("com.apple.Music") {
                if let info = self?.queryAppleScript(
                    """
                    tell application "Music"
                        if player state is playing or player state is paused then
                            set tName to name of current track
                            set tArtist to artist of current track
                            set pState to (player state is playing) as string
                            return tName & "||" & tArtist & "||" & pState
                        end if
                    end tell
                    """,
                    appName: "Music"
                ) {
                    result = info
                }
            }

            DispatchQueue.main.async {
                if !(self?.isBridgeRunning ?? false) {
                    self?.nowPlaying = result
                }
            }
        }
    }

    private func queryAppleScript(_ source: String, appName: String) -> NowPlayingInfo? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source),
              let descriptor = script.executeAndReturnError(&error).stringValue else {
            return nil
        }
        let parts = descriptor.components(separatedBy: "||")
        guard parts.count == 3 else { return nil }
        let playing = parts[2].lowercased() == "true"
        return NowPlayingInfo(
            appName: appName,
            title: parts[0].isEmpty ? "Unknown Track" : parts[0],
            artist: parts[1].isEmpty ? appName : parts[1],
            isPlaying: playing,
            hasActiveTrack: true,
            playbackRate: playing ? 1.0 : 0.0
        )
    }

}
