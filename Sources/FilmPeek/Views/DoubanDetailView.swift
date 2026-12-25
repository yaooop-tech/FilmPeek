import SwiftUI
import WebKit
import FilmCore
import OSLog

/// A persistent, independent view of the official page, separate from score extraction.
struct DoubanDetailView: View {
    @StateObject private var browser: DoubanDetailBrowser
    init(url: URL) { _browser = StateObject(wrappedValue: DoubanDetailBrowser(url: url)) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { browser.webView.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!browser.canGoBack).help("后退").accessibilityLabel("后退")
                Button { browser.webView.goForward() } label: { Image(systemName: "chevron.right") }
                    .disabled(!browser.canGoForward).help("前进").accessibilityLabel("前进")
                Button { browser.reload() } label: { Image(systemName: "arrow.clockwise") }
                    .help("重新载入").accessibilityLabel("重新载入")
                if browser.loading { ProgressView().controlSize(.mini) }
                Spacer()
                Button { browser.adjustZoom(-0.1) } label: { Image(systemName: "minus.magnifyingglass") }
                    .disabled(browser.zoom <= 0.65).help("缩小页面").accessibilityLabel("缩小页面")
                Button { browser.adjustZoom(0.1) } label: { Image(systemName: "plus.magnifyingglass") }
                    .disabled(browser.zoom >= 1.35).help("放大页面").accessibilityLabel("放大页面")
                Button { NSWorkspace.shared.open(browser.webView.url ?? browser.originalURL) } label: { Image(systemName: "safari") }
                    .help("在默认浏览器中打开").accessibilityLabel("在默认浏览器中打开")
            }.buttonStyle(.borderless).padding(.horizontal, 14).frame(height: 38)
            Divider()
            if let error = browser.errorMessage {
                HStack { Text(error).font(.caption); Spacer(); Button("重试") { browser.reload() } }
                    .padding(10).background(.quaternary)
            }
            DoubanPage(browser: browser)
        }.frame(minWidth: 440, minHeight: 360)
    }
}

private struct DoubanPage: NSViewRepresentable {
    let browser: DoubanDetailBrowser
    func makeNSView(context: Context) -> WKWebView { browser.webView }
    func updateNSView(_ view: WKWebView, context: Context) {}
    static func dismantleNSView(_ view: WKWebView, coordinator: ()) {
        view.stopLoading(); view.navigationDelegate = nil; view.uiDelegate = nil
    }
}

@MainActor private final class DoubanDetailBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let originalURL: URL
    let webView: WKWebView
    @Published var loading = true
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var errorMessage: String?
    @Published var zoom = 0.8
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "DetailWindow")

    init(url: URL) {
        originalURL = url
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self; webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.pageZoom = zoom
        webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 25))
    }
    func reload() {
        errorMessage = nil
        if webView.url == nil { webView.load(URLRequest(url: originalURL)) } else { webView.reload() }
    }
    func adjustZoom(_ delta: Double) {
        zoom = (min(1.35, max(0.65, zoom + delta)) * 100).rounded() / 100
        webView.pageZoom = zoom
    }
    private func updateHistory() { canGoBack = webView.canGoBack; canGoForward = webView.canGoForward }
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true; errorMessage = nil; updateHistory()
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false; updateHistory()
        logger.info("Detail page loaded; expected subject \(RatingSite.douban.validatedURL(webView.url?.absoluteString) == self.originalURL)")
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
    private func failed(_ error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        loading = false; errorMessage = "页面暂时无法加载，请重试或在浏览器中打开。"; updateHistory()
    }
    private func isDouban(_ url: URL) -> Bool {
        url.scheme == "https" && url.user == nil && url.password == nil && url.port == nil &&
        ["movie.douban.com", "m.douban.com", "douban.com", "www.douban.com", "accounts.douban.com", "sec.douban.com"].contains(url.host ?? "")
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if url.absoluteString == "about:blank" { decisionHandler(.allow); return }
        if isDouban(url) {
            if action.targetFrame == nil {
                if action.navigationType == .linkActivated { webView.load(action.request) }
                decisionHandler(.cancel)
            } else { decisionHandler(.allow) }
        } else {
            if action.navigationType == .linkActivated, ["https", "http"].contains(url.scheme ?? "") { NSWorkspace.shared.open(url) }
            decisionHandler(.cancel)
        }
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.navigationType == .linkActivated, let url = action.request.url, isDouban(url) { webView.load(action.request) }
        return nil
    }
}
