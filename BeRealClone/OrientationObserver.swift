import SwiftUI
import UIKit
import Combine

/// 监听设备物理方向（不依赖 App 的 interfaceOrientation lock）
/// 用于 PiP 直播模式下让 canvas 跟随设备物理旋转。
final class OrientationObserver: ObservableObject {
    @Published var deviceOrientation: UIDeviceOrientation = .portrait

    private var observer: NSObjectProtocol?
    private var onChange: ((UIDeviceOrientation) -> Void)?

    var isLandscape: Bool {
        deviceOrientation == .landscapeLeft || deviceOrientation == .landscapeRight
    }

    /// 给 SwiftUI 用：把内容反向旋转，抵消用户把手机转横屏后产生的视觉旋转。
    /// 设备 CCW 旋转 → 内容 CW 旋转 → 在用户视角里依旧是正的。
    var rotationAngle: Angle {
        switch deviceOrientation {
        case .landscapeLeft: return .degrees(90)    // 设备 CCW → 内容 CW 抵消
        case .landscapeRight: return .degrees(-90)  // 设备 CW → 内容 CCW 抵消
        case .portraitUpsideDown: return .degrees(180)
        default: return .degrees(0)
        }
    }

    func start(onChange: @escaping (UIDeviceOrientation) -> Void) {
        self.onChange = onChange
        // 启动方向监听（默认情况下 iOS 不一定会发通知）
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()

        // 立即取一次当前方向
        let current = UIDevice.current.orientation
        if current.isValidInterfaceOrientation {
            self.deviceOrientation = current
            onChange(current)
        }

        observer = NotificationCenter.default.addObserver(
            forName: UIDevice.orientationDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            let newOrientation = UIDevice.current.orientation
            guard newOrientation.isValidInterfaceOrientation else { return }
            self?.deviceOrientation = newOrientation
            self?.onChange?(newOrientation)
        }
    }

    func stop() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
    }

    deinit { stop() }
}
