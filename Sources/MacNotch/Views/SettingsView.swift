import SwiftUI

struct SettingsView: View {
    @Bindable private var settings = NotchSettings.shared

    init() {}

    var body: some View {
        VStack(spacing: 0) {
            // Live miniature preview header
            previewBanner

            Form {
                Section("Notch Mode") {
                    Picker("Style", selection: $settings.mode) {
                        ForEach(NotchMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(settings.mode.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Size & Proportions") {
                    Picker("Preset", selection: Binding(
                        get: { settings.preset },
                        set: { newPreset in
                            if newPreset == .custom {
                                settings.preset = .custom
                            } else {
                                settings.applyPreset(newPreset)
                            }
                            NotchWindowController.shared.refreshLayout()
                        }
                    )) {
                        ForEach(NotchPreset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }

                    Toggle("Match Menu Bar Height Automatically", isOn: Binding(
                        get: { settings.matchMenuBarHeight },
                        set: { val in
                            settings.matchMenuBarHeight = val
                            if !val { settings.preset = .custom }
                            NotchWindowController.shared.refreshLayout()
                        }
                    ))

                    HStack {
                        Text("Width")
                        Slider(value: Binding(
                            get: { settings.notchWidth },
                            set: { val in
                                settings.notchWidth = val
                                settings.preset = .custom
                            }
                        ), in: 120...280, step: 2)
                        Text("\(Int(settings.notchWidth)) pt")
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 48, alignment: .trailing)
                    }

                    if !settings.matchMenuBarHeight {
                        HStack {
                            Text("Height")
                            Slider(value: Binding(
                                get: { settings.notchHeight },
                                set: { val in
                                    settings.notchHeight = val
                                    settings.preset = .custom
                                }
                            ), in: 20...44, step: 1)
                            Text("\(Int(settings.notchHeight)) pt")
                                .font(.system(.caption, design: .monospaced))
                                .frame(width: 48, alignment: .trailing)
                        }
                    }

                    HStack {
                        Text("Bottom Radius")
                        Slider(value: Binding(
                            get: { settings.bottomCornerRadius },
                            set: { val in
                                settings.bottomCornerRadius = val
                                settings.preset = .custom
                            }
                        ), in: 4...18, step: 1)
                        Text("\(Int(settings.bottomCornerRadius)) pt")
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 48, alignment: .trailing)
                    }

                    HStack {
                        Text("Top Ear Curve")
                        Slider(value: Binding(
                            get: { settings.topEarRadius },
                            set: { val in
                                settings.topEarRadius = val
                                settings.preset = .custom
                            }
                        ), in: 0...14, step: 1)
                        Text("\(Int(settings.topEarRadius)) pt")
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 48, alignment: .trailing)
                    }
                }

                Section("Appearance & Behavior") {
                    Toggle("Show Notch", isOn: Binding(
                        get: { settings.isVisible },
                        set: { val in
                            settings.isVisible = val
                            NotchWindowController.shared.refreshLayout()
                        }
                    ))
                    Toggle("Subtle Edge Highlight", isOn: $settings.showSubtleBorder)
                    Toggle("Hide in Fullscreen Apps", isOn: Binding(
                        get: { settings.hideInFullscreen },
                        set: { val in
                            settings.hideInFullscreen = val
                            NotchWindowController.shared.refreshLayout()
                        }
                    ))

                    if settings.mode == .interactive {
                        Toggle("Expand Automatically on Hover", isOn: $settings.openOnHover)
                        Toggle("Show Mini Album Art & Equalizer", isOn: $settings.showMiniBadgesWhenCollapsed)
                    }
                }

                Section("System") {
                    Toggle("Launch MacNotch at Login", isOn: Binding(
                        get: { settings.launchAtLogin },
                        set: { settings.launchAtLogin = $0 }
                    ))
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 460, height: 560)
    }

    private var previewBanner: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.25, blue: 0.45),
                    Color(red: 0.24, green: 0.18, blue: 0.42)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 64)

            // Simulated menu bar strip
            Rectangle()
                .fill(.ultraThinMaterial)
                .frame(height: CGFloat(settings.effectiveCollapsedHeight(for: NSScreen.main)))

            // Notch preview
            let ear = CGFloat(settings.topEarRadius)
            let h = CGFloat(settings.effectiveCollapsedHeight(for: NSScreen.main))
            let w = CGFloat(settings.notchWidth) + ear * 2
            let shape = NotchShape(topEarRadius: ear, bottomCornerRadius: CGFloat(settings.bottomCornerRadius))

            shape
                .fill(Color.black)
                .overlay {
                    if settings.showSubtleBorder {
                        shape.stroke(Color.white.opacity(0.15), lineWidth: 0.75)
                    }
                }
                .frame(width: w, height: h)
        }
        .clipped()
    }
}
