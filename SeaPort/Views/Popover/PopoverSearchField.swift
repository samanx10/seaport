import SwiftUI

struct PopoverSearchField: View {
    @Bindable var store: PortStore
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)

            TextField("popover.search.placeholder", text: $store.searchText, prompt: Text(""))
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(Theme.primaryText)
            .focused(isFocused)
            .overlay(alignment: .leading) {
                if store.searchText.isEmpty {
                    Text("popover.search.placeholder")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }

            if !store.searchText.isEmpty {
                Button {
                    store.searchText = ""
                    isFocused.wrappedValue = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
            }

            Text(verbatim: "⌘K")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.separator, lineWidth: 1))

            Button("") { isFocused.wrappedValue = true }
                .keyboardShortcut("k", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            if isFocused.wrappedValue {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Theme.secondaryText, lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .contentShape(Rectangle())
        .onTapGesture { isFocused.wrappedValue = true }
    }
}
