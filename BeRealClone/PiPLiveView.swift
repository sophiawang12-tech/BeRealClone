import SwiftUI
import PhotosUI

struct PiPLiveView: View {
    @StateObject private var camera = PiPCameraManager()
    @StateObject private var orientation = OrientationObserver()

    @State private var showPicker = false
    @State private var background: PhotoPicker.Selection?
    @State private var showAspectAlert = false

    private let minRatio: CGFloat = 0.5
    private let maxRatio: CGFloat = 2.0

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.ignoresSafeArea()

                // ========= Canvas（永远是屏幕大小，本身不旋转） =========
                canvas(in: proxy.size)

                // ========= Chrome（锁定，不旋转） =========
                VStack {
                    Spacer()
                    recordButton
                        .padding(.bottom, 48)
                }
            }
        }
        .onAppear {
            camera.bootstrap()
            // 仅监听设备方向用于 SwiftUI 旋转，不改 video orientation
            // (改 capture orientation 会让相机帧方向和 portrait 小框坐标系错位)
            orientation.start { _ in }
        }
        .onDisappear {
            camera.stop()
            orientation.stop()
        }
        .sheet(isPresented: $showPicker) {
            PhotoPicker(isPresented: $showPicker) { selection in
                handleSelection(selection)
            }
            .ignoresSafeArea()
        }
        .alert("不支持此比例的图片", isPresented: $showAspectAlert) {
            Button("好", role: .cancel) { }
        } message: {
            Text("请上传符合常见比例的照片")
        }
    }

    // MARK: - Canvas

    @ViewBuilder
    private func canvas(in screenSize: CGSize) -> some View {
        let canvasSize = screenSize  // canvas 永远等于屏幕尺寸，不旋转

        if let nativeRatio = nativeImageRatio() {
            // 已选底图
            let isLandscape = orientation.isLandscape
            let effectiveRatio = isLandscape ? (1 / nativeRatio) : nativeRatio
            let photoDisplayRect = fittedRect(imageRatio: effectiveRatio, in: canvasSize)

            // 照片渲染时的预旋转 frame —— 横屏时把宽高交换，旋转后视觉上正好等于 photoDisplayRect
            let renderSize: CGSize = isLandscape
                ? CGSize(width: photoDisplayRect.height, height: photoDisplayRect.width)
                : CGSize(width: photoDisplayRect.width, height: photoDisplayRect.height)

            ZStack {
                // 照片内容：在 canvas 内部旋转
                photoLayer
                    .frame(width: renderSize.width, height: renderSize.height)
                    .rotationEffect(orientation.rotationAngle)
                    .position(x: photoDisplayRect.midX, y: photoDisplayRect.midY)

                // 前摄小框：在底图的左上角，框本身不旋转
                frontCamLayer(photoFrame: photoDisplayRect)
            }
            .frame(width: canvasSize.width, height: canvasSize.height)
            .animation(.easeInOut(duration: 0.3), value: orientation.deviceOrientation)
        } else {
            // 还没选底图：显示上传提示 + 前摄小框
            ZStack {
                uploadPrompt
                    .frame(width: canvasSize.width, height: canvasSize.height)

                let pipWidth = canvasSize.width * 0.25
                let pipHeight = pipWidth * (16.0 / 9.0)
                let pad: CGFloat = canvasSize.width * 0.04

                CameraPreviewView(previewLayer: camera.frontPreviewLayer)
                    .frame(width: pipWidth, height: pipHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.9), lineWidth: 2)
                    )
                    .shadow(color: .black.opacity(0.4), radius: 6)
                    .position(
                        x: pad + pipWidth / 2,
                        y: 70 + pipHeight / 2
                    )
            }
            .frame(width: canvasSize.width, height: canvasSize.height)
        }
    }

    @ViewBuilder
    private var photoLayer: some View {
        switch background {
        case .none:
            EmptyView()
        case .livePhoto(let photo):
            LivePhotoDisplay(livePhoto: photo)
        case .staticPhoto(let image):
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }

    @ViewBuilder
    private func frontCamLayer(photoFrame: CGRect) -> some View {
        let pipWidth = photoFrame.width * 0.25
        let pipHeight = pipWidth * (16.0 / 9.0)
        let pad = photoFrame.width * 0.04

        // 前摄小框完全锁死：框和内容都不跟随设备旋转
        CameraPreviewView(previewLayer: camera.frontPreviewLayer)
            .frame(width: pipWidth, height: pipHeight)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.9), lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.4), radius: 6)
            .position(
                x: photoFrame.minX + pad + pipWidth / 2,
                y: photoFrame.minY + pad + pipHeight / 2
            )
    }

    // MARK: - Upload Prompt

    private var uploadPrompt: some View {
        Button(action: { showPicker = true }) {
            ZStack {
                Color.black
                VStack(spacing: 14) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 64))
                        .foregroundColor(.white.opacity(0.55))
                    Text("点击上传底图")
                        .font(.body.weight(.medium))
                        .foregroundColor(.white.opacity(0.85))
                    Text("支持 Live Photo 和静态照片")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.45))
                }
            }
        }
    }

    // MARK: - Record Button

    private var recordButton: some View {
        let isEnabled = background != nil
        return Button(action: {
            // Step 3 接录制逻辑
        }) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.5), lineWidth: 4)
                    .frame(width: 84, height: 84)
                Circle()
                    .fill(isEnabled ? Color.red : Color.white.opacity(0.25))
                    .frame(width: 68, height: 68)
            }
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1.0 : 0.5)
    }

    // MARK: - Helpers

    private func handleSelection(_ selection: PhotoPicker.Selection) {
        let imageSize: CGSize
        switch selection {
        case .livePhoto(let photo): imageSize = photo.size
        case .staticPhoto(let image): imageSize = image.size
        }

        let ratio = imageSize.width / max(imageSize.height, 1)
        guard ratio >= minRatio, ratio <= maxRatio else {
            showAspectAlert = true
            return
        }

        background = selection
    }

    private var currentImageSize: CGSize? {
        switch background {
        case .none: return nil
        case .livePhoto(let p): return p.size
        case .staticPhoto(let i): return i.size
        }
    }

    private func nativeImageRatio() -> CGFloat? {
        guard let size = currentImageSize else { return nil }
        return size.width / max(size.height, 1)
    }

    /// 给定图片宽高比，计算它在 canvas 内 scaledToFit 后的实际矩形
    private func fittedRect(imageRatio: CGFloat, in canvasSize: CGSize) -> CGRect {
        let canvasRatio = canvasSize.width / canvasSize.height

        if imageRatio > canvasRatio {
            // 图片相对 canvas 更宽 → 按宽度匹配，上下留白
            let w = canvasSize.width
            let h = w / imageRatio
            let y = (canvasSize.height - h) / 2
            return CGRect(x: 0, y: y, width: w, height: h)
        } else {
            // 图片相对 canvas 更高 → 按高度匹配，左右留白
            let h = canvasSize.height
            let w = h * imageRatio
            let x = (canvasSize.width - w) / 2
            return CGRect(x: x, y: 0, width: w, height: h)
        }
    }
}

#Preview {
    PiPLiveView()
}
