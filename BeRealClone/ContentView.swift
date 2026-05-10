import SwiftUI

enum CaptureMode: String, CaseIterable, Identifiable {
    case syncDual = "同步双拍"
    case pipLive = "画中画直播"
    var id: String { rawValue }
}

struct ContentView: View {
    @State private var mode: CaptureMode = .syncDual

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // 主内容区：根据 mode 显示对应模式
            Group {
                switch mode {
                case .syncDual:
                    SyncDualShotView()
                case .pipLive:
                    PiPLiveView()
                }
            }

            // 顶部模式切换器（覆盖在最上层）
            VStack {
                ModeSwitcher(selected: $mode)
                    .padding(.top, 8)
                Spacer()
            }
        }
        .statusBarHidden(true)
    }
}

struct ModeSwitcher: View {
    @Binding var selected: CaptureMode

    var body: some View {
        HStack(spacing: 4) {
            ForEach(CaptureMode.allCases) { mode in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selected = mode
                    }
                }) {
                    Text(mode.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(selected == mode ? .black : .white)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 18)
                        .background(
                            selected == mode ? Color.white : Color.clear
                        )
                        .clipShape(Capsule())
                }
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().stroke(Color.white.opacity(0.15), lineWidth: 0.5)
        )
    }
}

#Preview {
    ContentView()
}
