import SwiftUI

struct ModelLibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var pendingDeletion: LocalModel?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                Text("モデル")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button {
                    model.closeModelLibrary()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Color(white: 0.93)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("閉じる")
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    storageCard
                    filterRow
                    if !model.installedModels.isEmpty {
                        sectionTitle("この端末のモデル")
                        modelCard(model.installedModels, installed: true)
                    }
                    if !model.availableModels.isEmpty {
                        sectionTitle("追加できるモデル")
                        modelCard(model.availableModels, installed: false)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .alert(
            pendingDeletion.map { "「\($0.name)」を削除しますか？" } ?? "",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            presenting: pendingDeletion
        ) { target in
            Button("削除", role: .destructive) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    model.deleteModel(target.id)
                }
                pendingDeletion = nil
            }
            Button("キャンセル", role: .cancel) {
                pendingDeletion = nil
            }
        } message: { target in
            if target.isCustom {
                Text("端末からカスタムモデルファイル（\(Theme.gb(target.sizeGB))）を削除します。この操作は取り消せません。")
            } else {
                Text("端末からモデルファイル（\(Theme.gb(target.sizeGB))）を削除します。必要に応じて後から再ダウンロードできます。")
            }
        }
    }

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ストレージ")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.8))
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "internaldrive")
                        .font(.system(size: 11, weight: .semibold))
                    Text("すべて端末内に保存")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Color.white.opacity(0.92))
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Theme.gb(model.usedGB))
                    .font(.system(size: 28, weight: .bold))
                Text("使用中・空き \(Theme.gb(model.freeGB))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
            .foregroundStyle(.white)
            GeometryReader { proxy in
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Color(red: 0.62, green: 0.86, blue: 0.75))
                            .frame(width: max(8, proxy.size.width * model.usedFraction))
                    }
            }
            .frame(height: 7)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.forest)
        )
    }

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ModelFilter.allCases) { item in
                    let selected = model.filter == item
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            model.filter = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(selected ? Color.white : Theme.text)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(selected ? Theme.forest : Color.white)
                            )
                            .overlay(
                                Capsule().stroke(selected ? Color.clear : Color.black.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.secondary)
            .padding(.top, 4)
            .padding(.leading, 4)
    }

    private func modelCard(_ items: [LocalModel], installed: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 8) {
                    Button {
                        if installed {
                            model.activateModel(item.id)
                        } else {
                            model.obtainModel(item.id)
                        }
                    } label: {
                        modelRow(item)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if installed {
                        Button {
                            pendingDeletion = item
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.sendRed)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Theme.sendRed.opacity(0.10)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(item.name)を削除")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                if index < items.count - 1 {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                        .padding(.leading, 68)
                }
            }
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
    }

    private func modelRow(_ item: LocalModel) -> some View {
        HStack(alignment: .center, spacing: 12) {
            icon(for: item)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(item.detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.secondary)
                if let progress = item.downloadProgress {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(Color(white: 0.90))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Theme.accent)
                                    .frame(width: max(6, proxy.size.width * progress))
                            }
                    }
                    .frame(height: 5)
                    .padding(.top, 6)
                }
            }
            Spacer(minLength: 8)
            status(for: item)
        }
    }

    private func icon(for item: LocalModel) -> some View {
        let downloading = item.downloadProgress != nil
        return RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(item.isActive ? Theme.forest : (downloading ? Theme.mint : Color(white: 0.95)))
            .frame(width: 42, height: 42)
            .overlay {
                Image(systemName: downloading ? "arrow.down" : "cpu")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(item.isActive ? Color.white : Theme.forest)
            }
    }

    @ViewBuilder
    private func status(for item: LocalModel) -> some View {
        if item.isActive {
            HStack(spacing: 4) {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                Text("使用中")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(Theme.accent)
        } else if item.isOnDevice {
            badge("保存済み", fill: Color(white: 0.94), foreground: Theme.secondary)
        } else if let progress = item.downloadProgress {
            Text("\(Int((progress * 100).rounded()))%")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.accent)
                .monospacedDigit()
        } else {
            badge("入手", fill: Theme.mint, foreground: Theme.forest)
        }
    }

    private func badge(_ title: String, fill: Color, foreground: Color) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(fill))
    }
}
