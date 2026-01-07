import Foundation

/// Slack API client with rate limit handling
actor SlackAPIClient {
    private let token: String
    private let session: URLSession
    private let baseURL = "https://slack.com/api"

    // Rate limiting: track last request time
    private var lastRequestTime: Date = .distantPast
    private let minRequestInterval: TimeInterval = 0.1  // 100ms between requests

    init(token: String) {
        self.token = token
        self.session = URLSession.shared
    }

    // MARK: - API Response Types

    struct UsersListResponse: Codable {
        let ok: Bool
        let members: [SlackUser]?
        let error: String?
        let responseMetadata: ResponseMetadata?

        enum CodingKeys: String, CodingKey {
            case ok, members, error
            case responseMetadata = "response_metadata"
        }
    }

    struct ResponseMetadata: Codable {
        let nextCursor: String?

        enum CodingKeys: String, CodingKey {
            case nextCursor = "next_cursor"
        }
    }

    struct SlackUser: Codable {
        let id: String
        let name: String
        let realName: String?
        let deleted: Bool
        let isBot: Bool
        let profile: Profile?

        enum CodingKeys: String, CodingKey {
            case id, name, deleted, profile
            case realName = "real_name"
            case isBot = "is_bot"
        }

        struct Profile: Codable {
            let email: String?
        }
    }

    struct PresenceResponse: Codable {
        let ok: Bool
        let presence: String?
        let error: String?
    }

    // MARK: - API Methods

    /// List all non-bot, non-deleted users in the workspace
    func listUsers(limit: Int = 200) async throws -> [SlackUser] {
        var allUsers: [SlackUser] = []
        var cursor: String? = nil

        repeat {
            var components = URLComponents(string: "\(baseURL)/users.list")!
            components.queryItems = [URLQueryItem(name: "limit", value: String(limit))]
            if let c = cursor, !c.isEmpty {
                components.queryItems?.append(URLQueryItem(name: "cursor", value: c))
            }

            let response: UsersListResponse = try await request(components.url!)
            guard response.ok else {
                throw APIError.apiError(response.error ?? "Unknown error")
            }

            // Filter out bots and deleted users
            let filtered = (response.members ?? []).filter { !$0.deleted && !$0.isBot }
            allUsers.append(contentsOf: filtered)

            cursor = response.responseMetadata?.nextCursor
        } while cursor != nil && !cursor!.isEmpty

        return allUsers
    }

    /// Get presence status for a specific user
    func getPresence(userId: String) async throws -> PresenceStatus {
        await throttle()

        var components = URLComponents(string: "\(baseURL)/users.getPresence")!
        components.queryItems = [URLQueryItem(name: "user", value: userId)]

        let response: PresenceResponse = try await request(components.url!)
        guard response.ok else {
            throw APIError.apiError(response.error ?? "Unknown error")
        }

        return PresenceStatus(rawValue: response.presence ?? "unknown") ?? .unknown
    }

    // MARK: - Private Helpers

    /// Throttle requests to avoid rate limits
    private func throttle() async {
        let elapsed = Date().timeIntervalSince(lastRequestTime)
        if elapsed < minRequestInterval {
            let delay = minRequestInterval - elapsed
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
        lastRequestTime = Date()
    }

    /// Make authenticated request
    private func request<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)

        // Check for rate limiting
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
            let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After")
                .flatMap(Double.init) ?? 5.0
            throw APIError.rateLimited(retryAfter: retryAfter)
        }

        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: - Errors

    enum APIError: LocalizedError {
        case apiError(String)
        case rateLimited(retryAfter: TimeInterval)

        var errorDescription: String? {
            switch self {
            case .apiError(let message):
                return "Slack API error: \(message)"
            case .rateLimited(let retry):
                return "Rate limited. Retry after \(Int(retry))s"
            }
        }
    }
}
