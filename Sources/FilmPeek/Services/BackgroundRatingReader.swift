import WebKit
import FilmCore

/// A short-lived webpage reader. Destroy its page, scripts and timers as soon as it finishes.
@MainActor final class BackgroundRatingReader: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    static let shared = BackgroundRatingReader()
    private var webView: WKWebView?
    private var current: (id: UUID, site: RatingSite, url: URL)?
    private var continuation: CheckedContinuation<RatingResult, Never>?
    private var pollTask: Task<Void, Never>?
    private var timeoutTask: Task<Void, Never>?
    private var navigation: WKNavigation?
    private let script = #"(()=>{const html=Array.from(document.querySelectorAll('script[type="application/ld+json"]')).map(s=>s.outerHTML).join('\n');return {url:location.href,html:html+((document.body?.textContent||'').includes('单集片长')?'单集片长':'')};})()"#

    func warmUp() {
        guard webView == nil else { return }
        let controller = WKUserContentController()
        controller.add(self, name: "filmpeekMetadata")
        controller.addUserScript(WKUserScript(source: "window.webkit.messageHandlers.filmpeekMetadata.postMessage(\(script));", injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController = controller
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        webView = view
    }
    func fetch(site: RatingSite, url: URL) async -> RatingResult {
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: RatingResult(site: site, url: url, state: .failed, note: "查询已取消")); return
                }
                cancelCurrent()
                warmUp()
                self.continuation = continuation
                current = (id, site, url)
                navigation = webView?.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 18))
                timeoutTask = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(20))
                    guard !Task.isCancelled, self?.current?.id == id else { return }
                    self?.finish(RatingResult(site: site, url: url, state: .verification, note: "暂未读取到评分，可右键重新读取官网"))
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in if self?.current?.id == id { self?.cancelCurrent() } }
        }
    }
    private func cancelCurrent() {
        guard let current else { return }
        finish(RatingResult(site: current.site, url: current.url, state: .failed, note: "查询已取消"))
    }
    private func finish(_ result: RatingResult) {
        let completion = continuation
        continuation = nil; current = nil; navigation = nil
        pollTask?.cancel(); pollTask = nil; timeoutTask?.cancel(); timeoutTask = nil
        webView?.navigationDelegate = nil
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "filmpeekMetadata")
        webView?.stopLoading()
        webView = nil
        completion?.resume(returning: result)
    }
    private func consume(_ payload: Any, documentComplete: Bool) {
        guard let current, let payload = payload as? [String: Any],
              let rawURL = payload["url"] as? String, current.site.validatedURL(rawURL) == current.url,
              let html = payload["html"] as? String, html.utf8.count < 500_000 else { return }
        if let result = RatingHTMLParser.parse(html, site: current.site, expectedURL: current.url) { finish(result) }
        else if documentComplete, let details = RatingHTMLParser.metadata(html, site: current.site, expectedURL: current.url) {
            var result = RatingResult(site: current.site, url: current.url, note: "该页面暂未提供可读取的评分")
            result.details = details; finish(result)
        }
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.webView === webView else { return }
        consume(message.body, documentComplete: true)
    }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard self.webView === webView, let id = current?.id else { return }
        pollTask?.cancel()
        pollTask = Task { [weak self, weak webView] in
            while !Task.isCancelled, let self, self.current?.id == id, let webView {
                if let payload = try? await webView.evaluateJavaScript(self.script), self.current?.id == id {
                    self.consume(payload, documentComplete: false)
                }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard self.webView === webView, let id = current?.id else { return }
        Task { [weak self, weak webView] in
            guard let self, let webView, let payload = try? await webView.evaluateJavaScript(self.script), current?.id == id else { return }
            consume(payload, documentComplete: true)
        }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(navigation, error: error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(navigation, error: error) }
    private func failed(_ navigation: WKNavigation?, error: Error) {
        guard let current, navigation === self.navigation, (error as NSError).code != NSURLErrorCancelled else { return }
        finish(RatingResult(site: current.site, url: current.url, state: .verification, note: "官网暂时无法读取，可稍后重试"))
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
        if url.absoluteString == "about:blank" { decisionHandler(.allow); return }
        let allowed = url.scheme == "https" && (url.host == current?.url.host || (current?.site == .douban && ["sec.douban.com", "accounts.douban.com", "www.douban.com"].contains(url.host ?? "")))
        decisionHandler(allowed ? .allow : .cancel)
    }
}
