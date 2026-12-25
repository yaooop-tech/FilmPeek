import Foundation
import CSQLite
import Darwin

public actor IMDbRatingsStore {
    public static let shared = IMDbRatingsStore()
    private let directory: URL
    private var updateTask: Task<Void, Error>?
    public init(directory: URL = AppFiles.directory) { self.directory = directory }
    private var database: URL { directory.appendingPathComponent("imdb-ratings.sqlite") }
    public var isInstalled: Bool { FileManager.default.fileExists(atPath: database.path) }
    public var updatedAt: Date? { (try? FileManager.default.attributesOfItem(atPath: database.path)[.modificationDate]) as? Date }

    public func rating(id: String, url: URL) async throws -> RatingResult {
        if !isInstalled { try await update() }
        var db: OpaquePointer?
        guard sqlite3_open_v2(database.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { throw LookupError.message("IMDb 本地评分库暂时无法打开。") }
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT rating,votes FROM ratings WHERE id=?", -1, &statement, nil) == SQLITE_OK else { throw LookupError.message("IMDb 评分库需要重新下载。") }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, id, -1, transient)
        guard sqlite3_step(statement) == SQLITE_ROW else { return RatingResult(site: .imdb, url: url, note: "官方数据中暂无评分", source: "IMDb 官方数据集") }
        return RatingResult(site: .imdb, value: sqlite3_column_double(statement, 0), votes: Int(sqlite3_column_int64(statement, 1)), url: url, state: .ready, source: "IMDb 官方离线数据", fetchedAt: updatedAt ?? Date())
    }

    public func update() async throws {
        if let task = updateTask { return try await task.value }
        let destination = database
        let directory = directory
        let task = Task.detached(priority: .utility) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let sessionConfig = URLSessionConfiguration.ephemeral
            sessionConfig.timeoutIntervalForRequest = 45
            sessionConfig.timeoutIntervalForResource = 180
            let session = URLSession(configuration: sessionConfig)
            defer { session.invalidateAndCancel() }
            let (download, response) = try await session.download(from: URL(string: "https://datasets.imdbws.com/title.ratings.tsv.gz")!)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw LookupError.message("IMDb 官方评分下载失败，请稍后重试。") }
            let unique = UUID().uuidString
            let compressed = directory.appendingPathComponent("download-\(unique).gz")
            let tsv = directory.appendingPathComponent("download-\(unique).tsv")
            let staging = directory.appendingPathComponent("imdb-\(unique).sqlite")
            defer { for file in [compressed, tsv, staging] { try? FileManager.default.removeItem(at: file) } }
            try FileManager.default.moveItem(at: download, to: compressed)
            guard ((try FileManager.default.attributesOfItem(atPath: compressed.path)[.size]) as? Int ?? 0) < 80_000_000 else { throw LookupError.message("IMDb 数据体积异常，已停止导入。") }
            FileManager.default.createFile(atPath: tsv.path, contents: nil)
            let output = try FileHandle(forWritingTo: tsv)
            let unzip = Process()
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/gunzip")
            unzip.arguments = ["-c", compressed.path]
            unzip.standardOutput = output
            unzip.standardError = FileHandle.nullDevice
            try unzip.run()
            unzip.waitUntilExit()
            try output.close()
            guard unzip.terminationStatus == 0 else { throw LookupError.message("IMDb 下载文件不完整，请重试。") }
            try Self.importTSV(tsv, into: staging)
            guard rename(staging.path, destination.path) == 0 else { throw LookupError.message("无法保存 IMDb 评分索引。") }
        }
        updateTask = task
        defer { updateTask = nil }
        try await task.value
    }

    private static func importTSV(_ source: URL, into destination: URL) throws {
        var db: OpaquePointer?
        guard sqlite3_open(destination.path, &db) == SQLITE_OK else { throw LookupError.message("无法创建 IMDb 评分索引。") }
        defer { sqlite3_close(db) }
        sqlite3_exec(db, "PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF; CREATE TABLE ratings (id TEXT PRIMARY KEY, rating REAL NOT NULL, votes INTEGER NOT NULL) WITHOUT ROWID; BEGIN TRANSACTION", nil, nil, nil)
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "INSERT INTO ratings VALUES (?,?,?)", -1, &statement, nil) == SQLITE_OK else { throw LookupError.message("无法准备 IMDb 数据导入。") }
        defer { sqlite3_finalize(statement) }
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        var buffer = Data()
        var count = 0
        var headerSeen = false
        while let chunk = try input.read(upToCount: 131_072), !chunk.isEmpty {
            buffer.append(chunk)
            guard let last = buffer.lastIndex(of: 10) else { continue }
            for row in buffer[...last].split(separator: 10) {
                if !headerSeen {
                    guard String(decoding: row, as: UTF8.self) == "tconst\taverageRating\tnumVotes" else { throw LookupError.message("IMDb 数据格式发生变化。") }
                    headerSeen = true; continue
                }
                let fields = row.split(separator: 9)
                guard fields.count == 3, let rating = Double(String(decoding: fields[1], as: UTF8.self)),
                      (0...10).contains(rating), let votes = Int64(String(decoding: fields[2], as: UTF8.self)),
                      votes >= 0 else { throw LookupError.message("IMDb 数据行无效，旧评分库已保留。") }
                let id = String(decoding: fields[0], as: UTF8.self)
                sqlite3_bind_text(statement, 1, id, -1, transient)
                sqlite3_bind_double(statement, 2, rating)
                sqlite3_bind_int64(statement, 3, votes)
                guard sqlite3_step(statement) == SQLITE_DONE else { throw LookupError.message("IMDb 索引导入失败。") }
                sqlite3_reset(statement)
                count += 1
            }
            buffer = Data(buffer.suffix(from: buffer.index(after: last)))
        }
        guard count > 100_000, buffer.isEmpty else { throw LookupError.message("IMDb 数据不完整，旧评分库已保留。") }
        guard sqlite3_exec(db, "COMMIT", nil, nil, nil) == SQLITE_OK else { throw LookupError.message("IMDb 索引保存失败。") }
    }
}
