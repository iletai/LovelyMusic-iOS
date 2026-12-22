import SwiftUI

struct HomeView: View {
    let viewModel: HomeViewModel
    @State private var settingsIconTapped = 0
    /// Drives a once-per-minute re-evaluation of `lastUpdatedLabel` so the
    /// "Updated …" subtitle stays accurate without re-rendering the rest of
    /// the feed (polish-B5).
    @State private var minuteTick: Int = 0
    @Environment(PlayerViewModel.self) private var playerVM
    @Environment(PremiumManager.self) private var premiumManager
    /// Pause the freshness timer when Home is not the visible tab. ContentView
    /// keeps Home mounted (opacity-based tab switch) so `.onAppear` /
    /// `.onDisappear` will not fire on tab changes — `isTabActive` is the
    /// authoritative signal.
    @Environment(\.isTabActive) private var isTabActive
    @Environment(\.scenePhase) private var scenePhase
    @State private var showPaywall = false
    @State private var homeScrollPosition = ScrollPosition(idType: String.self)

    init(viewModel: HomeViewModel) {
        self.viewModel = viewModel
    }

    private var greetingText: LocalizedStringKey {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good Morning"
        case 12..<17: return "Good Afternoon"
        case 17..<22: return "Good Evening"
        default: return "Good Night"
        }
    }

    /// Localised "Updated just now" / "Updated 5 min ago" subtitle.
    /// Re-evaluated every minute via `minuteTick` (polish-B5).
    private var lastUpdatedLabel: String? {
        guard let date = viewModel.lastSuccessfulRefreshAt else { return nil }
        // Touch tick so the computed property invalidates with the timer.
        _ = minuteTick
        let interval = Date().timeIntervalSince(date)
        if interval < 60 {
            return String(localized: "Updated just now")
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        formatter.dateTimeStyle = .numeric
        let relative = formatter.localizedString(for: date, relativeTo: Date())
        return String(localized: "Updated \(relative)")
    }

    var body: some View {
        // MARK: SafeArea — inherits dock inset from ContentView (no per-view padding required).
        ScrollView {
            // Round 2: top-level section gap promoted to xxl (32pt) for shelf rhythm.
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                if viewModel.isLoading && viewModel.sections.isEmpty {
                    ForEach(0..<3, id: \.self) { _ in
                        sectionPlaceholder
                    }
                } else if let error = viewModel.error, viewModel.sections.isEmpty {
                    ErrorStateView(error) {
                        Task { viewModel.refresh() }
                    }
                } else {
                    // polish-B5: subtle freshness subtitle near the chip cloud.
                    if let updated = lastUpdatedLabel {
                        Text(updated)
                            .font(Theme.Typography.caption2)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .padding(.horizontal, Theme.Spacing.lg)
                            .accessibilityLabel(updated)
                    }

                    // Premium chip for free users — brand purple in Round 2 (gold is paywall-only).
                    if !premiumManager.isPremium {
                        Button {
                            showPaywall = true
                        } label: {
                            HStack(spacing: Theme.Spacing.xxs) {
                                Image(systemName: "crown.fill")
                                    .font(Theme.Typography.caption3)
                                    .symbolEffect(.breathe, isActive: true)
                                Text("Go Premium")
                                    .font(Theme.Typography.caption)
                                    .fontWeight(.semibold)
                            }
                            .foregroundStyle(Theme.Colors.brandGradientStart)
                            .padding(.horizontal, Theme.Spacing.md)
                            .padding(.vertical, Theme.Spacing.xs)
                            .background(
                                Capsule()
                                    .fill(Theme.Colors.brandGradientStart.opacity(0.10))
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                Theme.Colors.brandGradientStart.opacity(0.30),
                                                lineWidth: 1
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, Theme.Spacing.lg)
                        .accessibilityIdentifier("go_premium")
                        .fullScreenCover(isPresented: $showPaywall) {
                            PaywallView()
                        }
                    }

                    // Quick-Play Grid (Spotify-style 2×3 recently played)
                    if viewModel.recentlyPlayed.count >= 4 {
                        quickPlayGrid
                    }

                    // Continue Listening — compact card, only when not currently playing
                    if !viewModel.recentlyPlayed.isEmpty
                        && !viewModel.continueListeningDismissed
                        && playerVM.currentSong == nil
                    {
                        continueListeningSection
                    }

                    ForEach(Array(viewModel.sections.enumerated()), id: \.element.id) {
                        index, section in
                        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                            // Section header with modern tracking
                            HStack(alignment: .firstTextBaseline) {
                                Text(section.title)
                                    .font(Theme.Typography.title3)
                                    .fontWeight(.semibold)
                                    .tracking(0.3)
                                    .foregroundStyle(Theme.Colors.textPrimary)

                                Spacer()

                                if section.items.count > 4 {
                                    NavigationLink(value: Route.homeSection(section)) {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 16, weight: .regular))
                                            .foregroundStyle(Theme.Colors.textSecondary)
                                            .frame(width: 44, height: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("See all \(section.title)")
                                }
                            }
                            .padding(.horizontal, Theme.Spacing.lg)

                            if section.isSongSection {
                                songGridSection(section)
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: Theme.Spacing.md) {
                                        ForEach(section.items) { item in
                                            musicSectionItemView(item)
                                                .scrollTransition { content, phase in
                                                    content
                                                        .opacity(phase.isIdentity ? 1 : 0.3)
                                                        .scaleEffect(phase.isIdentity ? 1 : 0.95)
                                                }
                                        }
                                    }
                                    .padding(.horizontal, Theme.Spacing.lg)
                                }
                            }
                        }
                        // Rhythm variation: tighter between carousel sections, more air before pivots
                        .padding(.top, index == 0 ? 0 : (section.isSongSection ? Theme.Spacing.sm : Theme.Spacing.xs))

                    }
                }
            }
            .padding(.vertical, Theme.Spacing.lg)
        }
        .scrollPosition($homeScrollPosition)
        .dockHidingOnScroll()
        .dockSafeBottom()
        .background(Theme.Colors.backgroundPrimary.ignoresSafeArea())
        .refreshable {
            viewModel.refresh()
        }
        .task {
            viewModel.loadHome()
        }
        // polish-B5 + reviewer-codex M1: re-render the "Updated …" label every
        // minute, but only while Home is the active tab AND the app is in the
        // foreground. The `.task(id:)` is cancelled and restarted whenever
        // either condition changes, so the timer never ticks off-screen or in
        // background. On re-entry we bump `minuteTick` once immediately so the
        // relative timestamp recomputes without waiting up to 60s.
        .task(id: TimerGate(isTabActive: isTabActive, isAppActive: scenePhase == .active)) {
            guard isTabActive, scenePhase == .active else { return }
            minuteTick &+= 1
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if Task.isCancelled { return }
                minuteTick &+= 1
            }
        }
        .navigationTitle(greetingText)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "gearshape")
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .symbolEffect(.bounce, value: settingsIconTapped)
                }
                .accessibilityLabel("Settings")
                .simultaneousGesture(TapGesture().onEnded { settingsIconTapped += 1 })
            }
        }
    }

    // MARK: - Continue Listening (Compact Card)

    @ViewBuilder
    private var continueListeningSection: some View {
        if let lastSong = viewModel.recentlyPlayed.first {
            GlassmorphicCard {
                HStack(spacing: Theme.Spacing.md) {
                    // Thumbnail
                    AsyncThumbnail(
                        url: lastSong.thumbnailURL,
                        size: 48,
                        cornerRadius: Theme.CornerRadius.small
                    )

                    // Song info
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxxs) {
                        Text("Continue Listening")
                            .font(Theme.Typography.captionSecondary)
                            .foregroundStyle(Theme.Colors.textTertiary)
                        Text(lastSong.title)
                            .font(Theme.Typography.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(1)
                        Text(lastSong.artistName)
                            .font(Theme.Typography.captionSecondary)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    // Play button
                    Button {
                        playerVM.play(song: lastSong)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.title3)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Theme.Colors.brandGradient)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.bouncy)
                    .accessibilityLabel("Play \(lastSong.title)")

                    // Dismiss button
                    Button {
                        withAnimation(Theme.AnimationPresets.smooth) {
                            viewModel.dismissContinueListening()
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss continue listening")
                }
                .padding(Theme.Spacing.md)
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .accessibilityIdentifier("continue_listening_card")
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.95)),
                    removal: .opacity.combined(with: .move(edge: .top))
                ))
        }
    }

    // MARK: - Quick-Play Grid (Spotify-style 2×3)

    private let quickPlayColumns = [
        GridItem(.flexible(), spacing: Theme.Spacing.sm),
        GridItem(.flexible(), spacing: Theme.Spacing.sm)
    ]

    private var quickPlayGrid: some View {
        LazyVGrid(columns: quickPlayColumns, spacing: Theme.Spacing.sm) {
            ForEach(Array(viewModel.recentlyPlayed.prefix(6).enumerated()), id: \.element.id) { index, song in
                Button {
                    playerVM.play(song: song)
                } label: {
                    HStack(spacing: Theme.Spacing.sm) {
                        AsyncThumbnail(
                            url: song.thumbnailURL,
                            size: 44,
                            cornerRadius: Theme.CornerRadius.small
                        )

                        Text(song.title)
                            .font(Theme.Typography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 52)
                    .padding(.trailing, Theme.Spacing.sm)
                    .background(Theme.Colors.surfaceCard)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.CornerRadius.small))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.CornerRadius.small)
                            .stroke(Theme.Colors.divider, lineWidth: 0.5)
                    )
                }
                .buttonStyle(.bouncy)
                .staggeredAppear(index: index)
                .accessibilityLabel("\(song.title) by \(song.artistName)")
                .accessibilityHint("Double tap to play")
            }
        }
        .padding(.horizontal, Theme.Spacing.lg)
    }

    // MARK: - Song Grid Section (Quick Picks style)

    private let songGridRowHeight: CGFloat = 56
    private let songGridItemWidth: CGFloat = 260

    private func songGridSection(_ section: MusicSection) -> some View {
        let songs = section.items.compactMap { item -> Song? in
            if case .song(let song) = item { return song }
            return nil
        }
        let rowCount = min(4, songs.count)
        let rows = Array(
            repeating: GridItem(.fixed(songGridRowHeight), spacing: Theme.Spacing.sm),
            count: rowCount
        )

        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: rows, spacing: Theme.Spacing.md) {
                ForEach(songs) { song in
                    songGridItem(song)
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
        }
    }

    private func songGridItem(_ song: Song) -> some View {
        Button {
            playerVM.play(song: song)
        } label: {
            HStack(spacing: Theme.Spacing.md) {
                AsyncThumbnail(
                    url: song.thumbnailURL,
                    size: 48,
                    cornerRadius: Theme.CornerRadius.small
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title)
                        .font(Theme.Typography.body)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    Text(song.artistName)
                        .font(Theme.Typography.captionSecondary)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .frame(width: songGridItemWidth)
            .padding(.vertical, Theme.Spacing.xxs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(song.title) by \(song.artistName)")
        .accessibilityHint("Double tap to play")
    }

    @ViewBuilder
    private func musicSectionItemView(_ item: MusicSectionItem) -> some View {
        switch item {
        case .song(let song):
            Button {
                playerVM.play(song: song)
            } label: {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    AsyncThumbnail(
                        url: song.thumbnailURL,
                        size: 150,
                        cornerRadius: Theme.CornerRadius.medium
                    )
                    Text(song.title)
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(2)
                    Text(song.artistName)
                        .font(Theme.Typography.captionSecondary)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                .frame(width: 150)
            }
            .buttonStyle(.bouncy)
            .accessibilityLabel("\(song.title) by \(song.artistName)")

        case .album(let album):
            NavigationLink(value: Route.album(browseId: album.id)) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    AsyncThumbnail(
                        url: album.thumbnailURL,
                        size: 150,
                        cornerRadius: Theme.CornerRadius.medium
                    )
                    Text(album.title)
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(2)
                    Text(album.artistName)
                        .font(Theme.Typography.captionSecondary)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                }
                .frame(width: 150)
            }
            .buttonStyle(.bouncy)
            .accessibilityLabel("Album: \(album.title) by \(album.artistName)")

        case .artist(let artist):
            NavigationLink(value: Route.artist(browseId: artist.id)) {
                VStack(spacing: Theme.Spacing.xs) {
                    AsyncThumbnail(
                        url: artist.thumbnailURL,
                        size: 100,
                        cornerRadius: Theme.CornerRadius.full
                    )
                    .overlay(
                        Circle()
                            .stroke(Theme.Colors.divider, lineWidth: 0.5)
                    )
                    Text(artist.name)
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                }
                .frame(width: 100)
            }
            .buttonStyle(.bouncy)
            .accessibilityLabel("Artist: \(artist.name)")

        case .playlist(let playlist):
            NavigationLink(value: Route.playlist(playlistId: playlist.id)) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    AsyncThumbnail(
                        url: playlist.thumbnailURL,
                        size: 150,
                        cornerRadius: Theme.CornerRadius.medium
                    )
                    Text(playlist.title)
                        .font(Theme.Typography.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(2)
                }
                .frame(width: 150)
            }
            .buttonStyle(.bouncy)
            .accessibilityLabel("Playlist: \(playlist.title)")

        }
    }

    private var sectionPlaceholder: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            ShimmerView(width: 120, height: 20)
                .padding(.horizontal, Theme.Spacing.lg)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Spacing.md) {
                    ForEach(0..<4, id: \.self) { _ in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            ShimmerView(
                                width: 150,
                                height: 150,
                                cornerRadius: Theme.CornerRadius.medium
                            )
                            ShimmerView(width: 110, height: 12)
                            ShimmerView(width: 80, height: 10)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.lg)
            }
        }
    }
}

/// Identity for the freshness-label tick `.task(id:)`. Restarts the timer
/// whenever either signal changes; equality drives SwiftUI's task lifecycle.
private struct TimerGate: Equatable {
    let isTabActive: Bool
    let isAppActive: Bool
}
