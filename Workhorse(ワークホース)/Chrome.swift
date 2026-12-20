import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct TopBar: View {
    @Environment(AppModel.self) private var model

    private var activeModelName: String {
        model.activeModel?.name ?? "モデルを選択"
    }

    var body: some View {
        HStack(spacing: 0) {
            iconButton("line.3.horizontal", label: "メニュー") {
                model.toggleSidebar()
            }
            Spacer(minLength: 8)
            Button {
                model.openModelLibrary()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.liveDot)
                        .frame(width: 8, height: 8)
                    Text(activeModelName)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Theme.forestChip))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("モデル、\(activeModelName)")
            Spacer(minLength: 8)
            iconButton("square.and.pencil", label: "新しいチャット") {
                model.startNewChat()
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 12)
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 36)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct WelcomeHero: View {
    var body: some View {
        VStack(spacing: 14) {
            Image("workhorse")
                .resizable()
                .scaledToFill()
                .frame(width: 108, height: 108)
                .clipShape(RoundedRectangle(cornerRadius: 108 * 0.24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 108 * 0.24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.72), lineWidth: 2)
                }
                .padding(.top, 6)
            Text("今日は何を手伝う？")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)
            Text("会話も画像も、この端末の中だけで処理します。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 18)
            HStack(spacing: 8) {
                heroPill("オフラインで動作")
                heroPill("画像対応")
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 22)
    }

    private func heroPill(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.forest)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.pill))
    }
}

struct SuggestionList: View {
    @Environment(AppModel.self) private var model

    private let items: [(icon: String, title: String)] = [
        ("photo", "写真の中身を説明して"),
        ("envelope", "メールの下書きを作って"),
        ("chevron.left.forwardslash.chevron.right", "このコードを読み解いて"),
        ("checklist", "旅の持ち物リストを作って")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("試してみる")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, 6)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    Button {
                        model.draft = item.title
                        model.send()
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: item.icon)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(Theme.forest)
                                .frame(width: 26)
                            Text(item.title)
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.text)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.secondary.opacity(0.7))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                    }
                    .buttonStyle(.plain)
                    if index < items.count - 1 {
                        Rectangle()
                            .fill(Theme.hairline)
                            .frame(height: 1)
                            .padding(.leading, 56)
                    }
                }
            }
            .softCard()
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct AttachmentHero: View {
    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 12)
            MascotView(side: 84, onGreen: false)
            Text("画像は端末の外に送られません")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.secondary)
            Spacer(minLength: 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ComposerBar: View {
    @Environment(AppModel.self) private var model
    var showsStatus: Bool

    private var attaching: Bool { model.attachmentsOpen }
    private var inChat: Bool { model.activeThread != nil }

    var body: some View {
        VStack(spacing: 8) {
            if let thread = model.activeThread, !attaching {
                StatsCapsule(thread: thread) {
                    model.openMonitor()
                }
                .padding(.horizontal, 16)
            }

            composerCard
                .padding(.horizontal, 14)

            if attaching {
                AttachmentPanel()
            } else if showsStatus {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 7, height: 7)
                    Text("端末内で処理・通信なし")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.bottom, 4)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, attaching ? 0 : 6)
    }

    private var composerCard: some View {
        Group {
            if attaching {
                attachingComposer
            } else if inChat {
                chatComposer
            } else {
                welcomeComposer
            }
        }
        .softCard(radius: 24)
    }

    private var welcomeComposer: some View {
        VStack(alignment: .leading, spacing: 8) {
            promptField
                .padding(.top, 12)
                .padding(.horizontal, 16)
            HStack(spacing: 8) {
                plusButton
                Spacer()
                Image(systemName: "mic")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 36, height: 36)
                    .accessibilityLabel("音声入力")
                sendOrStop
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
    }

    private var chatComposer: some View {
        HStack(spacing: 10) {
            plusButton
            promptField
            sendOrStop
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private var attachingComposer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                if !model.selectedPhotoIDs.isEmpty {
                    HStack(spacing: 10) {
                        ForEach(model.selectedPhotoIDs, id: \.self) { id in
                            photoThumb(id)
                        }
                    }
                }
                promptField
            }
            sendOrStop
                .padding(.bottom, 2)
        }
        .padding(12)
    }

    private var promptField: some View {
        @Bindable var model = model
        return TextField(model.composerPlaceholder, text: $model.draft, axis: .vertical)
            .lineLimit(1...4)
            .font(.system(size: 16))
            .foregroundStyle(Theme.text)
            .onSubmit { model.send() }
    }

    private var plusButton: some View {
        Button {
            model.toggleAttachments()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Theme.text.opacity(0.8))
                .frame(width: 36, height: 36)
                .background(Circle().stroke(Theme.secondary.opacity(0.35), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("添付")
    }

    private var sendOrStop: some View {
        Group {
            if model.activeThread?.isGenerating == true && !attaching {
                Button {
                    model.stopGenerating()
                } label: {
                    ZStack {
                        Circle().fill(Theme.ink)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                    }
                    .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("停止")
            } else {
                let enabled = model.canSend
                let hasPhotos = !model.selectedPhotoIDs.isEmpty
                Button {
                    model.send()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(
                                enabled
                                    ? (hasPhotos ? Theme.sendRed : Theme.forest)
                                    : Color(white: 0.78)
                            )
                        )
                        .shadow(color: hasPhotos && enabled ? Theme.sendRed.opacity(0.35) : .clear, radius: 8, y: 3)
                }
                .buttonStyle(.plain)
                .disabled(!enabled)
                .accessibilityLabel("送信")
            }
        }
    }

    private func photoThumb(_ id: Int) -> some View {
        let color = model.photos.first { $0.id == id }?.color ?? Theme.mint
        return ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color)
                .frame(width: 54, height: 54)
                .overlay {
                    Image(systemName: "photo")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Theme.forest.opacity(0.8))
                }
            Button {
                model.togglePhoto(id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 16, height: 16)
                    .background(Circle().fill(Color.black.opacity(0.55)))
            }
            .buttonStyle(.plain)
            .offset(x: 5, y: -5)
            .accessibilityLabel("写真を外す")
        }
        .padding(.top, 6)
        .padding(.trailing, 4)
    }
}

