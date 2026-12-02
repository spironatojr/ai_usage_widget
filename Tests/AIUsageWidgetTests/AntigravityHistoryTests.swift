import SQLite3
import XCTest
@testable import AIUsageWidget

final class AntigravityHistoryTests: XCTestCase {
    func testOpensWALDatabaseLeftWithoutSideFilesByAgy() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("session with space.db")

        var writer: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &writer), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(writer, """
            PRAGMA journal_mode=WAL;
            CREATE TABLE gen_metadata (idx integer PRIMARY KEY, data blob);
            INSERT INTO gen_metadata VALUES (1, x'00');
            """, nil, nil, nil), SQLITE_OK)
        sqlite3_close(writer)
        // agy removes the WAL side files on exit; Apple's SQLite keeps them.
        try? FileManager.default.removeItem(atPath: url.path + "-wal")
        try? FileManager.default.removeItem(atPath: url.path + "-shm")

        let opened = try XCTUnwrap(
            AntigravityDataReader.openHistoryDatabase(url, query: "SELECT count(*) FROM gen_metadata")
        )
        XCTAssertEqual(sqlite3_step(opened.1), SQLITE_ROW)
        XCTAssertEqual(sqlite3_column_int(opened.1, 0), 1)
        sqlite3_finalize(opened.1)
        sqlite3_close(opened.0)

        let leftovers = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertEqual(leftovers, ["session with space.db"])
    }
}
