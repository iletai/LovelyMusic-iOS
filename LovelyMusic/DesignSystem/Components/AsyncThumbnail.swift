import SwiftUI
import NukeUI
import Nuke

struct AsyncThumbnail: View {
    let url: String?
    let size: CGFloat
    let cornerRadius: CGFloat
    // Use Environment for non-deprecated display scale instead of UIScreen.main.scale
    @Environment(\.scrollPhase) private var scrollPhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(url: String?, size: CGFloat = 48, cornerRadius: CGFloat = Theme.CornerRadius.small) {
        self.url = url
        self.size = size
        self.cornerRadius = cornerRadius
    }

    var body: some View {
        Group {
            if let url, let imageURL = thumbnailURL(url) {
                LazyImage(request: imageRequest(for: imageURL)) { state in
                    if let image = state.image {
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .transition(.opacity.animation(.easeInOut(duration: fadeDuration)))
                    } else if state.error != nil {
                        placeholder
                    } else {
                        shimmerPlaceholder
                            .transition(.opacity)
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    /// Fade-in duration driven by scroll state + a11y:
    /// - Reduce Motion: instant (0s) — no crossfade.
    /// - Decelerating (fling) with flag on: 60ms quick fade — avoids pop-in
    ///   when dozens of thumbnails resolve within one 16ms frame.
    /// - Otherwise: 200ms standard fade.
    private var fadeDuration: Double {
        if reduceMotion { return 0 }
        if scrollPhase.isFlinging {
            return 0.06
        }
        return 0.20
    }

    /// Shimmer with a 3s timeout → music-note fallback. Prevents indefinite
    /// shimmer from reading as "app is broken" when the image request stalls silently.
    private var shimmerPlaceholder: some View {
        ShimmerView()
            .shimmerTimeout(seconds: 3) {
                placeholder
            }
    }

    /// Build ImageRequest with resize processor matching display size
    private func imageRequest(for url: URL) -> ImageRequest {
        ImageRequest(
            url: url,
            processors: [.resize(size: CGSize(width: size, height: size), contentMode: .aspectFill, crop: true)]
        )
    }

    private func thumbnailURL(_ urlString: String) -> URL? {
        guard let url = URL(string: urlString),
            let scheme = url.scheme,
            scheme == "http" || scheme == "https"
        else {
            return nil
        }
        return url
    }

    private var placeholder: some View {
        ZStack {
            Color(light: Color(hex: "#C5BEE3"), dark: Color.white.opacity(0.04))
            Image(systemName: "music.note")
                .font(.system(size: size * 0.3))
                .foregroundStyle(Color(light: Color(hex: "#8B5CF6").opacity(0.40), dark: Color.white.opacity(0.15)))
        }
    }
}