struct StatsCapsule: View {
    var thread: ChatThread
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 7, height: 7)
                HStack(spacing: 4) {
                    Text("メモリ")
                        .foregroundStyle(Theme.secondary)
                    Text(Theme.gb(thread.memoryGB))
                        .foregroundStyle(Theme.text)
                        .fontWeight(.semibold)
                }
                miniBar(fraction: thread.memoryGB / 8)
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(width: 1, height: 16)
                HStack(spacing: 4) {
                    Text("CPU")
                        .foregroundStyle(Theme.secondary)
                    Text("\(thread.cpuPercent)%")
                        .foregroundStyle(Theme.text)
                        .fontWeight(.semibold)
                }
                miniBar(fraction: Double(thread.cpuPercent) / 100)
                Spacer(minLength: 4)
                HStack(spacing: 2) {
                    Text("詳細")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(Theme.secondary)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Color.white)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.black.opacity(0.05), lineWidth: 1))
            .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func miniBar(fraction: Double) -> some View {
        Capsule()
            .fill(Color(white: 0.90))
            .frame(width: 36, height: 5)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: 36 * min(1, max(0.08, fraction)))
            }
    }
}

struct AttachmentPanel: View {
    @Environment(AppModel.self) private var model
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetGrabber()
                .frame(maxWidth: .infinity)
            HStack(alignment: .center) {
                Text("添付")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text(model.activeModel?.supportsImage == true ? "このモデルは画像対応" : "このモデルはテキストのみ")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.forest)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.mint.opacity(0.85)))
            }
            .padding(.horizontal, 20)

            HStack(spacing: 10) {
                ForEach(AttachmentSource.allCases) { source in
                    sourceButton(source)
                }
            }
            .padding(.horizontal, 16)

            HStack {
                Text("最近の写真")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                Spacer()
                if !model.selectedPhotoIDs.isEmpty {
                    Text("\(model.selectedPhotoIDs.count)枚を選択中")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.forest)
                }
            }
            .padding(.horizontal, 20)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(model.photos) { photo in
                    photoCell(photo)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .fill(Color.white)
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: .black.opacity(0.06), radius: 16, y: -4)
        )
    }

    private func sourceButton(_ source: AttachmentSource) -> some View {
        let selected = model.attachmentSource == source
        return Button {
            model.attachmentSource = source
        } label: {
            VStack(spacing: 6) {
                Image(systemName: source.symbol)
                    .font(.system(size: 20, weight: .medium))
                Text(source.rawValue)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(selected ? Theme.forest : Theme.text.opacity(0.8))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selected ? Theme.mint : Color(white: 0.97))
            )
        }
        .buttonStyle(.plain)
    }

    private func photoCell(_ photo: LibraryPhoto) -> some View {
        let order = model.selectedPhotoIDs.firstIndex(of: photo.id).map { $0 + 1 }
        return Button {
            model.togglePhoto(photo.id)
        } label: {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(photo.color)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if order != nil {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Theme.forest, lineWidth: 2.5)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if let order {
                        Text("\(order)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(Theme.forest))
                            .padding(5)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(order == nil ? "写真" : "写真、\(order!)番目")
    }
}

extension View {
    func hideKeyboard() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #elseif os(macOS)
        NSApp.keyWindow?.makeFirstResponder(nil)
        #endif
    }
}
