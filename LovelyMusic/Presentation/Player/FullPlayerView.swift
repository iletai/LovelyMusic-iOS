import SwiftUI
import os

struct FullPlayerView: View {
    @Environment(PlayerViewModel.self) private var playerVM
    @Environment(PremiumManager.self) private var premiumManager
    @Environment(SleepTimerManager.self) private var sleepTimerManager
    @Environment(DIContainer.self) private var container
    @Environment(\.dismiss) private var dismiss
    @State private var dragOffset: CGFloat = 0
    @State private var showAddToPlaylist = false
    var body: some View {
        playerContent
            .environment(\.colorScheme, .dark)
            .sensoryFeedback(.impact(weight: .medium), trigger: playerVM.isPlaying)
            .sensoryFeedback(.selection, trigger: playerVM.currentSong?.id)
            .sensoryFeedback(.impact(weight: .light), trigger: playerVM.shuffleEnabled)
            .sensoryFeedback(.impact(weight: .light), trigger: playerVM.repeatMode)
    }

    private var playerContent: some View {
        GeometryReader { geo in
            ZStack {
                // Dynamic gradient background
                if let thumbnail = playerVM.currentSong?.thumbnailURL {
                    AsyncImage(url: URL(string: thumbnail)) { image in
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .blur(radius: 30)
                            .overlay(Theme.Colors.overlayHeavy)
                    } placeholder: {
                        ShimmerView(cornerRadius: 0)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .overlay(Theme.Colors.overlayHeavy)
                    }
                    .ignoresSafeArea()
                } else {
                    LinearGradient(
                        colors: [
                            Theme.Colors.playerGradientTop, Theme.Colors.playerGradientBottom,
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }

                VStack(spacing: Theme.Spacing.xl) {
                    // Drag handle + top controls
                    VStack(spacing: Theme.Spacing.md) {
                        Capsule()
                            .fill(Color.white.opacity(0.3))
                            .frame(width: 40, height: 5)
                            .padding(.top, Theme.Spacing.sm)

                        HStack {
                            Button {
                                dismiss()
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(Theme.Colors.textPrimary)
                                    .frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Close player")
                            .accessibilityHint("Double tap to minimize to mini player")
                            Spacer()
                            Menu {
                                if let song = playerVM.currentSong {
                                    if let url = song.link {
                                        ShareLink(
                                            item: url,
                                            subject: Text(song.title),
                                            message: Text("🎵 \(song.title) - \(song.artistName)")
                                        ) {
                                            Label("Share", systemImage: "square.and.arrow.up")
                                        }
                                    }
                                }
                                Button("Add to Playlist", systemImage: "plus") {
                                    showAddToPlaylist = true
                                }
                                Button("View Artist", systemImage: "person") {
                                    if let artistId = playerVM.currentSong?.artistId {
                                        dismiss()
                                        Task {
                                            try? await Task.sleep(for: .milliseconds(500))
                                            NotificationCenter.default.post(
                                                name: .navigateToArtist,
                                                object: nil,
                                                userInfo: ["browseId": artistId]
                                            )
                                        }
                                    }
                                }
                                .disabled(playerVM.currentSong?.artistId == nil)
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.title3)
                                    .foregroundStyle(Theme.Colors.textPrimary)
                                    .frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("More options")
                        }
                        .padding(.horizontal, Theme.Spacing.sm)
                    }
                    .padding(.top, Theme.Spacing.md)

                    // Content slot: lyrics / vinyl disc share the same flexible space
                    Group {
                        if playerVM.isLyricsVisible {
                            inlineLyricsView(geo: geo)
                                .transition(.opacity.combined(with: .scale(scale: 0.95)))
                        } else {
                            VStack {
                                Spacer()

                                VinylDiscView(
                                    thumbnailURL: playerVM.currentSong?.thumbnailURL,
                                    size: geo.size.width * 0.85,
                                    isPlaying: playerVM.isPlaying,
                                    dominantColor: playerVM.dominantColor
                                )

                                Spacer()
                            }
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .animation(Theme.AnimationPresets.smooth, value: playerVM.isLyricsVisible)

                    // Song info
                    HStack {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(playerVM.currentSong?.title ?? String(localized: "Not Playing"))
                                .font(Theme.Typography.title2)
                                .foregroundStyle(Theme.Colors.textPrimary)
                                .lineLimit(1)
                                .contentTransition(.interpolate)
                            Text(playerVM.currentSong?.artistName ?? "")
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Colors.textSecondary)
                                .lineLimit(1)
                                .contentTransition(.interpolate)
                        }
                        Spacer()
                        if let song = playerVM.currentSong {
                            FavoriteButton(isFavorite: playerVM.isCurrentSongFavorite) {
                                Task { await playerVM.toggleFavorite(song: song) }
                            }
                        }
                        if sleepTimerManager.isActive {
                            HStack(spacing: 4) {
                                Image(systemName: "moon.fill")
                                    .font(.caption2)
                                if sleepTimerManager.selectedOption != .endOfTrack {
                                    Text(sleepTimerManager.formattedRemaining)
                                        .font(.caption2)
                                        .monospacedDigit()
                                }
                            }
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .transition(.opacity)
                        }
                    }
                    .animation(.easeOut(duration: 0.15), value: playerVM.currentSong?.id)
                    .animation(Theme.AnimationPresets.gentle, value: sleepTimerManager.isActive)
                    .padding(.horizontal, Theme.Spacing.xl)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        playerVM.currentSong.map { "\($0.title) by \($0.artistName)" }
                            ?? "Not Playing")

                    // Progress slider + time labels (isolated sub-view to avoid 2x/sec re-renders)
                    PlayerProgressSection()

                    if playerVM.isPlayingPreviews {
                        PreviewNoticeView()
                    }

                    // Transport controls
                    PlayerControlsView(
                        isPlaying: playerVM.isPlaying,
                        isBuffering: playerVM.isBuffering,
                        bufferingTooLong: playerVM.bufferingTooLong,
                        shuffleEnabled: playerVM.shuffleEnabled,
                        repeatMode: playerVM.repeatMode,
                        dominantColor: playerVM.dominantColor,
                        currentSongId: playerVM.currentSong?.id,
                        onShuffle: { playerVM.toggleShuffle() },
                        onPrevious: { playerVM.previous() },
                        onPlayPause: { playerVM.playPause() },
                        onNext: { playerVM.next() },
                        onCycleRepeat: { playerVM.cycleRepeatMode() },
                        onRetry: { playerVM.retryCurrentSong() }
                    )

                    // Bottom action bar
                    PlayerBottomBarView(
                        playbackSpeedLabel: playerVM.playbackSpeedLabel,
                        playbackSpeed: playerVM.playbackSpeed,
                        isLyricsVisible: playerVM.isLyricsVisible,
                        canAccessFullLyrics: playerVM.canAccessFullLyrics,
                        dominantColor: playerVM.dominantColor,
                        onCycleSpeed: { playerVM.cyclePlaybackSpeed() },
                        onToggleLyrics: {
                            withAnimation(Theme.AnimationPresets.bouncy) {
                                playerVM.isLyricsVisible.toggle()
                            }
                        },
                        onShowQueue: { playerVM.isQueuePresented = true }
                    )
                    .padding(
                        .bottom,
                        max(Theme.Spacing.xl, geo.safeAreaInsets.bottom + Theme.Spacing.md)
                    )
                }

                // Error overlay
                if let error = playerVM.streamError {
                    VStack(spacing: Theme.Spacing.md) {
                        Image(systemName: playerVM.streamErrorCategory?.icon ?? "exclamationmark.triangle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(Theme.Colors.error)
                        Text(playerVM.streamErrorCategory?.title ?? "Playback Error")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text(error)
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                        #if DEBUG
                        if let rawError = playerVM.playbackError {
                            Text("DEBUG: \(rawError)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }
                        #endif
                        if playerVM.canRetry {
                            Button {
                                playerVM.retryCurrentSong()
                            } label: {
                                Label("Retry", systemImage: "arrow.clockwise")
                                    .font(Theme.Typography.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, Theme.Spacing.xl)
                                    .padding(.vertical, Theme.Spacing.sm)
                                    .background(Theme.Colors.brandGradient, in: Capsule())
                            }
                            .buttonStyle(.bouncy)
                        }
                    }
                    .padding(Theme.Spacing.xl)
                    .background(
                        .ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: Theme.CornerRadius.medium)
                    )
                    .padding(.horizontal, Theme.Spacing.xl)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 30)
                .onChanged { value in
                    // Only dismiss when vertical movement clearly dominates horizontal
                    // This prevents conflict with the horizontal ProgressSlider gesture
                    if value.translation.height > 0,
                        abs(value.translation.height) > abs(value.translation.width) * 1.5
                    {
                        dragOffset = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height > 150 {
                        dismiss()
                    }
                    dragOffset = 0
                }
        )
        .offset(y: dragOffset)
        .transaction { transaction in
            transaction.animation = dragOffset != 0 ? .interactiveSpring() : nil
        }
        .sheet(
            isPresented: Binding(
                get: { playerVM.isQueuePresented },
                set: { playerVM.isQueuePresented = $0 }
            )
        ) {
            QueueView()
                .environment(playerVM)
        }
        .sheet(isPresented: $showAddToPlaylist) {
            if let song = playerVM.currentSong {
                AddToPlaylistSheet(
                    song: song,
                    managePlaylistUseCase: container.managePlaylistUseCase
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.Colors.backgroundPrimary)
            }
        }
        .sheet(
            isPresented: Binding(
                get: { playerVM.showLyricsPaywall },
                set: { playerVM.showLyricsPaywall = $0 }
            )
        ) {
            PaywallView()
                .environment(premiumManager)
        }
    }

    @ViewBuilder
    private func inlineLyricsView(geo: GeometryProxy) -> some View {
        if playerVM.canAccessFullLyrics {
            if let lyrics = playerVM.lyrics {
                SyncedLyricsScrollView(
                    lyrics: lyrics
                )
            } else if playerVM.isLoadingLyrics {
                VStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.Colors.textSecondary)
                    Spacer()
                }
            } else {
                VStack {
                    Spacer()
                    VStack(spacing: Theme.Spacing.md) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 32))
                            .foregroundStyle(Theme.Colors.textTertiary)
                        Text("No lyrics available")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                    Spacer()
                }
            }
        } else {
            VStack {
                Spacer()
                VStack(spacing: Theme.Spacing.lg) {
                    VStack(spacing: Theme.Spacing.md) {
                        ForEach(0..<3, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Theme.Colors.textTertiary.opacity(0.3))
                                .frame(height: 16)
                                .frame(maxWidth: CGFloat([200, 260, 180][i]))
                                .blur(radius: 4)
                        }
                    }

                    VStack(spacing: Theme.Spacing.sm) {
                        // Q2: gold scoped to paywall only — lock + CTA use brand purple here.
                        Image(systemName: "lock.fill")
                            .font(.title2)
                            .foregroundStyle(Theme.Colors.brandGradientStart)

                        Text("Synced Lyrics")
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Theme.Colors.textPrimary)

                        Text("Unlock premium to follow along")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Colors.textSecondary)

                        Button {
                            playerVM.showLyricsPaywall = true
                        } label: {
                            Text("Upgrade")
                                .font(Theme.Typography.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.Colors.onBrand)
                                .padding(.horizontal, Theme.Spacing.xl)
                                .padding(.vertical, Theme.Spacing.sm)
                                .background(
                                    Theme.Colors.brandGradient,
                                    in: Capsule()
                                )
                        }
                        .padding(.top, Theme.Spacing.xs)
                    }
                }
                Spacer()
            }
        }
    }

}

