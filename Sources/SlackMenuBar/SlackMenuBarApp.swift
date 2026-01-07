import SwiftUI

@main
struct SlackMenuBarApp: App {
    @StateObject private var viewModel = OnlineUsersViewModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(viewModel)
        } label: {
            HStack(spacing: 2) {
                Image(systemName: "person.2.fill")
                Text("\(viewModel.onlineCount)")
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }
}
