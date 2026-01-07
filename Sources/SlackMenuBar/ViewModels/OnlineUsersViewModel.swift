import Foundation
import SwiftUI

/// Main view model managing online users state and refresh logic
@MainActor
final class OnlineUsersViewModel: ObservableObject {
    @Published var onlineUsers: [UserPresence] = []
    @Published var isLoading = false
    @Published var error: String?

    var onlineCount: Int { onlineUsers.count }

    private var refreshTask: Task<Void, Never>?
    private var apiClient: SlackAPIClient?
    private let db = DatabaseService.shared
    private let workspace = "kivetech"
    private let maxOnlineUsers = 10
    private let refreshInterval: TimeInterval = 45

    init() {
        setupAPIClient()
        startAutoRefresh()
    }

    private func setupAPIClient() {
        do {
            let token = try TokenResolver.resolve()
            apiClient = SlackAPIClient(token: token)
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Manual refresh trigger
    func refresh() async {
        guard let client = apiClient else {
            error = "No API client configured"
            return
        }

        isLoading = true
        error = nil

        do {
            // Step 1: Get users (from cache or API)
            var users: [User]

            if await db.isCacheValid(workspace: workspace) {
                users = try await db.fetchUsers(workspace: workspace)
            } else {
                // Fetch from Slack API
                let slackUsers = try await client.listUsers()
                let now = ISO8601DateFormatter().string(from: Date())

                users = slackUsers.map { su in
                    User(
                        workspace: workspace,
                        userId: su.id,
                        email: su.profile?.email,
                        name: su.realName ?? su.name,
                        username: su.name,
                        cachedAt: now
                    )
                }

                // Cache for next time
                try await db.cacheUsers(users, workspace: workspace)
            }

            // Step 2: Check presence until we have 10 online
            var online: [UserPresence] = []

            // Shuffle to vary which users we check first
            for user in users.shuffled() {
                guard online.count < maxOnlineUsers else { break }

                do {
                    let presence = try await client.getPresence(userId: user.userId)
                    if presence.isOnline {
                        online.append(UserPresence(user: user, presence: presence))
                    }
                } catch SlackAPIClient.APIError.rateLimited(let retry) {
                    // Wait and continue
                    try? await Task.sleep(nanoseconds: UInt64(retry * 1_000_000_000))
                } catch {
                    // Skip this user on error, continue checking others
                    continue
                }
            }

            // Sort by name for consistent display
            onlineUsers = online.sorted { $0.displayName < $1.displayName }

        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    private func startAutoRefresh() {
        refreshTask = Task {
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(nanoseconds: UInt64(refreshInterval * 1_000_000_000))
            }
        }
    }

    deinit {
        refreshTask?.cancel()
    }
}
