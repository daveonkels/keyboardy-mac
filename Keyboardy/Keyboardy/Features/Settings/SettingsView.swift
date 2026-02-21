import SwiftUI

struct SettingsView: View {
    // MARK: - Appearance

    @AppStorage(AppSettings.Key.hudPosition)
    private var hudPosition: String = AppSettings.Default.hudPosition

    @AppStorage(AppSettings.Key.hudScale)
    private var hudScale: Double = AppSettings.Default.hudScale

    @AppStorage(AppSettings.Key.hudOpacity)
    private var hudOpacity: Double = AppSettings.Default.hudOpacity

    @AppStorage(AppSettings.Key.hudDuration)
    private var hudDuration: Double = AppSettings.Default.hudDuration

    // MARK: - Frequency

    @AppStorage(AppSettings.Key.spamFilterEnabled)
    private var spamFilterEnabled: Bool = AppSettings.Default.spamFilterEnabled

    @AppStorage(AppSettings.Key.clickThreshold)
    private var clickThreshold: Int = AppSettings.Default.clickThreshold

    @AppStorage(AppSettings.Key.cooldownInterval)
    private var cooldownInterval: Double = AppSettings.Default.cooldownInterval

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Position", selection: $hudPosition) {
                    ForEach(HUDPosition.allCases, id: \.self) { position in
                        Text(position.displayName).tag(position.rawValue)
                    }
                }

                Picker("Scale", selection: $hudScale) {
                    Text("75%").tag(0.75)
                    Text("100%").tag(1.0)
                    Text("125%").tag(1.25)
                    Text("150%").tag(1.5)
                    Text("175%").tag(1.75)
                    Text("200%").tag(2.0)
                }

                Slider(value: $hudOpacity, in: 0.3...1.0, step: 0.1) {
                    Text("Opacity")
                } minimumValueLabel: {
                    Text("30%")
                } maximumValueLabel: {
                    Text("100%")
                }

                Slider(value: $hudDuration, in: 1.0...10.0, step: 0.5) {
                    Text("Duration")
                } minimumValueLabel: {
                    Text("1s")
                } maximumValueLabel: {
                    Text("10s")
                }
            }

            Section("Frequency") {
                Toggle("Spam Filter", isOn: $spamFilterEnabled)

                if spamFilterEnabled {
                    Stepper(
                        "Click Threshold: \(clickThreshold)",
                        value: $clickThreshold,
                        in: 1...10
                    )

                    Slider(value: $cooldownInterval, in: 10...300, step: 10) {
                        Text("Cooldown")
                    } minimumValueLabel: {
                        Text("10s")
                    } maximumValueLabel: {
                        Text("5m")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 400)
        .fixedSize()
    }
}
