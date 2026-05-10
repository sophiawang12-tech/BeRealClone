import SwiftUI
import UIKit

@main
struct BeRealCloneApp: App {
    // ⚠️ MVP 期间临时锁定竖屏（防止测试时横屏看到 bug）
    // Step 6 实现横屏支持后，删除此 init 即可
    init() {
        AppDelegate.orientationLock = .portrait
    }

    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return AppDelegate.orientationLock
    }
}
