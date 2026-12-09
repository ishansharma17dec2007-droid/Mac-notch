import Foundation
import AppKit
import Observation

struct ShelvedDocument: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let name: String
    let addedAt: Date

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }
}

@Observable
final class DocumentShelfManager {
    static let shared = DocumentShelfManager()

    private let defaultsKey = "shelvedDocumentPaths"
    var items: [ShelvedDocument] = []

    private init() {
        restoreSavedItems()
    }

    func addURLs(_ urls: [URL]) {
        var added = false
        for url in urls {
            let standardized = url.standardizedFileURL
            guard FileManager.default.fileExists(atPath: standardized.path) else { continue }
            if !items.contains(where: { $0.url.standardizedFileURL == standardized }) {
                items.insert(
                    ShelvedDocument(
                        url: standardized,
                        name: standardized.lastPathComponent,
                        addedAt: Date()
                    ),
                    at: 0
                )
                added = true
            }
        }
        if items.count > 15 {
            items = Array(items.prefix(15))
        }
        if added {
            saveItems()
        }
    }

    func remove(_ item: ShelvedDocument) {
        items.removeAll { $0.id == item.id }
        saveItems()
    }

    func clearAll() {
        items.removeAll()
        saveItems()
    }

    func openItem(_ item: ShelvedDocument) {
        NSWorkspace.shared.open(item.url)
    }

    func revealInFinder(_ item: ShelvedDocument) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func copyPath(_ item: ShelvedDocument) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(item.url.path, forType: .string)
    }

    private func saveItems() {
        let paths = items.map { $0.url.path }
        UserDefaults.standard.set(paths, forKey: defaultsKey)
    }

    private func restoreSavedItems() {
        guard let paths = UserDefaults.standard.stringArray(forKey: defaultsKey) else { return }
        let fm = FileManager.default
        items = paths.compactMap { path in
            guard fm.fileExists(atPath: path) else { return nil }
            let url = URL(fileURLWithPath: path)
            return ShelvedDocument(url: url, name: url.lastPathComponent, addedAt: Date())
        }
    }
}
