import Foundation
import CSQLite

public enum AppFiles {
    public static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FilmPeek", isDirectory: true)
    }
}

public actor LocalCache {
    public static let shared = LocalCache()
    private var db: OpaquePointer?
    private let directory: URL
    public init(directory: URL = AppFiles.directory) { self.directory = directory }
    deinit { if let db { sqlite3_close(db) } }
    public func closeWhenIdle() {
        if let db, sqlite3_close(db) == SQLITE_OK { self.db = nil }
    }
    private func open() throws -> OpaquePointer {
        if let db { return db }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var pointer: OpaquePointer?
        guard sqlite3_open(directory.appendingPathComponent("cache.sqlite").path, &pointer) == SQLITE_OK, let pointer else { throw LookupError.message("无法打开本地缓存。") }
        db = pointer
        sqlite3_exec(pointer, "PRAGMA journal_mode=WAL; CREATE TABLE IF NOT EXISTS cache (key TEXT PRIMARY KEY, payload BLOB NOT NULL, written REAL NOT NULL)", nil, nil, nil)
        return pointer
    }
    public func get<T: Decodable>(_ type: T.Type, key: String, maxAge: TimeInterval = 86_400) -> T? {
        guard let db = try? open() else { return nil }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT payload, written FROM cache WHERE key=?", -1, &statement, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, key, -1, transient)
        guard sqlite3_step(statement) == SQLITE_ROW, Date().timeIntervalSince1970 - sqlite3_column_double(statement, 1) <= maxAge, let bytes = sqlite3_column_blob(statement, 0) else { return nil }
        return try? JSONDecoder().decode(type, from: Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0))))
    }
    public func put<T: Encodable>(_ value: T, key: String) throws {
        let data = try JSONEncoder().encode(value)
        let db = try open()
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO cache (key,payload,written) VALUES (?,?,?)", -1, &statement, nil) == SQLITE_OK else { throw LookupError.message("缓存写入失败。") }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, key, -1, transient)
        _ = data.withUnsafeBytes { sqlite3_bind_blob(statement, 2, $0.baseAddress, Int32(data.count), transient) }
        sqlite3_bind_double(statement, 3, Date().timeIntervalSince1970)
        guard sqlite3_step(statement) == SQLITE_DONE else { throw LookupError.message("缓存写入失败。") }
    }
    public func clear() throws {
        guard sqlite3_exec(try open(), "DELETE FROM cache", nil, nil, nil) == SQLITE_OK else {
            throw LookupError.message("清除缓存失败，请稍后再试。")
        }
        closeWhenIdle()
    }
}

let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
