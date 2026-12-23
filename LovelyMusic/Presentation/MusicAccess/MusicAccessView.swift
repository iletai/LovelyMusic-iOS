import MusicKit
import SwiftUI

/// Explains what Apple Music access is used for before the system prompt appears,
/// and tells the user how to recover when access was denied.
struct MusicAccessView: View {
    @Environment(MusicAccess.self) private var musicAccess
    @Environment(\.openURL) private var openURL
    @State private var isRequesting = false

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            Spacer()

            Image(systemName: iconName)
                .font(.system(size: 64))
                .foregroundStyle(Theme.Colors.brandGradientStart)
                .accessibilityHidden(true)

            VStack(spacing: Theme.Spacing.md) {
                Text(title)
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            actionButton
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.backgroundPrimary)
    }

    private var isBlocked: Bool {
        musicAccess.status == .denied || musicAccess.status == .restricted
    }

    private var iconName: String {
        isBlocked ? "lock.fill" : "music.note.house.fill"
    }

    private var title: LocalizedStringKey {
        switch musicAccess.status {
        case .denied: return "Apple Music access is off"
        case .restricted: return "Apple Music is restricted"
        default: return "LovelyMusic plays Apple Music"
        }
    }

    private var message: LocalizedStringKey {
        switch musicAccess.status {
        case .denied:
            return "Turn on Media & Apple Music for LovelyMusic in Settings to browse and play music."
        case .restricted:
            return "Apple Music access is restricted on this device, so LovelyMusic can't load music."
        default:
            return "Next, iOS asks for access to your Apple Music account. Full songs need an Apple Music subscription; without one you can hear 30-second previews."
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if musicAccess.status == .denied {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                buttonLabel("Open Settings")
            }
        } else if musicAccess.status == .notDetermined {
            Button {
                isRequesting = true
                Task {
                    await musicAccess.requestAuthorization()
                    isRequesting = false
                }
            } label: {
                buttonLabel("Continue")
            }
            .disabled(isRequesting)
        }
    }

    private func buttonLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(Theme.Typography.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Spacing.lg)
            .background(Theme.Colors.brandGradientStart)
            .clipShape(.rect(cornerRadius: Theme.CornerRadius.large))
    }
}
