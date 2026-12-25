import SwiftUI
import FilmCore

struct MediaHeader: View {
    let item: MediaItem
    private var originalName: String {
        let name = item.details?.nativeTitle ?? item.originalTitle
        return MediaQuery.normalized(name) == MediaQuery.normalized(item.title) ? "" : name
    }
    private var facts: String {
        [item.year, item.details?.runtimeLabel ?? "", item.kind == "影视作品" ? "" : item.kind]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.title).font(.system(size: 16, weight: .semibold)).lineLimit(2).help(item.title)
            if !originalName.isEmpty {
                Text(originalName).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(2)
                    .help(originalName)
            }
            if !facts.isEmpty {
                Text(facts).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
            }
            if let genres = item.details?.genres, !genres.isEmpty {
                Text(genres.joined(separator: " / ")).font(.system(size: 11)).foregroundStyle(.secondary)
                    .lineLimit(2).help(genres.joined(separator: " / "))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 3).padding(.top, 3).padding(.bottom, 2)
        .background(PanelDragArea())
    }
}
