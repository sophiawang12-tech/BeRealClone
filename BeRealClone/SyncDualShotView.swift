import SwiftUI

struct SyncDualShotView: View {
    @StateObject private var camera = CameraManager()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let composite = camera.compositeImage {
                resultView(image: composite)
            } else if let error = camera.setupErrorMessage {
                errorView(message: error)
            } else {
                cameraView
            }
        }
        .onAppear { camera.bootstrap() }
        .onDisappear { camera.stop() }
    }

    private var cameraView: some View {
        ZStack {
            CameraPreviewView(previewLayer: camera.backPreviewLayer)
                .ignoresSafeArea()

            VStack {
                HStack {
                    CameraPreviewView(previewLayer: camera.frontPreviewLayer)
                        .frame(width: 130, height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.9), lineWidth: 2)
                        )
                        .shadow(color: .black.opacity(0.4), radius: 6)
                        .padding(.leading, 16)
                        .padding(.top, 70)
                    Spacer()
                }

                Spacer()

                Button(action: { camera.capture() }) {
                    ZStack {
                        Circle()
                            .stroke(Color.white, lineWidth: 4)
                            .frame(width: 84, height: 84)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 68, height: 68)
                    }
                }
                .padding(.bottom, 48)
            }
        }
    }

    private func resultView(image: UIImage) -> some View {
        VStack(spacing: 24) {
            Spacer()

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal, 16)

            HStack(spacing: 16) {
                Button(action: { camera.reset() }) {
                    Text("重拍")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.18))
                        .clipShape(Capsule())
                }

                Button(action: {
                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                }) {
                    Text("保存到相册")
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 16)

            Spacer()
        }
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.7))
            Text(message)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Text("提示：双摄同拍仅支持 iPhone XS / XR 及以上机型，且无法在模拟器运行。")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
    }
}

#Preview {
    SyncDualShotView()
}
