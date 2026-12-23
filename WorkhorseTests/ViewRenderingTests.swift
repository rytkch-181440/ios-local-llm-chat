import SwiftUI
#if os(iOS)
import UIKit
#endif
import Testing
@testable import Workhorse

@Suite("View & DesignSystem Rendering Tests")
@MainActor
struct ViewRenderingTests {
    private func render<V: View>(_ view: V, width: CGFloat = 390, height: CGFloat = 844) {
        let renderer = ImageRenderer(
            content: view
                .frame(width: width, height: height)
        )
        renderer.scale = 1
        _ = renderer.cgImage
    }

    @Test("Theme formatting and shared components render")
    func themeAndDesignSystem() {
        #expect(Theme.gb(0) == "0.0 GB")
        #expect(Theme.gb(2.84) == "2.8 GB")

        render(SheetGrabber(), width: 100, height: 30)
        render(Text("Card").softCard(), width: 200, height: 80)
        render(MascotView(side: 104, onGreen: true), width: 120, height: 120)
        render(MascotView(side: 84, onGreen: false), width: 100, height: 100)
        render(MascotAvatar(side: 30), width: 40, height: 40)
        render(MascotGlyph(), width: 64, height: 64)

        // Sparkline with 0, 1, and multiple points
        render(Sparkline(points: []), width: 120, height: 40)
        render(Sparkline(points: [0.5]), width: 120, height: 40)
        render(Sparkline(points: [0.1, 0.5, 0.9, 0.4]), width: 120, height: 40)

        BarStyle.apply(lightContent: true)
        BarStyle.apply(lightContent: false)
        Text("test").hideKeyboard()

        #if os(iOS)
        let statusVC = StatusBarViewController()
        #expect(statusVC.preferredStatusBarStyle == StatusBar.style)
        #expect(statusVC.childForStatusBarStyle == nil)

        NotificationCenter.default.post(name: UIApplication.willTerminateNotification, object: nil)
        NotificationCenter.default.post(name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.post(name: UIResponder.keyboardWillHideNotification, object: nil)
        #endif
    }

    @Test("ContentView renders across home, chat, sidebar, model library, attachments, and monitor states")
    func contentViewStates() {
        let model = AppModel()

        // Home state
        render(ContentView().environment(model))

        // Sidebar open
        model.sidebarOpen = true
        render(ContentView().environment(model))
        model.sidebarOpen = false

        // Attachments open on home
        model.toggleAttachments()
        render(ContentView().environment(model))
        model.dismissAttachments()

        // Chat state (includes filename, recipes, actions, streaming)
        model.activeThreadID = "fridge"
        render(ContentView().environment(model))

        // Chat with photoIDs bubble and thinking blocks (streaming & completed & unclosed)
        if let idx = model.threads.firstIndex(where: { $0.id == "fridge" }) {
            model.threads[idx].messages.append(
                ChatMessage(role: .user, text: "写真付き", photoIDs: [0, 1])
            )
            model.threads[idx].messages.append(
                ChatMessage(
                    role: .assistant,
                    text: "<think>材料を確認して手順を組み立てます。</think>\n\nオムレツの作り方を説明します。",
                    showsActions: true
                )
            )
            model.threads[idx].messages.append(
                ChatMessage(
                    role: .assistant,
                    text: "<think>思考中でまだ回答が始まっていません...",
                    isStreaming: true
                )
            )
            model.threads[idx].messages.append(
                ChatMessage(
                    role: .assistant,
                    text: "<think>途中で上限に達した思考",
                    showsActions: true,
                    isStreaming: false
                )
            )
        }
        render(ContentView().environment(model))

        // Monitor open (generating = true and false)
        model.monitorOpen = true
        render(ContentView().environment(model))
        if let idx = model.threads.firstIndex(where: { $0.id == "fridge" }) {
            model.threads[idx].isGenerating = false
        }
        render(ContentView().environment(model))
        model.monitorOpen = false

        // Model library open with all install states
        model.models = [
            LocalModel(id: "m1", name: "Active", vendor: "V", sizeGB: 1.0, supportsImage: true, fileName: "a.gguf", downloadURL: nil, isCustom: false, state: .active),
            LocalModel(id: "m2", name: "Saved", vendor: "V", sizeGB: 2.0, supportsImage: false, fileName: "b.gguf", downloadURL: nil, isCustom: false, state: .saved),
            LocalModel(id: "m3", name: "Downloading", vendor: "V", sizeGB: 1.5, supportsImage: false, fileName: "c.gguf", downloadURL: nil, isCustom: false, state: .downloading(0.5)),
            LocalModel(id: "m4", name: "Available", vendor: "V", sizeGB: 3.0, supportsImage: false, fileName: "d.gguf", downloadURL: nil, isCustom: false, state: .available)
        ]
        model.modelLibraryOpen = true
        render(ContentView().environment(model))
        model.modelLibraryOpen = false

        // AttachmentPanel with vision model vs text-only model
        model.attachmentsOpen = true
        render(AttachmentPanel().environment(model), width: 390, height: 420)
        model.models[0].state = .saved
        model.models[1].state = .active
        render(AttachmentPanel().environment(model), width: 390, height: 420)
    }
}
