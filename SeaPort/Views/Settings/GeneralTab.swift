import SwiftUI
import KeyboardShortcuts

struct GeneralTab: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSection(inset: 0) {
                VStack(spacing: 0) {
                    preferencePicker("Refresh", selection: $settings.refreshInterval) {
                        ForEach(RefreshInterval.allCases, id: \.self) { interval in
                            Text(interval.label).tag(interval)
                        }
                    }
                    rowDivider

                    preferencePicker("Appearance", selection: $settings.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { appearance in
                            Text(appearance.label).tag(appearance)
                        }
                    }
                    rowDivider

                    preferencePicker("Menu bar badge", selection: $settings.badgeMode) {
                        ForEach(BadgeMode.allCases, id: \.self) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    rowDivider

                    preferencePicker("rowDisplay.title", selection: $settings.rowDisplay) {
                        ForEach(RowDisplay.allCases, id: \.self) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .help("Show the service category icon, process name, or both.")
                    rowDivider

                    preferencePicker("tunnelProvider.title", selection: $settings.tunnelProvider) {
                        ForEach(TunnelProviderChoice.allCases, id: \.self) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .help("tunnelProvider.help")
                }
            }

            SettingsSection(title: "Shortcut", inset: 0) {
                KeyboardShortcuts.Recorder(
                    "Toggle popover",
                    name: .togglePopover
                )
            }

            SettingsSection(title: "Launch", inset: 0) {
                LabeledContent("Launch Seaport at login") {
                    Toggle(
                        "Launch Seaport at login",
                        isOn: Binding(
                            get: { settings.launchAtLogin },
                            set: { settings.setLaunchAtLogin($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .settingsHoverFeedback(outset: 2)
                }
            }
        }
        .labeledContentStyle(PreferenceRowStyle())
    }

    private var rowDivider: some View {
        SettingsDivider().padding(.horizontal, 12)
    }

    private func preferencePicker<Value: Hashable, Options: View>(
        _ title: LocalizedStringKey,
        selection: Binding<Value>,
        @ViewBuilder options: () -> Options
    ) -> some View {
        LabeledContent(title) {
            Picker(title, selection: selection, content: options)
                .labelsHidden()
                .pickerStyle(.menu)
                .buttonStyle(.borderless)
                .fixedSize(horizontal: true, vertical: false)
                .settingsHoverFeedback(outset: 2)
        }
    }
}

private struct PreferenceRowStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 0)
            configuration.content
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(minHeight: 36)
    }
}
