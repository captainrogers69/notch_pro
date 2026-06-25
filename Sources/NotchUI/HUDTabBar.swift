import SwiftUI

@MainActor
struct HUDTabBar: View {
    let currentWidget: WidgetID
    let onSelect: (WidgetID) -> Void
    let onClose: () -> Void

    private let tabs: [(WidgetID, String)] = [
        (.media,     "music.note"),
        (.calendar,  "calendar"),
        (.fileShelf, "tray.fill"),
        (.aiAction,  "sparkles"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.0) { (id, icon) in
                Button { onSelect(id) } label: {
                    Image(systemName: icon)
                        .font(.system(size: 13))
                        .foregroundColor(currentWidget == id ? .white : .white.opacity(0.35))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Button { onClose() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.35))
                    .padding(.trailing, 14)
                    .frame(maxHeight: .infinity)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }
}
