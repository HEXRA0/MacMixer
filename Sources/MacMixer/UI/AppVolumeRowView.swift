import SwiftUI

public struct AppVolumeRowView: View {
    let app: AudioApplication
    let onVolumeChanged: (Float) -> Void
    let onMuteToggled: (Bool) -> Void

    @State private var sliderValue: Float
    @State private var isHovered: Bool = false

    public init(
        app: AudioApplication,
        onVolumeChanged: @escaping (Float) -> Void,
        onMuteToggled: @escaping (Bool) -> Void
    ) {
        self.app = app
        self.onVolumeChanged = onVolumeChanged
        self.onMuteToggled = onMuteToggled
        _sliderValue = State(initialValue: app.volume)
    }

    public var body: some View {
        HStack(spacing: 12) {
            // App Icon
            Image(nsImage: app.icon)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
                .cornerRadius(6)
                .shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 1)

            // App Name, Playing Indicator & ControlSlider
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(app.name)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .foregroundColor(.primary)

                    if app.isPlaying {
                        Image(systemName: "waveform")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.green)
                            .help("Currently playing audio")
                    }

                    Spacer()

                    // Percentage
                    Text("\(Int(sliderValue * 100))%")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(app.isMuted ? .secondary : .accentColor)
                        .frame(width: 38, alignment: .trailing)
                }

                ControlSlider(
                    value: $sliderValue,
                    isMuted: app.isMuted,
                    onValueChanged: { newVol in
                        onVolumeChanged(newVol)
                    }
                )
            }

            // Mute Button
            Button(action: {
                onMuteToggled(!app.isMuted)
            }) {
                Image(systemName: app.isMuted ? "speaker.slash.fill" : (sliderValue > 0.5 ? "speaker.wave.2.fill" : "speaker.wave.1.fill"))
                    .font(.system(size: 13))
                    .foregroundColor(app.isMuted ? .red : .secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(app.isMuted ? "Unmute" : "Mute")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(isHovered ? 0.75 : 0.4))
        )
        // Wide Hitbox: Entire row card responds to trackpad horizontal two-finger scroll
        .trackpadVolumeScroll(value: $sliderValue) { newVol in
            onVolumeChanged(newVol)
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .onChange(of: app.volume) { _, newVol in
            sliderValue = newVol
        }
    }
}
