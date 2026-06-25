import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct FileShelfWidgetView: View {
    let widget: FileShelfWidget
    @State private var isTargeted = false

    var body: some View {
        ZStack {
            if widget.items.isEmpty {
                Text("Drop files here")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(widget.items) { item in
                            FileItemView(item: item) {
                                widget.removeItem(id: item.id)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(isTargeted ? 0.4 : 0), lineWidth: 1)
        )
        .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
            for provider in providers {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { data, _ in
                    guard let data = data as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        let item = FileShelfItem(id: UUID(), url: url, name: url.lastPathComponent)
                        widget.addItem(item)
                    }
                }
            }
            return true
        }
    }
}

@MainActor
private struct FileItemView: View {
    let item: FileShelfItem
    let onRemove: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "doc.fill")
                .font(.system(size: 18))
                .foregroundColor(.white.opacity(0.8))
            Text(item.name)
                .font(.system(size: 8))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(1)
                .frame(width: 48)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            NSWorkspace.shared.open(item.url)
        }
        .contextMenu {
            Button("Remove") { onRemove() }
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        }
    }
}
