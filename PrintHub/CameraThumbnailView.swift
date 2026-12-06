import SwiftUI

/// Live camera preview for the menu bar. This uses the same WebRTC surface as
/// the main window instead of polling a JPEG snapshot; go2rtc needs an external
/// ffmpeg binary to produce those snapshots, which the app does not bundle.
struct CameraThumbnailView: View {
    let url: URL?

    @State private var isReady = false
    @State private var isVisible = true

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.black)

            if let url, isVisible {
                CameraWebView(
                    url: url,
                    onReady: { isReady = true },
                    onFailure: { _ in isReady = false }
                )
                .id(url)
                .transition(.opacity)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "camera.fill")
                        .foregroundStyle(.white.opacity(0.45))
                    Text("Camera starting…")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                }
            }

            if url != nil, !isReady {
                VStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                    Text("Connecting…")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(6)
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            }

            VStack {
                HStack {
                    Text("LIVE")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.red.opacity(0.8), in: Capsule())
                    Spacer()
                }
                Spacer()
            }
            .padding(8)
            .opacity(isReady ? 1 : 0)
        }
        .frame(width: 272, height: 153)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
        .help("Live camera")
        .onChange(of: url) { _, _ in
            isReady = false
        }
        .onAppear {
            isVisible = true
        }
        .onDisappear {
            isVisible = false
            isReady = false
        }
    }
}
