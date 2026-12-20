import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ContentView: View {
    @Environment(AppModel.self) private var model
    #if os(iOS)
    @State private var keyboardVisible = false
    #else
    private let keyboardVisible = false
    #endif

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width, 430)
            ZStack {
                Theme.background
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    phone
                        .frame(width: width)
                    Spacer(minLength: 0)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .onAppear {
            BarStyle.apply(lightContent: !model.modelLibraryOpen)
        }
        .onChange(of: model.modelLibraryOpen) { _, open in
            BarStyle.apply(lightContent: !open)
        }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardVisible = false
        }
        #endif
    }

    private var phone: some View {
        ZStack(alignment: .leading) {
            column
                .background(Theme.background)

            if model.sidebarOpen {
                Color.black.opacity(0.38)
                    .ignoresSafeArea()
                    .onTapGesture { model.closeSidebar() }
                    .transition(.opacity)
                SidebarView()
                    .frame(width: 320)
                    .frame(maxHeight: .infinity)
                    .shadow(color: .black.opacity(0.18), radius: 18, x: 6)
                    .transition(.move(edge: .leading))
            }

            if model.modelLibraryOpen {
                ModelLibraryView()
                    .transition(.move(edge: .bottom))
            }

            if model.monitorOpen, let thread = model.activeThread {
                ZStack(alignment: .bottom) {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .onTapGesture { model.closeMonitor() }
                    MonitorSheet(thread: thread)
                        .padding(.top, 210)
                }
                .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.88), value: model.sidebarOpen)
        .animation(.spring(response: 0.36, dampingFraction: 0.9), value: model.modelLibraryOpen)
        .animation(.spring(response: 0.36, dampingFraction: 0.9), value: model.monitorOpen)
    }

    private var column: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                TopBar()
                if model.activeThread == nil && !model.attachmentsOpen {
                    WelcomeHero()
                }
            }
            .background {
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: Theme.headerRadius,
                    bottomTrailingRadius: Theme.headerRadius,
                    topTrailingRadius: 0,
                    style: .continuous
                )
                .fill(Theme.forest)
                .ignoresSafeArea(edges: .top)
            }

            Group {
                if let thread = model.activeThread {
                    ChatTranscript(thread: thread)
                } else if model.attachmentsOpen {
                    AttachmentHero()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            model.dismissAttachments()
                            hideKeyboard()
                        }
                } else if !keyboardVisible {
                    SuggestionList()
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            ComposerBar(showsStatus: model.activeThread == nil && !model.attachmentsOpen)
        }
        .contentShape(Rectangle())
        .onTapGesture { hideKeyboard() }
    }
}

#Preview("ホーム") {
    ContentView()
        .environment(AppModel())
}

#Preview("会話") {
    let model = AppModel()
    model.activeThreadID = "fridge"
    return ContentView()
        .environment(model)
}
