import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct FileShelfWidgetView: View {
    let widget: FileShelfWidget
    @State private var isTargeted = false

    var body: some View {
        ZStack {
            if widget.items.isEmpty {
                emptyState
            } else {
                itemGrid
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                )
                .foregroundColor(.white.opacity(isTargeted ? 0.5 : 0))
        )
        .animation(.easeInOut(duration: 0.15), value: isTargeted)
        .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
            for provider in providers {
                provider.loadItem(
                    forTypeIdentifier: UTType.fileURL.identifier,
                    options: nil
                ) { data, _ in
                    guard let data = data as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        widget.addItem(FileShelfItem(id: UUID(), url: url, name: url.lastPathComponent))
                    }
                }
            }
            return true
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 20))
                .foregroundColor(.white.opacity(0.2))
            Text("Drop files here")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.3))
        }
    }

    private var itemGrid: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(widget.items) { item in
                    FileItemView(item: item) {
                        widget.removeItem(id: item.id)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}

@MainActor
private struct FileItemView: View {
    let item: FileShelfItem
    let onRemove: () -> Void
    @State private var icon: NSImage?

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .frame(width: 40, height: 40)

            Text(item.name)
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 52)
        }
        .contentShape(Rectangle())
        .task(id: item.url) {
            icon = NSWorkspace.shared.icon(forFile: item.url.path)
        }
        .onTapGesture(count: 2) {
            NSWorkspace.shared.open(item.url)
        }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(item.url) }
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
            Divider()
            Button("Remove", role: .destructive) { onRemove() }
        }
    }
}
