import SwiftUI

@MainActor
struct CameraWidgetView: View {
    let widget: CameraWidget

    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)

            // Camera icon with optional denial badge
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 44, height: 44)
                Image(systemName: "camera.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.white.opacity(0.45))
                if widget.accessStatus == .denied {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.red.opacity(0.85))
                        .background(Circle().fill(Color.black).frame(width: 12, height: 12))
                }
            }

            switch widget.accessStatus {
            case .authorized:
                Text("Camera Active")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))
            case .denied:
                Text("Camera Access Denied")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                Button("Open Settings") {
                    widget.openCameraSettings()
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white.opacity(0.12))
                )
                .buttonStyle(.plain)
            case .unknown:
                Text("Camera unavailable")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.3))
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
