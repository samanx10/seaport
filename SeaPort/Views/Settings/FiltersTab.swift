import SwiftUI

struct FiltersTab: View {
    @Bindable var settings: SettingsStore

    @Environment(\.settingsPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var newBlockItem: String = ""
    @State private var addingCustomGroup: Bool = false
    @State private var newGroupName: String = ""
    @State private var newGroupPorts: String = ""

    // Inline edit state: only one group editable at a time.
    @State private var editingGroupId: UUID? = nil
    @State private var editName: String = ""
    @State private var editPorts: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            visibleRangeCard
            pinnedGroupsCard
            suggestedGroupsCard
            blocklistCard
        }
    }

    // MARK: - Visible range

    private var visibleRangeCard: some View {
        SettingsSection(title: "filters.visibleRange.title") {
            HStack(spacing: 12) {
                rangeField(value: $settings.minPort, placeholder: "1024")
                    .accessibilityLabel("Minimum port")
                Text(verbatim: "–")
                    .foregroundStyle(palette.secondaryText)
                rangeField(value: $settings.maxPort, placeholder: "65535")
                    .accessibilityLabel("Maximum port")
                Spacer()
            }

            if settings.minPort > settings.maxPort {
                Label("The minimum port must be less than or equal to the maximum.", systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(Theme.danger)
            }

            Text("filters.visibleRange.help")
                .font(.caption)
                .foregroundStyle(palette.secondaryText)
                .padding(.top, 2)

            SettingsDivider().padding(.vertical, 4)

            Toggle(isOn: $settings.showOnlyRealServers) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("filters.showOnlyRealServers")
                    Text("filters.showOnlyRealServersHelp")
                        .font(.caption)
                        .foregroundStyle(palette.secondaryText)
                }
            }
        }
    }

    private func rangeField(value: Binding<UInt16>, placeholder: String) -> some View {
        TextField(
            placeholder,
            value: value,
            format: .number.grouping(.never)
        )
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.center)
        .font(.system(.body, design: .monospaced))
        .frame(width: 88)
    }

    // MARK: - Pinned groups (current state)

    private var pinnedGroupsCard: some View {
        SettingsSection(title: "filters.pinnedGroups") {
            if settings.portGroups.isEmpty && !addingCustomGroup {
                Text("filters.noGroups")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(settings.portGroups.enumerated()), id: \.element.id) { idx, group in
                        groupRow(group)
                        if idx < settings.portGroups.count - 1 {
                            SettingsDivider()
                        }
                    }
                }
            }

            SettingsDivider().padding(.vertical, 4)

            if addingCustomGroup {
                customGroupInlineEditor
            } else {
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) {
                        addingCustomGroup = true
                    }
                } label: {
                    Label("filters.addCustomGroup", systemImage: "plus.circle")
                        .font(.callout)
                }
                .buttonStyle(.borderless)
                .foregroundStyle(palette.accent)
                .disabled(editingGroupId != nil)
                .settingsHoverFeedback(outset: 2)
            }
        }
    }

    @ViewBuilder
    private func groupRow(_ group: PortGroup) -> some View {
        if editingGroupId == group.id {
            editingRow(for: group)
        } else {
            displayRow(for: group)
        }
    }

    private func displayRow(for group: PortGroup) -> some View {
        let idx = settings.portGroups.firstIndex(where: { $0.id == group.id })
        return HStack(spacing: 10) {
            groupIcon(group)

            Text(group.name)
                .font(.body)
                .lineLimit(1)

            Text(verbatim: group.portListDescription)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(palette.accent)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            // Reorder: up / down arrows. Disabled at the boundaries.
            Button {
                if let i = idx { moveGroup(from: i, to: i - 1) }
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .settingsHoverFeedback(outset: 2)
            .disabled((idx ?? 0) <= 0)
            .accessibilityLabel(Text("filters.moveUp"))
            .help("filters.moveUp")

            Button {
                if let i = idx { moveGroup(from: i, to: i + 1) }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .settingsHoverFeedback(outset: 2)
            .disabled((idx ?? 0) >= settings.portGroups.count - 1)
            .accessibilityLabel(Text("filters.moveDown"))
            .help("filters.moveDown")

            Button {
                startEdit(group)
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 12))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .settingsHoverFeedback(outset: 2)
            .disabled(addingCustomGroup || editingGroupId != nil)
            .accessibilityLabel(Text("filters.editGroup"))
            .help("filters.editGroup")

            Button {
                removeGroup(group)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .settingsHoverFeedback(outset: 2)
            .accessibilityLabel(Text("filters.removeGroup"))
            .help("filters.removeGroup")
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
    }

    private func groupIcon(_ group: PortGroup) -> some View {
        Image(systemName: group.presetId != nil ? "pin.square" : "pin.fill")
            .font(.system(size: group.presetId != nil ? 13 : 11))
            .foregroundStyle(palette.accent)
            .frame(width: 18)
    }

    private func editingRow(for group: PortGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                groupIcon(group)

                TextField("filters.groupNamePlaceholder", text: $editName)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 200)
                TextField("filters.groupPortsPlaceholder", text: $editPorts)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit { commitEdit(group) }
            }
            HStack {
                groupHint(editPorts)
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                Button("Cancel") { cancelEdit() }
                    .buttonStyle(.borderless)
                Button("filters.save") { commitEdit(group) }
                    .disabled(editName.trimmingCharacters(in: .whitespaces).isEmpty || PortList.parse(editPorts) == nil)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
    }

    private var customGroupInlineEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("filters.groupNamePlaceholder", text: $newGroupName)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 180)
                TextField("filters.groupPortsPlaceholder", text: $newGroupPorts)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit { commitNewGroup() }
                Spacer(minLength: 0)
            }

            HStack {
                groupHint(newGroupPorts)
                    .font(.caption2)
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                Button("Cancel") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.12)) {
                        addingCustomGroup = false
                        newGroupName = ""
                        newGroupPorts = ""
                    }
                }
                .buttonStyle(.borderless)
                Button("filters.addGroup") { commitNewGroup() }
                    .disabled(newGroupName.trimmingCharacters(in: .whitespaces).isEmpty || PortList.parse(newGroupPorts) == nil)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Suggested groups (presets)

    private var suggestedGroupsCard: some View {
        SettingsSection(
            title: "filters.suggested.title",
            subtitle: "filters.suggested.subtitle"
        ) {
            VStack(spacing: 0) {
                ForEach(Array(PresetGroups.all.enumerated()), id: \.element.id) { idx, preset in
                    presetRow(preset)
                    if idx < PresetGroups.all.count - 1 {
                        SettingsDivider()
                    }
                }
            }
        }
    }

    private func presetRow(_ preset: PresetGroups.Preset) -> some View {
        let ports = preset.portListDescription
        return Toggle(isOn: Binding(
            get: { isPresetEnabled(preset.id) },
            set: { enabled in
                if enabled != isPresetEnabled(preset.id) { togglePreset(preset) }
            }
        )) {
            HStack(spacing: 10) {
                Text(preset.name)
                    .frame(width: 170, alignment: .leading)
                Text(verbatim: ports)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .toggleStyle(.checkbox)
        .accessibilityLabel(Text(verbatim: "\(preset.name), \(ports)"))
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .settingsHoverFeedback()
    }

    // MARK: - Blocklist

    private var blocklistCard: some View {
        SettingsSection(title: "filters.blocklist.title", subtitle: "filters.blocklist.subtitle") {
            if settings.processBlocklist.isEmpty {
                Text("No processes hidden.")
                    .font(.caption)
                    .foregroundStyle(palette.secondaryText)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(settings.processBlocklist.enumerated()), id: \.element) { idx, name in
                        HStack {
                            Text(name)
                                .font(.system(.body, design: .monospaced))
                            Spacer()
                            Button {
                                removeBlock(name)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(Text(verbatim: "Show \(name) in the port list"))
                            .settingsHoverFeedback(outset: 2)
                        }
                        .padding(.vertical, 6)
                        if idx < settings.processBlocklist.count - 1 {
                            SettingsDivider()
                        }
                    }
                }
            }

            SettingsDivider().padding(.vertical, 4)

            HStack {
                TextField("e.g. rapportd", text: $newBlockItem)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit { addBlock() }
                Button("filters.addProcess") { addBlock() }
                    .disabled(newBlockItem.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    // MARK: - Helpers

    private func isPresetEnabled(_ id: String) -> Bool {
        settings.hasPinnedPreset(id)
    }

    private func togglePreset(_ preset: PresetGroups.Preset) {
        if let group = settings.portGroups.first(where: { $0.presetId == preset.id }),
           editingGroupId == group.id {
            cancelEdit()
        }
        settings.togglePinnedPreset(preset)
    }

    private func removeGroup(_ group: PortGroup) {
        if editingGroupId == group.id { cancelEdit() }
        settings.portGroups.removeAll { $0.id == group.id }
    }

    private func moveGroup(from src: Int, to dst: Int) {
        guard dst >= 0, dst < settings.portGroups.count, src != dst else { return }
        let item = settings.portGroups.remove(at: src)
        settings.portGroups.insert(item, at: dst)
    }

    private func startEdit(_ group: PortGroup) {
        editingGroupId = group.id
        editName = group.name
        editPorts = group.portListDescription
    }

    private func cancelEdit() {
        editingGroupId = nil
        editName = ""
        editPorts = ""
    }

    private func commitEdit(_ group: PortGroup) {
        let trimmed = editName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              let idx = settings.portGroups.firstIndex(where: { $0.id == group.id })
        else { return }

        guard let parsed = PortList.parse(editPorts) else { return }
        var updated = settings.portGroups[idx]
        updated.name = trimmed
        updated.ports = parsed.ports
        updated.ranges = parsed.ranges
        // Preserve id and presetId: editing a preset-derived group
        // doesn't sever its preset link.
        settings.portGroups[idx] = updated
        cancelEdit()
    }

    private func commitNewGroup() {
        let name = newGroupName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        guard let parsed = PortList.parse(newGroupPorts) else { return }
        let group = PortGroup(name: name, ports: parsed.ports, ranges: parsed.ranges)
        settings.portGroups.append(group)
        newGroupName = ""
        newGroupPorts = ""
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.12)) {
            addingCustomGroup = false
        }
    }

    private func addBlock() {
        let trimmed = newBlockItem.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        if !settings.processBlocklist.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            settings.processBlocklist.append(trimmed)
        }
        newBlockItem = ""
    }

    private func removeBlock(_ name: String) {
        settings.processBlocklist.removeAll { $0 == name }
    }

    @ViewBuilder
    private func groupHint(_ input: String) -> some View {
        if !input.isEmpty && PortList.parse(input) == nil {
            Text("Use ports from 1 to 65535 or ranges like 8000-8999.")
                .foregroundStyle(Theme.danger)
        } else {
            Text("filters.groupPortsHint")
        }
    }
}
