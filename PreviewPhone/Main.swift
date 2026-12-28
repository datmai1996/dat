// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

@main
@MainActor
struct SamaePreviewPhoneApp: App {
    var body: some Scene {
        WindowGroup { PreviewScreen() }
    }
}

@MainActor
private struct PreviewScreen: View {
    @ObservedObject private var motion = MotionTiltManager.shared
    @State private var token = UUID()
    @State private var sample: URL?
    @State private var play = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let sample {
                        AnimatedImageView(url: sample, animate: play, contentMode: .scaleAspectFit)
                            .frame(maxWidth: .infinity)
                            .frame(height: 234)
                            .background(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                            .rotation3DEffect(.degrees(Double(motion.tiltX) * 19), axis: (0, 1, 0))
                            .rotation3DEffect(.degrees(Double(motion.tiltY) * 19), axis: (1, 0, 0))
                            .gesture(DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    motion.setManualDragTilt(x: value.translation.width / 85,
                                                             y: value.translation.height / 85)
                                }
                                .onEnded { _ in motion.endManualDragTilt() })
                            .accessibilityLabel("Ảnh động mẫu")
                    } else {
                        ContentUnavailableView("Không đọc được ảnh mẫu", systemImage: "photo")
                            .frame(height: 234)
                    }
                    Toggle("Phát ảnh động", isOn: $play)
                    Toggle("Trình diễn nghiêng tự động", isOn: $motion.isAutoOrbitDemo)
                    Button("Đặt lại góc nghiêng") { motion.recenter() }
                        .buttonStyle(.bordered)
                    Text(motion.hasHardwareGyro
                         ? "Nghiêng iPhone hoặc kéo ảnh bằng ngón tay."
                         : "Không có dữ liệu cảm biến. Bạn có thể kéo ảnh bằng ngón tay.")
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .navigationTitle("Samae Preview")
        }
        .onAppear {
            if let url = Bundle.main.url(forResource: "sample", withExtension: "gif"),
               let data = try? Data(contentsOf: url) {
                PreviewDataCache.shared.store(data, for: url)
                sample = url
            }
            motion.startSession(token: token)
        }
        .onDisappear {
            motion.endManualDragTilt()
            motion.stopSession(token: token)
        }
    }
}
