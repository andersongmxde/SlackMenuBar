import Foundation
import GRDB

/// SQLite database service for caching Slack users
/// Uses same database location as existing Rust slack-status tool: ~/.cache/slack-status/users.db
final class DatabaseService: Sendable {
    private let dbQueue: DatabaseQueue

    static let shared: DatabaseService = {
        do {
            return try DatabaseService()
        } catch {
            fatalError("Failed to initialize database: \(error)")
        }
    }()

    private init() throws {
        let cacheDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".cache/slack-status")

        // Create directory if needed
        try FileManager.default.createDirectory(
            at: cacheDir,
            withIntermediateDirectories: true
        )

        let dbPath = cacheDir.appendingPathComponent("users.db")
        dbQueue = try DatabaseQueue(path: dbPath.path)

        // Run migrations
        try migrator.migrate(dbQueue)
    }

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            // Match existing schema from Rust slack-status tool
            try db.create(table: "users", ifNotExists: true) { t in
                t.column("workspace", .text).notNull()
                t.column("user_id", .text).notNull()
                t.column("email", .text)
                t.column("name", .text)
                t.column("username", .text)
                t.column("cached_at", .text).notNull()
                t.primaryKey(["workspace", "user_id"])
            }
            try db.create(
                index: "idx_email",
                on: "users",
                columns: ["workspace", "email"],
                ifNotExists: true
            )
        }
        return migrator
    }

    /// Fetch all cached users for a workspace
    func fetchUsers(workspace: String) async throws -> [User] {
        try await dbQueue.read { db in
            try User
                .filter(Column("workspace") == workspace)
                .fetchAll(db)
        }
    }

    /// Cache users for a workspace (replaces existing)
    func cacheUsers(_ users: [User], workspace: String) async throws {
        try await dbQueue.write { db in
            // Delete existing users for this workspace
            try User
                .filter(Column("workspace") == workspace)
                .deleteAll(db)

            // Insert new users
            for user in users {
                try user.insert(db)
            }
        }
    }

    /// Check if cache is valid (not older than maxAge)
    func isCacheValid(workspace: String, maxAge: TimeInterval = 86400) async -> Bool {
        do {
            return try await dbQueue.read { db in
                // Get any user from this workspace
                guard let user = try User
                    .filter(Column("workspace") == workspace)
                    .fetchOne(db) else {
                    return false
                }

                // Parse ISO8601 date
                let formatter = ISO8601DateFormatter()
                formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

                // Try with fractional seconds first, then without
                guard let cachedAt = formatter.date(from: user.cachedAt)
                    ?? ISO8601DateFormatter().date(from: user.cachedAt) else {
                    return false
                }

                let age = Date().timeIntervalSince(cachedAt)
                return age < maxAge
            }
        } catch {
            return false
        }
    }
}
