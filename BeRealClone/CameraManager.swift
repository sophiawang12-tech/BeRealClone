import AVFoundation
import UIKit
import Combine

final class CameraManager: NSObject, ObservableObject {

    enum SetupError: Error {
        case multiCamUnsupported
        case missingDevice
        case configurationFailed(String)
    }

    let session = AVCaptureMultiCamSession()
    private let sessionQueue = DispatchQueue(label: "com.berealclone.session")

    private let backPhotoOutput = AVCapturePhotoOutput()
    private let frontPhotoOutput = AVCapturePhotoOutput()

    let backPreviewLayer = AVCaptureVideoPreviewLayer()
    let frontPreviewLayer = AVCaptureVideoPreviewLayer()

    @Published var compositeImage: UIImage?
    @Published var setupErrorMessage: String?

    private var pendingBack: UIImage?
    private var pendingFront: UIImage?

    // MARK: - Authorization + setup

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

    private func configureAndStart() {
        do {
            try configureSession()
            session.startRunning()
        } catch {
            DispatchQueue.main.async {
                self.setupErrorMessage = "相机初始化失败: \(error)"
            }
        }
    }

    private func configureSession() throws {
        guard AVCaptureMultiCamSession.isMultiCamSupported else {
            throw SetupError.multiCamUnsupported
        }

        backPreviewLayer.setSessionWithNoConnection(session)
        frontPreviewLayer.setSessionWithNoConnection(session)

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        try addCamera(position: .back,
                      photoOutput: backPhotoOutput,
                      previewLayer: backPreviewLayer,
                      mirrored: false)

        try addCamera(position: .front,
                      photoOutput: frontPhotoOutput,
                      previewLayer: frontPreviewLayer,
                      mirrored: true)
    }

    private func addCamera(position: AVCaptureDevice.Position,
                           photoOutput: AVCapturePhotoOutput,
                           previewLayer: AVCaptureVideoPreviewLayer,
                           mirrored: Bool) throws {

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                   for: .video,
                                                   position: position) else {
            throw SetupError.missingDevice
        }

        if let multiCamFormat = device.formats.first(where: { $0.isMultiCamSupported }) {
            do {
                try device.lockForConfiguration()
                device.activeFormat = multiCamFormat
                device.unlockForConfiguration()
            } catch {
                throw SetupError.configurationFailed("无法锁定 \(position) 配置")
            }
        }

        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else {
            throw SetupError.configurationFailed("无法添加 \(position) 输入")
        }
        session.addInputWithNoConnections(input)

        guard let port = input.ports(for: .video,
                                     sourceDeviceType: device.deviceType,
                                     sourceDevicePosition: position).first else {
            throw SetupError.configurationFailed("找不到 \(position) 视频端口")
        }

        guard session.canAddOutput(photoOutput) else {
            throw SetupError.configurationFailed("无法添加 \(position) 输出")
        }
        session.addOutputWithNoConnections(photoOutput)

        let photoConnection = AVCaptureConnection(inputPorts: [port], output: photoOutput)
        guard session.canAddConnection(photoConnection) else {
            throw SetupError.configurationFailed("无法连接 \(position) 输出")
        }
        session.addConnection(photoConnection)
        if photoConnection.isVideoOrientationSupported {
            photoConnection.videoOrientation = .portrait
        }
        if mirrored, photoConnection.isVideoMirroringSupported {
            photoConnection.automaticallyAdjustsVideoMirroring = false
            photoConnection.isVideoMirrored = true
        }

        let previewConnection = AVCaptureConnection(inputPort: port,
                                                    videoPreviewLayer: previewLayer)
        guard session.canAddConnection(previewConnection) else {
            throw SetupError.configurationFailed("无法连接 \(position) 预览")
        }
        session.addConnection(previewConnection)
        if previewConnection.isVideoOrientationSupported {
            previewConnection.videoOrientation = .portrait
        }
        if mirrored, previewConnection.isVideoMirroringSupported {
            previewConnection.automaticallyAdjustsVideoMirroring = false
            previewConnection.isVideoMirrored = true
        }
    }

    // MARK: - Capture

    func capture() {
        sessionQueue.async {
            self.pendingBack = nil
            self.pendingFront = nil
            self.backPhotoOutput.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            self.frontPhotoOutput.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    func reset() {
        DispatchQueue.main.async { self.compositeImage = nil }
    }

    private func tryComposite() {
        guard let back = pendingBack, let front = pendingFront else { return }
        let result = composite(main: back, inset: front)
        DispatchQueue.main.async { self.compositeImage = result }
    }

    private func composite(main: UIImage, inset: UIImage) -> UIImage {
        let size = main.size
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            main.draw(in: CGRect(origin: .zero, size: size))

            let insetWidth = size.width * 0.30
            let aspect = inset.size.height / max(inset.size.width, 1)
            let insetHeight = insetWidth * aspect
            let margin = size.width * 0.04
            let insetRect = CGRect(x: margin, y: margin,
                                   width: insetWidth, height: insetHeight)

            let borderRect = insetRect.insetBy(dx: -4, dy: -4)
            let borderPath = UIBezierPath(roundedRect: borderRect, cornerRadius: 18)
            UIColor.black.withAlphaComponent(0.85).setFill()
            borderPath.fill()

            let clipPath = UIBezierPath(roundedRect: insetRect, cornerRadius: 14)
            clipPath.addClip()
            inset.draw(in: insetRect)
        }
    }
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else { return }

        if output === backPhotoOutput {
            pendingBack = image
        } else if output === frontPhotoOutput {
            pendingFront = image
        }
        tryComposite()
    }
}
