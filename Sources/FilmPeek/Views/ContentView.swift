import SwiftUI
import FilmCore

private struct CardHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct ContentView: View {
    @ObservedObject var store: LookupStore
    @FocusState private var searchFocused: Bool
    @ViewState private var hovered: String?
    @ObservedObject private var shortcut = GlobalHotKey.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let item = store.selected {
                MediaHeader(item: item)
                    .contextMenu {
                        Button("刷新评分") { store.choose(item, force: true) }
                        if store.candidates.count > 1 { Button("选择其他作品或季度") { store.showCandidates() } }
                        Button("查询其他片名") { store.reset() }
                        Divider()
                        Button("设置…") { AppControls.shared.settings() }
                    }
                Rectangle().fill(.white.opacity(0.13)).frame(height: 0.5).padding(.horizontal, 3)
                VStack(spacing: 2) {
                    ForEach(RatingSite.allCases) { site in
                        let linked = (store.ratings[site]?.url ?? item.url(for: site)) != nil
                        let seasons = site == .douban && store.candidates.contains { $0.externalIDs["douban"] != nil && $0.title.contains("季") }
                        RatingRow(site: site, rating: store.ratings[site], isLoading: store.loading.contains(site),
                                  hasLink: linked, offersSeasons: !linked && seasons,
                                  preparingIndex: site == .imdb && store.preparingIMDb,
                                  open: { if linked { store.open(site) } else { store.showCandidates() } },
                                  read: { store.readInBrowser(site) },
                                  details: site == .douban && linked ? { store.showDoubanDetails() } : nil)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("电影或剧集名称", text: Binding(get: { store.queryText }, set: store.editQuery))
                        .textFieldStyle(.plain).focused($searchFocused)
                        .onSubmit { store.submit() }
                        .accessibilityLabel("影视名称")
                    if store.searching { ProgressView().controlSize(.small) }
                    Button { AppControls.shared.settings() } label: {
                        Image(systemName: "gearshape").font(.system(size: 13)).foregroundStyle(.secondary)
                            .frame(width: 20, height: 20).contentShape(Rectangle())
                    }.buttonStyle(.plain).help("设置 (⌘,)").accessibilityLabel("设置")
                }.padding(.horizontal, 10).padding(.vertical, 9)
                    .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 11))
                if !store.candidates.isEmpty { candidateList }
                else if !store.searching && !store.message.isEmpty {
                    Text(store.message).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                } else if !store.searching && shortcut.isEnabled && !shortcut.isListening && !shortcut.isRecording && !shortcut.message.isEmpty {
                    Button("快捷键未启用，点此检查设置") { AppControls.shared.settings() }
                        .buttonStyle(.link).font(.caption).padding(.horizontal, 4)
                }
            }
        }
        .padding(12).frame(width: CardLayout.width).fixedSize(horizontal: false, vertical: true)
        .background(LinearGradient(colors: [Color(white: 0.155), Color(white: 0.102)], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 19))
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.12), lineWidth: 0.5))
        .clipShape(RoundedRectangle(cornerRadius: 19)).preferredColorScheme(.dark)
        .background(GeometryReader { geometry in Color.clear.preference(key: CardHeight.self, value: geometry.size.height) })
        .onPreferenceChange(CardHeight.self) { WindowRouter.shared.resize(height: $0) }
        .onExitCommand { WindowRouter.shared.dismiss() }
        .onChange(of: store.selected == nil) { _, searching in if searching { searchFocused = true } }
        .onChange(of: store.queryFocusRequest) { _, _ in searchFocused = true }
        .onChange(of: store.candidates.map(\.id)) { _, _ in hovered = nil }
        .onAppear { searchFocused = store.selected == nil }
    }
    private var candidateList: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(Array(store.candidates.enumerated()), id: \.element.id) { index, item in
                        let active = hovered.map { $0 == item.id } ?? (store.highlighted == index)
                        Button { store.choose(item) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                                Text([item.year, item.kind].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).frame(height: 50)
                            .background(.white.opacity(active ? 0.13 : 0.035), in: RoundedRectangle(cornerRadius: 9))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).id(index)
                            .help([item.title, item.originalTitle, item.summary].filter { !$0.isEmpty }.joined(separator: " · "))
                            .onHover { inside in
                                if inside { hovered = item.id }
                                else if hovered == item.id { hovered = nil }
                            }
                    }
                }
            }
            .frame(height: min(CGFloat(store.candidates.count) * 53 - 3, 262))
            .onChange(of: store.highlighted) { _, index in
                hovered = nil
                if let index { reader.scrollTo(index) }
            }
        }
    }
}
