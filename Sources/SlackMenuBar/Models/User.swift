import Foundation
import GRDB

/// User model matching existing SQLite schema from slack-status Rust tool
struct User: Codable, FetchableRecord, PersistableRecord, Identifiable {
    static let databaseTableName = "users"

    var workspace: String
    var userId: String
    var email: String?
    var name: String?
    var username: String?
    var cachedAt: String  // ISO8601 string to match existing schema

    var id: String { "\(workspace):\(userId)" }

    // Map Swift property names to database column names
    enum CodingKeys: String, CodingKey {
        case workspace
        case userId = "user_id"
        case email
        case name
        case username
        case cachedAt = "cached_at"
    }
}

/// Presence status from Slack API
enum PresenceStatus: String {
    case active
    case away
    case unknown

    var isOnline: Bool { self == .active }
}

/// Combined user with their presence status
struct UserPresence: Identifiable {
    let user: User
    let presence: PresenceStatus

    var id: String { user.id }
    var displayName: String { user.name ?? user.username ?? "Unknown" }
}