// MARK: - Isolated Sub-Views (prevent 2x/sec body re-evaluation)

/// Observes PlaybackProgress in isolation so only the slider and time labels
/// re-render when currentTime ticks — not the entire FullPlayerView tree.
private struct PlayerProgressSection: View {
    @Environment(PlaybackProgress.self) private var playbackProgress
    @Environment(PlayerViewModel.self) private var playerVM
    @State private var sliderValue: Double = 0
    @State private var isSeeking = false
    @State private var showRemainingTime = false

    var body: some View {
        VStack(spacing: 0) {
            ProgressSlider(
                value: Binding(
                    get: { isSeeking ? sliderValue : playbackProgress.progress },
                    set: { newValue in
                        sliderValue = newValue
                        isSeeking = true
                    }
                ),
                accentColor: playerVM.dominantColor,
                onEditingChanged: { editing in
                    if editing {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    if !editing {
                        playerVM.seekToProgress(sliderValue)
                    }
                },
                duration: playbackProgress.duration
            )
            .padding(.horizontal, Theme.Spacing.xl)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                "Progress: \(formatTime(playbackProgress.currentTime)) of \(formatTime(playbackProgress.duration))"
            )
            .accessibilityValue("\(Int(playbackProgress.progress * 100)) percent")

            HStack {
                Text(formatTime(playbackProgress.currentTime))
                    .font(Theme.Typography.caption2)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .contentTransition(.numericText())
                Spacer()
                Text(trailingTimeLabel)
                    .font(Theme.Typography.caption2)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .contentTransition(.numericText())
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showRemainingTime.toggle()
                        }
                    }
            }
            .padding(.horizontal, Theme.Spacing.xl)
        }
        .onChange(of: playbackProgress.progress) { _, newProgress in
            // Release isSeeking once playback has caught up to the requested seek.
            if isSeeking, abs(newProgress - sliderValue) < 0.005 {
                isSeeking = false
            }
        }
        .onChange(of: playerVM.currentSong?.id) {
            isSeeking = false
            sliderValue = 0
        }
    }

    private var trailingTimeLabel: String {
        if showRemainingTime {
            let remaining = playbackProgress.duration - playbackProgress.currentTime
            return "-" + formatTime(max(0, remaining))
        }
        return formatTime(playbackProgress.duration)
    }

    private func formatTime(_ time: TimeInterval) -> String {
        guard time.isFinite, time >= 0 else { return "0:00" }
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
