import SwiftUI

@available(macOS 14.2, *)
public struct MasterVolumeView: View {
    @ObservedObject var engine: MixerEngine = MixerEngine.shared

    @State private var sliderValue: Float
    @State private var isHovered: Bool = false

    let onVolumeChanged: (Float) -> Void

    public init(
        volume: Float,
        onVolumeChanged: @escaping (Float) -> Void
    ) {
        self.onVolumeChanged = onVolumeChanged
        _sliderValue = State(initialValue: volume)
    }

    private func iconForDevice(name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("airpod") {
            return "airpodspro"
        } else if lower.contains("headphone") || lower.contains("kulaklık") {
            return "headphones"
        } else if lower.contains("display") || lower.contains("hdmi") || lower.contains("tv") {
            return "display"
        }
        return "speaker.wave.2.fill"
    }

    public var body: some View {
        VStack(spacing: 8) {
            // Header Row: Active Device Info + Volume Percentage
            HStack(spacing: 6) {
                Image(systemName: iconForDevice(name: engine.currentDevice?.name ?? ""))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.blue)

                Text(engine.currentDevice?.name ?? "Master")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor(.primary)

                Spacer()

                Text("\(Int(sliderValue * 100))%")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.primary)
            }

            // Master Slider with Touchpad Gesture Support
            ControlSlider(
                value: $sliderValue,
                onValueChanged: { newVol in
                    onVolumeChanged(newVol)
                }
            )
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(isHovered ? 0.9 : 0.7))
        )
        .trackpadVolumeScroll(value: $sliderValue) { newVol in
            onVolumeChanged(newVol)
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .onChange(of: engine.masterVolume) { _, newVol in
            sliderValue = newVol
        }
    }
}
