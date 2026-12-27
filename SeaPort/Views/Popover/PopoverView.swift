import SwiftUI

/// Root of the menu bar panel. The panel supplies the system glass or menu
/// material, so this view draws no background of its own. Each child view reads only the store state it
/// renders, so a banner or a keystroke in search doesn't re-render the list.
struct PopoverView: View {
    let store: PortStore
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            PopoverHeader(store: store)
            PopoverSearchField(store: store, isFocused: $isSearchFocused)
            PortListView(store: store)
            Divider()
            PopoverFooter(store: store)
        }
        .frame(width: 460, height: 600)
        .task { isSearchFocused = true }
        .foregroundStyle(Theme.primaryText)
        .overlay(alignment: .top) { BannerView(store: store) }
    }
}
