import SwiftUI

#if os(iOS)
import UIKit

enum StatusBar {
    static var style: UIStatusBarStyle = .lightContent
    private static var installed = false

    static func installIfNeeded() {
        guard !installed else { return }
        guard let window = keyWindow, let root = window.rootViewController else { return }
        if root is StatusBarViewController {
            installed = true
            return
        }
        let controller = StatusBarViewController()
        controller.view.backgroundColor = .clear
        controller.view.frame = window.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.rootViewController = controller
        controller.addChild(root)
        root.view.frame = controller.view.bounds
        root.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.addSubview(root.view)
        root.didMove(toParent: controller)
        installed = true
    }

    static func set(_ style: UIStatusBarStyle) {
        self.style = style
        (keyWindow?.rootViewController as? StatusBarViewController)?
            .setNeedsStatusBarAppearanceUpdate()
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
    }
}

final class StatusBarViewController: UIViewController {
    override var preferredStatusBarStyle: UIStatusBarStyle { StatusBar.style }
    override var childForStatusBarStyle: UIViewController? { nil }
}
#endif

enum BarStyle {
    static func apply(lightContent: Bool) {
        #if os(iOS)
        StatusBar.installIfNeeded()
        StatusBar.set(lightContent ? .lightContent : .darkContent)
        #endif
    }
}
