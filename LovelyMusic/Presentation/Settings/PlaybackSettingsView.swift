import SwiftUI

/// Sub-page combining Playback and Lyrics settings.
/// Accessed from the Settings hub via NavigationLink.
struct PlaybackSettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(PlayerViewModel.self) private var playerVM
    let sleepTimerIsActive: Bool
    let sleepTimerFormatted: String
    let canAccessLyrics: Bool
    let onCancelSleepTimer: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Theme.Spacing.xl) {
                SettingsGroup(
                    header: "Playback",
                    footer: "Persistent queue restores your queue across app launches. Without an Apple Music subscription, songs play as 30-second previews."
                ) {
                    SettingsRow(
                        icon: "moon.fill",
                        iconColor: .indigo,
                        title: "Sleep Timer"
                    ) {
                        CustomMenuPicker(
                            selection: $viewModel.sleepTimer,
                            options: SleepTimerOption.allCases,
                            label: { $0.displayName },
                            icon: nil
                        )
                    }

                    if sleepTimerIsActive {
                        HStack(spacing: Theme.Spacing.xs) {
                            Image(systemName: "moon.fill")
                                .foregroundStyle(Theme.Colors.brandGradientStart)
                                .font(.caption)
                            Text("Timer: \(sleepTimerFormatted)")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Colors.brandGradientStart)
                                .monospacedDigit()
                            Spacer()
                            Button("Cancel") {
                                onCancelSleepTimer()
                            }
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.error)
                        }
                        .padding(.horizontal, Theme.Spacing.lg)
                        .padding(.vertical, Theme.Spacing.sm)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    SettingsDivider()

                    SettingsRow(
                        icon: "list.bullet.rectangle.portrait.fill",
                        iconColor: .blue,
                        title: "Persistent Queue"
                    ) {
                        CustomToggle(isOn: $viewModel.persistentQueue)
                    }
                }
                .staggeredAppear(index: 0)

                SettingsGroup(
                    header: "Lyrics",
                    footer: "Synced lyrics scroll in real-time with playback. Lyrics come from the community LrcLib service and are a LovelyMusic Premium feature."
                ) {
                    SettingsRow(
                        icon: "quote.bubble.fill",
                        iconColor: Theme.Colors.brandGradientEnd,
                        title: "Auto-Show Lyrics"
                    ) {
                        lockedControl {
                            CustomToggle(isOn: $viewModel.showLyricsAutomatically)
                        }
                    }

                    SettingsDivider()

                    SettingsRow(
                        icon: "textformat.size",
                        iconColor: .purple,
                        title: "Lyrics Font Size"
                    ) {
                        lockedControl {
                            CustomMenuPicker(
                                selection: $viewModel.lyricsFontSize,
                                options: LyricsFontSize.allCases,
                                label: { $0.displayName },
                                icon: nil
                            )
                        }
                    }

                    SettingsDivider()

                    SettingsRow(
                        icon: "character.bubble.fill",
                        iconColor: .indigo,
                        title: "Show Translation"
                    ) {
                        lockedControl {
                            CustomToggle(isOn: $viewModel.showLyricsTranslation)
                        }
                    }
                }
                .staggeredAppear(index: 1)
            }
            .padding(.vertical, Theme.Spacing.lg)
        }
        .background(Theme.Colors.backgroundPrimary)
        .dockSafeBottom()
        .navigationTitle("Playback & Lyrics")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                CustomBackButton(style: .plain)
            }
        }
        .animation(Theme.AnimationPresets.gentle, value: viewModel.sleepTimer)
        .animation(Theme.AnimationPresets.gentle, value: viewModel.persistentQueue)
        .onAppear { playerVM.isDockHidden = true }
        .onDisappear { playerVM.isDockHidden = false }
    }

    /// Shows a Premium badge and disables the control for non-subscribers.
    private func lockedControl<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            if !canAccessLyrics {
                PremiumBadgeView()
            }
            content()
                .disabled(!canAccessLyrics)
        }
    }
}
