import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct ChatTranscript: View {
    @Environment(AppModel.self) private var model
    var thread: ChatThread

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(thread.messages) { message in
                        MessageRow(message: message, thread: thread)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onChange(of: thread.messages.count) { _, _ in
                withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
            }
        }
    }
}

private struct MessageRow: View {
    @Environment(AppModel.self) private var model
    var message: ChatMessage
    var thread: ChatThread

    var body: some View {
        if message.role == .user {
            userBubble
        } else {
            assistantBlock
        }
    }

    private var userBubble: some View {
        HStack {
            Spacer(minLength: 48)
            VStack(alignment: .trailing, spacing: 8) {
                if let filename = message.filename {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 26, weight: .regular))
                            .foregroundStyle(Theme.forest.opacity(0.85))
                        Text(filename)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.forest)
                    }
                    .frame(width: 168, height: 112)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Theme.mint)
                    )
                }
                if !message.photoIDs.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(message.photoIDs, id: \.self) { id in
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(model.photos.first { $0.id == id }?.color ?? Theme.mint)
                                .frame(width: 44, height: 44)
                                .overlay {
                                    Image(systemName: "photo")
                                        .foregroundStyle(Theme.forest.opacity(0.75))
                                }
                        }
                    }
                }
                if !message.text.isEmpty {
                    Text(message.text)
                        .font(.system(size: 15.5))
                        .foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Theme.mint)
                        )
                }
            }
        }
    }

    private var mascotImage: Image {
        #if os(iOS)
        let traits = UITraitCollection(displayScale: 1)
        if let uiImage = UIImage(named: "workhorse", in: .main, compatibleWith: traits) {
            return Image(uiImage: uiImage)
        }
        #endif
        return Image("workhorse")
    }

    private var assistantBlock: some View {
        HStack(alignment: .top, spacing: 8) {
            mascotImage
                .resizable()
                .scaledToFill()
                .frame(width: 30, height: 30)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.mint, lineWidth: 1))
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text("Workhorse")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    if message.isStreaming {
                        Text("生成中...")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                    }
                }
                streamingText
                if !message.recipes.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(message.recipes.enumerated()), id: \.element.id) { index, recipe in
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(index + 1).  \(recipe.name)")
                                    .foregroundStyle(Theme.text)
                                Spacer(minLength: 12)
                                Text(recipe.minutes)
                                    .foregroundStyle(Theme.secondary)
                            }
                            .font(.system(size: 15.5))
                        }
                    }
                }
                if message.showsActions {
                    HStack(spacing: 14) {
                        actionIcon("doc.on.doc", label: "コピー") {
                            #if os(iOS)
                            UIPasteboard.general.string = copyText
                            #elseif os(macOS)
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(copyText, forType: .string)
                            #endif
                        }
                        actionIcon("arrow.clockwise", label: "再生成") {
                            model.regenerate()
                        }
                        Spacer()
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Theme.accent)
                                .frame(width: 7, height: 7)
                            Text(String(format: "%.1f tok/s・端末内", thread.tokensPerSecond))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private var streamingText: some View {
        Group {
            if message.isStreaming {
                (Text(message.text) + Text("▋").foregroundStyle(Theme.forest))
            } else {
                Text(message.text)
            }
        }
        .font(.system(size: 15.5))
        .foregroundStyle(Theme.text)
        .lineSpacing(3)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var copyText: String {
        var lines = [message.text]
        for (index, recipe) in message.recipes.enumerated() {
            lines.append("\(index + 1). \(recipe.name) \(recipe.minutes)")
        }
        return lines.joined(separator: "\n")
    }

    private func actionIcon(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
