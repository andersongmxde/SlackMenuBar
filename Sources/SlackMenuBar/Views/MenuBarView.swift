import SwiftUI

/// Main menubar popup content
struct MenuBarView: View {
    @EnvironmentObject var viewModel: OnlineUsersViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Online Users")
                    .font(.headline)
                Spacer()
                if viewModel.isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 16, height: 16)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            // Content: error, empty state, or user list
            if let error = viewModel.error {
                errorView(error)
            } else if viewModel.onlineUsers.isEmpty && !viewModel.isLoading {
                emptyView
            } else {
                userList
            }

            Divider()

            // Footer with actions
            footer
        }
        .frame(width: 280)
    }

    private var userList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.onlineUsers) { userPresence in
                    UserRowView(userPresence: userPresence)
                }
            }
        }
        .frame(maxHeight: 300)
    }

    private func errorView(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
            Text(message)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 20)
    }

    private var emptyView: some View {
        HStack {
            Image(systemName: "person.slash")
                .foregroundColor(.secondary)
            Text("No users online")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 20)
    }

    private var footer: some View {
        HStack {
            Button("Refresh") {
                Task { await viewModel.refresh() }
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(viewModel.isLoading)

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
