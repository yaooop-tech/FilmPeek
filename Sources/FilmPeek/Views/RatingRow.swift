import SwiftUI
import FilmCore

struct RatingRow: View {
    let site: RatingSite
    let rating: RatingResult?
    let isLoading: Bool
    let hasLink: Bool
    let offersSeasons: Bool
    let preparingIndex: Bool
    let open: () -> Void
    let read: () -> Void
    var details: (() -> Void)? = nil
    @ViewState private var hovering = false
    private var color: Color {
        switch site {
        case .imdb: return Color(red: 245/255, green: 197/255, blue: 24/255)
        case .douban: return Color(red: 54/255, green: 206/255, blue: 86/255)
        case .tomatoes: return Color(red: 1, green: 91/255, blue: 66/255)
        case .metacritic: return Color(red: 1, green: 204/255, blue: 51/255)
        }
    }
    private var hint: String {
        if offersSeasons { return "选择季度查看豆瓣评分" }
        if preparingIndex && isLoading { return "首次查询正在准备 IMDb 本地评分索引，其他评分会先显示。" }
        var parts = [site.title, site.metric]
        if let scope = rating?.scope { parts.append(scope) }
        if let rating, !rating.note.isEmpty { parts.append(rating.note) }
        if !hasLink && !isLoading && rating?.note.isEmpty != false { parts.append("尚未匹配到条目") }
        return parts.joined(separator: " · ")
    }
    private var displayScore: String {
        if isLoading && rating?.value == nil { return "查询中" }
        guard let rating, rating.value != nil else { return "暂无评分" }
        return rating.displayValue + (site == .tomatoes ? "%" : "")
    }
    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                BrandLogo(site: site).frame(width: 68, height: 28).accessibilityHidden(true)
                Spacer(minLength: 0)
                if isLoading && rating?.value == nil {
                    ProgressView().controlSize(.small).padding(.trailing, 3)
                } else {
                    Text(rating?.value == nil ? "—" : displayScore)
                        .foregroundStyle(rating?.value == nil ? Color.secondary : color)
                        .font(.system(size: 22, weight: .semibold, design: .rounded)).monospacedDigit()
                        .tracking(-0.5)
                }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 42, maxHeight: 42)
            .background(.white.opacity(hovering && (hasLink || offersSeasons) ? 0.085 : 0), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!hasLink && !offersSeasons).onHover { hovering = $0 }.help(hint)
        .accessibilityLabel("\(site.title)，\(displayScore)")
        .accessibilityHint(hint)
        .contextMenu {
            if hasLink {
                if let details { Button("在小窗口查看豆瓣详情", action: details) }
                Button("打开\(site.title)", action: open)
                if site != .imdb { Button("重新读取官网评分", action: read) }
            } else if offersSeasons {
                Button("选择季度", action: open)
            }
        }
    }
}

private struct BrandLogo: View {
    let site: RatingSite
    private static let logos: [RatingSite: NSImage] = Dictionary(uniqueKeysWithValues: RatingSite.allCases.compactMap { site in
        guard let url = Bundle.main.url(forResource: site.rawValue, withExtension: "png", subdirectory: "Brands"),
              let image = NSImage(contentsOf: url) else { return nil }
        return (site, image)
    })
    var body: some View {
        if let image = Self.logos[site] {
            if site == .imdb {
                // Optical sizing: reduce the dense wordmark; retain the asset's official clear space.
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit().frame(width: 64, height: 35.5)
            } else if site == .tomatoes {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit().frame(width: 65, height: 28)
            } else {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                    .frame(width: site == .douban ? 25 : 30, height: site == .douban ? 25 : 30)
                    .clipShape(RoundedRectangle(cornerRadius: site == .douban ? 5.5 : 0, style: .continuous))
            }
        } else {
            Text(site.title).font(.system(size: 12, weight: .semibold)).minimumScaleFactor(0.85).lineLimit(1)
        }
    }
}
