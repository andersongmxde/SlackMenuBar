import SwiftUI

/// Single user row showing online indicator, name, and email
struct UserRowView: View {
    let userPresence: UserPresence

    var body: some View {
        HStack(spacing: 8) {
            // Green online indicator
            Circle()
                .fill(Color.green)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(userPresence.displayName)
                    .font(.system(size: 13))
                    .lineLimit(1)

                if let email = userPresence.user.email {
                    Text(email)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
