import Foundation
import Combine

struct LibraryData: Codable {
    var favorites: [Song] = []
    var recent: [Song] = []
    var searches: [String] = []
}

/// 本地资料库：我喜欢 / 最近播放 / 搜索历史
final class LibraryStore: ObservableObject {
    @Published var favorites: [Song] = []
    @Published var recent: [Song] = []
    @Published var searches: [String] = []

    private let fileURL: URL

    init() {
        let fm = FileManager.default
        let baseDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = baseDir.appendingPathComponent("AppleMusic", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("library.json")
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let d = try? JSONDecoder().decode(LibraryData.self, from: data) else { return }
        favorites = d.favorites
        recent = d.recent
        searches = d.searches
    }

    private func save() {
        let d = LibraryData(favorites: favorites, recent: recent, searches: searches)
        if let data = try? JSONEncoder().encode(d) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func isFavorite(_ song: Song) -> Bool {
        favorites.contains { $0.id == song.id }
    }

    func toggleFavorite(_ song: Song) {
        if let idx = favorites.firstIndex(where: { $0.id == song.id }) {
            favorites.remove(at: idx)
        } else {
            // 不喜欢已下架的锁歌进收藏
            var s = song
            if s.locked { return }
            s.locked = false
            favorites.insert(s, at: 0)
        }
        save()
    }

    func addRecent(_ song: Song) {
        recent.removeAll { $0.id == song.id }
        recent.insert(song, at: 0)
        if recent.count > 100 { recent = Array(recent.prefix(100)) }
        save()
    }

    func addSearch(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        searches.removeAll { $0 == t }
        searches.insert(t, at: 0)
        if searches.count > 12 { searches = Array(searches.prefix(12)) }
        save()
    }

    func clearSearches() {
        searches = []
        save()
    }

    func clearRecent() {
        recent = []
        save()
    }
}
