import Foundation

// Never forward a credential or a title query to an unrelated redirect target.
final class LookupRedirectPolicy: NSObject, URLSessionTaskDelegate {
    static func allowed(from: URL?, to: URL?) -> Bool {
        guard let from, let to, from.scheme == "https", to.scheme == "https",
              let host = from.host, to.host == host, from.port == to.port,
              to.user == nil, to.password == nil else { return false }
        return host != "api.mdblist.com"
    }
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(Self.allowed(from: task.originalRequest?.url, to: request.url) ? request : nil)
    }
}

public final class HTTPClient: @unchecked Sendable {
    public static let shared = HTTPClient()
    private let session: URLSession
    public init() {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.7.0"
        config.timeoutIntervalForRequest = 14
        config.timeoutIntervalForResource = 25
        config.httpAdditionalHeaders = ["User-Agent": "FilmPeek/\(version) (https://github.com/yaooop-tech/FilmPeek)", "Accept-Language": "zh-CN,zh;q=0.9,en;q=0.7"]
        session = URLSession(configuration: config, delegate: LookupRedirectPolicy(), delegateQueue: nil)
    }
    public func data(_ url: URL, timeout: TimeInterval? = nil) async throws -> Data {
        var request = URLRequest(url: url)
        if let timeout { request.timeoutInterval = timeout }
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw LookupError.message("没有收到有效的网络响应。") }
        guard response.statusCode == 200 else {
            if response.statusCode == 429 { throw LookupError.message("该来源请求较多，请稍后再试。") }
            if response.statusCode == 401 || response.statusCode == 403 { throw LookupError.message("该来源需要验证或有效的接口密钥。") }
            throw LookupError.message("该来源暂时无法读取（\(response.statusCode)）。")
        }
        guard data.count <= 5_000_000 else { throw LookupError.message("网页内容过大，已停止读取。") }
        return data
    }
    public func json(_ url: URL) async throws -> Any { try JSONSerialization.jsonObject(with: await data(url)) }
    public static func url(_ base: String, _ parameters: [String: String]) -> URL {
        var parts = URLComponents(string: base)!
        parts.queryItems = parameters.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        return parts.url!
    }
}
