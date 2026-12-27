import SwiftUI

struct PopoverSearchField: View {
    @Bindable var store: PortStore
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(Theme.inkFaint)

            TextField(text: $store.searchText) {
                Text("popover.search.placeholder")
                    .foregroundStyle(Theme.inkFaint)
            }
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(Theme.ink)
            .focused(isFocused)

            if !store.searchText.isEmpty {
                Button {
                    store.searchText = ""
                    isFocused.wrappedValue = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.inkFaint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
            }

            Text(verbatim: "⌘K")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.line, lineWidth: 1))

            Button("") { isFocused.wrappedValue = true }
                .keyboardShortcut("k", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .seaGlass(cornerRadius: 10)
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(
                    isFocused.wrappedValue ? Theme.accent : Theme.lineStrong,
                    lineWidth: isFocused.wrappedValue ? 1.5 : 1
                )
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .contentShape(Rectangle())
        .onTapGesture { isFocused.wrappedValue = true }
    }
}
