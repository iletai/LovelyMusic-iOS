import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PlayerViewModel.self) private var playerVM

    private let appVersion: String = {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }()

    private let buildNumber: String = {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }()

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xxl) {
                // App icon + name
                VStack(spacing: Theme.Spacing.md) {
                    Image(systemName: "music.note.house.fill")
                        .font(Theme.Typography.display)
                        .foregroundStyle(Theme.Colors.brandGradient)
                        .shadow(
                            color: Theme.Colors.brandGradientStart.opacity(0.3), radius: 16, y: 8)

                    Text("LovelyMusic")
                        .font(Theme.Typography.largeTitle)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.Colors.textPrimary)

                    Text("Version \(appVersion) (\(buildNumber))")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                .padding(.top, Theme.Spacing.xxxl)

                // Description
                Text("A beautiful, privacy-focused music streaming experience.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Spacing.xl)

                // Links
                VStack(spacing: 0) {
                    linkRow(
                        icon: "shield.checkerboard",
                        iconColor: .blue,
                        title: "Privacy Policy",
                        url: "https://www.iletai.dev/apps/lovelymusic/privacy"
                    )

                    Rectangle().fill(Theme.Colors.divider).frame(height: 0.5)
                        .padding(.leading, 58)

                    linkRow(
                        icon: "doc.text.fill",
                        iconColor: .purple,
                        title: "Terms of Use",
                        url: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
                    )

                    Rectangle().fill(Theme.Colors.divider).frame(height: 0.5)
                        .padding(.leading, 58)

                    linkRow(
                        icon: "envelope.fill",
                        iconColor: Theme.Colors.brandGradientEnd,
                        title: "Contact Developer",
                        url: "mailto:lequangtrongtai@gmail.com"
                    )
                }
                .background(Theme.Colors.surfaceCard)
                .clipShape(RoundedRectangle(cornerRadius: Theme.CornerRadius.large))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.CornerRadius.large)
                        .stroke(Theme.Colors.divider, lineWidth: Theme.SizeTokens.dividerThick)
                )
                .shadow(
                    color: Theme.Shadows.small.color,
                    radius: Theme.Shadows.small.radius,
                    x: Theme.Shadows.small.x,
                    y: Theme.Shadows.small.y
                )
                .padding(.horizontal, Theme.Spacing.lg)

                // Apple Music Notice
                VStack(spacing: 0) {
                    appleMusicNoticeHeader

                    Rectangle().fill(Theme.Colors.divider).frame(height: 0.5)
                        .padding(.leading, 58)

                    linkRow(
                        icon: "doc.text.fill",
                        iconColor: .pink,
                        title: "Apple Media Services Terms",
                        url: "https://www.apple.com/legal/internet-services/itunes/"
                    )

                    Rectangle().fill(Theme.Colors.divider).frame(height: 0.5)
                        .padding(.leading, 58)

                    linkRow(
                        icon: "lock.shield.fill",
                        iconColor: .green,
                        title: "Apple Privacy Policy",
                        url: "https://www.apple.com/legal/privacy/"
                    )
                }
                .background(Theme.Colors.surfaceCard)
                .clipShape(RoundedRectangle(cornerRadius: Theme.CornerRadius.large))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.CornerRadius.large)
                        .stroke(Theme.Colors.divider, lineWidth: Theme.SizeTokens.dividerThick)
                )
                .shadow(
                    color: Theme.Shadows.small.color,
                    radius: Theme.Shadows.small.radius,
                    x: Theme.Shadows.small.x,
                    y: Theme.Shadows.small.y
                )
                .padding(.horizontal, Theme.Spacing.lg)

                // Lyrics credit
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text("Lyrics")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .textCase(.uppercase)
                        .tracking(0.5)
                        .padding(.horizontal, Theme.Spacing.lg)

                    VStack(alignment: .leading, spacing: 0) {
                        Text("Synced lyrics are provided by the community LrcLib service.")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(Theme.Spacing.lg)

                        Rectangle().fill(Theme.Colors.divider).frame(height: 0.5)
                            .padding(.leading, 58)

                        linkRow(
                            icon: "text.quote",
                            iconColor: Theme.Colors.brandGradientStart,
                            title: "lrclib.net",
                            url: "https://lrclib.net"
                        )
                    }
                    .background(Theme.Colors.surfaceCard)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.CornerRadius.large))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.CornerRadius.large)
                            .stroke(Theme.Colors.divider, lineWidth: Theme.SizeTokens.dividerThick)
                    )
                    .padding(.horizontal, Theme.Spacing.lg)
                }
                .padding(.top, Theme.Spacing.md)

                // Credits
                VStack(spacing: Theme.Spacing.sm) {
                    Text("Made with ❤️ by iletai")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Colors.textSecondary)

                    Text("© 2025 LovelyMusic. All rights reserved.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
                .padding(.top, Theme.Spacing.lg)
            }
            .padding(.bottom, Theme.Spacing.xxxl)
        }
        .background(Theme.Colors.backgroundPrimary)
        .dockSafeBottom()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CustomBackButton(style: .plain)
            }
        }
        .onAppear {
            playerVM.isDockHidden = true
        }
        .onDisappear {
            playerVM.isDockHidden = false
        }
    }

    private func linkRow(
        icon: String,
        iconColor: Color = Theme.Colors.brandGradientStart,
        title: LocalizedStringKey,
        url: String
    ) -> some View {
        Button {
            if let link = URL(string: url) {
                UIApplication.shared.open(link)
            }
        } label: {
            HStack(spacing: Theme.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.CornerRadius.small, style: .continuous)
                        .fill(iconColor.opacity(0.12))
                        .frame(width: 32, height: 32)
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(iconColor)
                }

                Text(title)
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, Theme.Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    var appleMusicNoticeHeader: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.CornerRadius.small, style: .continuous)
                        .fill(Theme.Colors.brandGradientStart.opacity(0.12))
                        .frame(width: 32, height: 32)
                    Image(systemName: "music.note.tv.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.Colors.brandGradientStart)
                }

                Text("Apple Music")
                    .font(Theme.Typography.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.Colors.textPrimary)

                Spacer()
            }

            Text(
                "Music, artwork and previews come from Apple Music through MusicKit. Playing full songs requires an Apple Music subscription. Apple Music is a trademark of Apple Inc."
            )
            .font(Theme.Typography.caption)
            .foregroundStyle(Theme.Colors.textTertiary)
            .padding(.leading, 44)
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.vertical, Theme.Spacing.md)
    }
}
