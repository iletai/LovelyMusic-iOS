import MusicKit
import SwiftUI

/// Shown while the user hears 30-second previews. Offers Apple's own subscription sheet
/// so the user can listen to full songs; LovelyMusic never sells Apple Music content.
struct PreviewNoticeView: View {
    @Environment(MusicAccess.self) private var musicAccess
    @State private var isOfferPresented = false

    var body: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "waveform")
                .foregroundStyle(Theme.Colors.textSecondary)
            Text("30-second preview")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
            if musicAccess.canBecomeSubscriber {
                Button("Get Apple Music") {
                    isOfferPresented = true
                }
                .font(Theme.Typography.caption.weight(.semibold))
                .foregroundStyle(Theme.Colors.brandGradientStart)
                .accessibilityHint("Opens the Apple Music subscription offer")
            }
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.xs)
        .background(.ultraThinMaterial, in: Capsule())
        .musicSubscriptionOffer(isPresented: $isOfferPresented, options: .init(messageIdentifier: .playMusic))
        .accessibilityElement(children: .contain)
    }
}
