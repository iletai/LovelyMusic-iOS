import SwiftUI

/// Sub-page for the app language.
/// Accessed from the Settings hub via NavigationLink.
struct LanguageSettingsView: View {
    @Environment(LocalizationManager.self) private var localizationManager
    @Environment(PlayerViewModel.self) private var playerVM

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Theme.Spacing.xl) {
                // MARK: - App Language
                SettingsGroup(header: "App Language") {
                    ForEach(LocalizationManager.Language.allCases) { lang in
                        let isSelected = localizationManager.currentLanguage == lang

                        Button {
                            withAnimation(Theme.AnimationPresets.bouncy) {
                                localizationManager.currentLanguage = lang
                            }
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        } label: {
                            HStack(spacing: Theme.Spacing.md) {
                                Text(lang.flag)
                                    .font(.title3)
                                    .frame(width: 28)

                                Text(lang.displayName)
                                    .font(Theme.Typography.body)
                                    .foregroundStyle(
                                        isSelected
                                        ? Theme.Colors.brandGradientStart
                                        : Theme.Colors.textPrimary
                                    )

                                Spacer()

                                ZStack {
                                    Circle()
                                        .stroke(
                                            isSelected
                                            ? Theme.Colors.brandGradientStart
                                            : Theme.Colors.textTertiary.opacity(0.4),
                                            lineWidth: 1.5
                                        )
                                        .frame(width: 20, height: 20)
                                    if isSelected {
                                        Circle()
                                            .fill(Theme.Colors.brandGradient)
                                            .frame(width: 12, height: 12)
                                            .transition(.scale.combined(with: .opacity))
                                    }
                                }
                                .animation(Theme.AnimationPresets.smooth, value: isSelected)
                            }
                            .padding(.horizontal, Theme.Spacing.lg)
                            .padding(.vertical, Theme.Spacing.sm + 2)
                            .background(
                                isSelected
                                ? AnyShapeStyle(Theme.Colors.brandGradientStart.opacity(0.08))
                                : AnyShapeStyle(.clear)
                            )
                        }
                        .buttonStyle(.plain)

                        if lang != LocalizationManager.Language.allCases.last {
                            SettingsDivider()
                        }
                    }
                }
                .staggeredAppear(index: 0)

            }
            .padding(.vertical, Theme.Spacing.lg)
        }
        .background(Theme.Colors.backgroundPrimary)
        .dockSafeBottom()
        .navigationTitle("Language")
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
}
