import AVFoundation
import UIKit
import Combine

final class PiPCameraManager: NSObject, ObservableObject {

    enum SetupError: Error {
        case missingDevice
        case configurationFailed(String)
    }

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.berealclone.pip.session")

    let frontPreviewLayer = AVCaptureVideoPreviewLayer()

    // 视频输出（Step 3 启用录制时使用）
    private let movieOutput = AVCaptureMovieFileOutput()

    @Published var setupErrorMessage: String?

    func bootstrap() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            sessionQueue.async { self.configureAndStart() }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.sessionQueue.async { self.configureAndStart() }
                } else {
                    DispatchQueue.main.async { self.setupErrorMessage = "需要相机权限" }
                }
            }
        default:
            DispatchQueue.main.async { self.setupErrorMessage = "请到系统设置中开启相机权限" }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    /// 根据设备物理方向，动态更新前摄的 videoOrientation。
    /// 这样用户横拍时，前摄里的脸是正向的（不会和底图错开 90°）。
    func updateOrientation(_ deviceOrientation: UIDeviceOrientation) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let videoOrientation = self.captureOrientation(from: deviceOrientation)

            if let connection = self.frontPreviewLayer.connection,
               connection.isVideoOrientationSupported {
                connection.videoOrientation = videoOrientation
            }

            if let connection = self.movieOutput.connection(with: .video),
               connection.isVideoOrientationSupported {
                connection.videoOrientation = videoOrientation
            }
        }
    }

    private func captureOrientation(from deviceOrientation: UIDeviceOrientation) -> AVCaptureVideoOrientation {
        // 注意：相机坐标系和设备坐标系是反的
        switch deviceOrientation {
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }

    private func configureAndStart() {
        do {
            try configureSession()
            session.startRunning()
        } catch {
            DispatchQueue.main.async {
                self.setupErrorMessage = "前摄初始化失败: \(error)"
            }
        }
    }

    private func configureSession() throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .high

        // 前摄输入
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                   for: .video,
                                                   position: .front) else {
            throw SetupError.missingDevice
        }

        let videoInput = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(videoInput) else {
            throw SetupError.configurationFailed("无法添加前摄输入")
        }
        session.addInput(videoInput)

        // 视频文件输出（Step 3 用）
        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }
        // ⚠️ mic 输入留到 Step 3 添加，避免 Step 2 弹麦克风权限

        // 预览层
        frontPreviewLayer.session = session
        frontPreviewLayer.videoGravity = .resizeAspectFill
        if let connection = frontPreviewLayer.connection {
            if connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
        }

        // 视频输出连接也设成竖屏（Step 3 录制时用得到）
        if let movieConnection = movieOutput.connection(with: .video) {
            if movieConnection.isVideoOrientationSupported {
                movieConnection.videoOrientation = .portrait
            }
            if movieConnection.isVideoMirroringSupported {
                movieConnection.automaticallyAdjustsVideoMirroring = false
                movieConnection.isVideoMirrored = true
            }
        }
    }
}
