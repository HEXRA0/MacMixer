import SwiftUI

@available(macOS 14.2, *)
public struct MenuBarView: View {
    @ObservedObject var engine: MixerEngine = MixerEngine.shared
    @ObservedObject var launchAtLogin: LaunchAtLoginManager = LaunchAtLoginManager.shared

    public enum FilterMode: String, CaseIterable, Identifiable {
        case activeOnly = "Active"
        case all = "All"

        public var id: String { rawValue }
    }

    @State private var filterMode: FilterMode = .activeOnly

    public init() {}

    private var displayedApps: [AudioApplication] {
        switch filterMode {
        case .activeOnly:
            let active = engine.applications.filter { $0.isPlaying || $0.volume < 1.0 || $0.isMuted }
            return active.isEmpty ? engine.applications : active
        case .all:
            return engine.applications
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "slider.vertical.3")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.blue)

                    Text("MacMixer")
                        .font(.system(size: 13, weight: .bold))
                }

                Spacer()

                Button(action: {
                    engine.scanAudioProcesses()
                }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Refresh audio processes")
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // Master Volume & Output Device Switcher
            MasterVolumeView(
                volume: engine.masterVolume,
                onVolumeChanged: { newVol in
                    engine.setMasterVolume(newVol)
                }
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Divider()
                .padding(.horizontal, 12)

            // Applications Section Header & Filter
            HStack(alignment: .center) {
                Text("APPLICATIONS")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)

                Spacer()

                Picker("", selection: $filterMode) {
                    Text("Active").tag(FilterMode.activeOnly)
                    Text("All (\(engine.applications.count))").tag(FilterMode.all)
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // Applications List or Empty State
            if displayedApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 26))
                        .foregroundColor(.secondary.opacity(0.5))
                        .padding(.top, 14)

                    Text("No Active Audio Apps")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.primary)

                    Text("Play audio in Chrome, Spotify, or any media app to adjust its volume here.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 14)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 100)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 6) {
                        ForEach(displayedApps) { app in
                            AppVolumeRowView(
                                app: app,
                                onVolumeChanged: { vol in
                                    engine.setVolume(vol, for: app.id)
                                },
                                onMuteToggled: { isMuted in
                                    engine.setMuted(isMuted, for: app.id)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                }
                .frame(maxHeight: 280)
            }

            Divider()
                .padding(.horizontal, 12)

            // Footer (Launch at Login, Shortcut Badge, GitHub, Quit)
            VStack(spacing: 8) {
                HStack {
                    Toggle(isOn: Binding(
                        get: { launchAtLogin.isEnabled },
                        set: { launchAtLogin.setLaunchAtLogin($0) }
                    )) {
                        Text("Launch at Login")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .toggleStyle(.checkbox)

                    Spacer()

                    Text("⌘⇧M")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(0.15)))
                        .help("Global shortcut (Cmd+Shift+M) to toggle MacMixer")
                }

                HStack(spacing: 12) {
                    Link(destination: URL(string: "https://github.com/HEXRA0/MacMixer")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "link")
                                .font(.system(size: 10))
                            Text("GitHub")
                                .font(.system(size: 11))
                        }
                        .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button(action: {
                        NSApplication.shared.terminate(nil)
                    }) {
                        Text("Quit")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(width: 320)
        .background(.ultraThinMaterial)
    }
}
