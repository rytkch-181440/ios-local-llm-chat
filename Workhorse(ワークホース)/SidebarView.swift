import SwiftUI

struct SidebarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image("workhorse")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 36 * 0.24, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 36 * 0.24, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.72), lineWidth: 1)
                        }
                    Text("Workhorse")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                }
                Button {
                    model.startNewChat()
                } label: {
                    Text("新しいチャット")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(Color(red: 235 / 255, green: 236 / 255, blue: 238 / 255)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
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

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(model.sections, id: \.title) { section in
                        Text(section.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 18)
                            .padding(.top, 16)
                            .padding(.bottom, 4)
                        ForEach(section.threads) { thread in
                            let selected = thread.id == model.activeThreadID
                            Button {
                                model.selectThread(thread.id)
                            } label: {
                                Text(thread.title)
                                    .font(.system(size: 16, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? Theme.forest : Theme.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 11)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(selected ? Theme.selectedRow : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 8)
                        }
                    }
                }
                .padding(.bottom, 12)
            }

            VStack(alignment: .leading, spacing: 4) {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.bottom, 8)
                HStack(spacing: 10) {
                    Toggle(isOn: Bindable(model).offlineOnly) {
                        EmptyView()
                    }
                    .labelsHidden()
                    .tint(Theme.accent)
                    Text("通信を完全にオフ")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)

                HStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                    Text("設定")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }
            .padding(.bottom, 8)
        }
        .frame(maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
    }
}
