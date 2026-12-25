import SwiftUI
import WebKit
import FilmCore

struct BrowserReadingView: View {
    let request: WebReadRequest
    let onResult: (RatingResult) -> Void
    let onClose: () -> Void
    @ViewState private var status = "正在打开官网页面…"
    @ViewState private var reloadID = UUID()
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("\(request.site.title) · \(request.title)").font(.headline)
                    Text(status).font(.caption).foregroundStyle(.secondary)
                    Text("页面正常显示后会自动读取评分。若出现验证，请在下方完成。").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("稍后") { onClose() }.keyboardShortcut(.cancelAction)
            }.padding(18)
            Divider()
            RatingWebView(request: request, onStatus: { status = $0 }, onResult: onResult,
                          onStopped: { if request.automatic { onClose() } }).id(reloadID)
            Divider()
            HStack {
                Button("重新载入") { reloadID = UUID() }
                Spacer()
                Button("在浏览器中打开") { NSWorkspace.shared.open(request.url) }
            }.padding(12)
        }.frame(minWidth: 480, minHeight: 340)
    }
}

private struct RatingWebView: NSViewRepresentable {
    let request: WebReadRequest
    let onStatus: (String) -> Void
    let onResult: (RatingResult) -> Void
    let onStopped: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.load(URLRequest(url: request.url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 25))
        return view
    }
    func updateNSView(_ view: WKWebView, context: Context) {}
    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.pollTask?.cancel(); view.stopLoading(); view.navigationDelegate = nil
    }
    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: RatingWebView
        var pollTask: Task<Void, Never>?
        private var delivered = false
        init(_ parent: RatingWebView) { self.parent = parent }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.onStatus("正在检查该作品的公开评分…")
            pollTask?.cancel()
            pollTask = Task { [weak webView, weak self] in
                guard let self else { return }
                for _ in 0..<20 {
                    guard !Task.isCancelled, !delivered, let webView else { return }
                    if let current = webView.url, parent.request.site.validatedURL(current.absoluteString) == parent.request.url,
                       let html = try? await webView.evaluateJavaScript("document.documentElement.outerHTML") as? String {
                        guard !Task.isCancelled else { return }
                        if let result = RatingHTMLParser.parse(html, site: parent.request.site, expectedURL: parent.request.url) {
                            delivered = true; parent.onResult(result); return
                        }
                        if let details = RatingHTMLParser.metadata(html, site: parent.request.site, expectedURL: parent.request.url) {
                            var result = RatingResult(site: parent.request.site, url: parent.request.url, note: "该页面暂未提供可读取的评分")
                            result.details = details
                            delivered = true; parent.onResult(result); return
                        }
                    }
                    try? await Task.sleep(for: .seconds(1))
                }
                if !Task.isCancelled { parent.onStatus("暂未读取到评分，可完成页面验证后重试，或稍后再查。") }
                if !Task.isCancelled { parent.onStopped() }
            }
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { parent.onStatus("页面暂时无法打开，请检查网络后重新载入。"); parent.onStopped() }
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
            let host = url.host ?? ""
            let expectedHost = parent.request.url.host ?? ""
            let ownSite = host == expectedHost || (parent.request.site == .douban && ["sec.douban.com", "accounts.douban.com", "www.douban.com"].contains(host))
            if url.scheme == "https", ownSite { decisionHandler(.allow) }
            else if url.absoluteString == "about:blank" { decisionHandler(.allow) }
            else { decisionHandler(.cancel) }
        }
    }
}
