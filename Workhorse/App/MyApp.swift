import SwiftUI
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

@main
struct MyApp: App {
    @State private var model = AppModel()
    private let terminationObserver: NSObjectProtocol?

    init() {
        #if os(macOS)
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: nil
        ) { _ in
            LlamaEngine.shared.shutdown()
        }
        #elseif os(iOS)
        terminationObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: nil
        ) { _ in
            LlamaEngine.shared.shutdown()
        }
        #else
        terminationObserver = nil
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
    }
}
