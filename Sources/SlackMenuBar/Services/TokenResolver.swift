import Foundation

/// Resolves Slack bot token from file or environment
/// Follows existing pattern from ~/.claude/rust-tools/crates/common/src/token.rs
enum TokenResolver {
    enum TokenError: LocalizedError {
        case noTokenFound

        var errorDescription: String? {
            "No Slack token found. Check ~/.config/slack-status/token or SLACK_KIVETECH_TOKEN env var."
        }
    }

    /// Resolve token with priority: env var -> file
    static func resolve() throws -> String {
        // 1. Environment variable
        if let token = ProcessInfo.processInfo.environment["SLACK_KIVETECH_TOKEN"],
           !token.isEmpty {
            return token
        }

        // 2. Token file (matches existing Rust config)
        let tokenPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/slack-status/token")

        if let token = try? String(contentsOf: tokenPath, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !token.isEmpty {
            return token
        }

        throw TokenError.noTokenFound
    }
}
