//
//  ChatView.swift
//  watchOS 主界面：对话列表 + 一行输入框（点击后用手表键盘/涂写/听写输入）
//

import SwiftUI

@MainActor
struct ChatView: View {

    @StateObject private var model = ChatViewModel()
    @ObservedObject private var link = WatchLink.shared

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if link.config.ready == false {
                    syncBanner
                }
                conversation
                composer
            }
            .navigationTitle("DeepSeek")
            .toolbar {
                ToolbarItem {
                    Button {
                        model.clear()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .disabled(model.messages.isEmpty || model.isStreaming)
                }
            }
        }
        .task {
            WatchLink.shared.activate()
            if WatchLink.shared.config.ready == false {
                WatchLink.shared.requestConfigFromPhone()
            }
        }
    }

    // MARK: - 未同步提示

    private var syncBanner: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("尚未同步 API Key")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.orange)
            Text(link.phoneReachable ? "请在 iPhone 端保存后自动送达。" : "请让 iPhone 与手表保持连接。")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.orange.opacity(0.12))
    }

    // MARK: - 对话列表

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if model.messages.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("问点什么？")
                                .font(.system(size: 14, weight: .semibold))
                            Text("支持打字、涂写、听写。公式按 Unicode 显示。")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                    }

                    ForEach(model.messages) { message in
                        MessageBubble(message: message)
                            .equatable()
                            .id(message.id)
                    }

                    if let errorText = model.errorText {
                        Text(errorText)
                            .font(.system(size: 11))
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
            }
            .defaultScrollAnchor(.bottom)
            .onChange(of: model.messages.count) { _, _ in
                guard let last = model.messages.last else { return }
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    // MARK: - 输入区

    private var composer: some View {
        HStack(spacing: 6) {
            TextField("问点什么", text: $model.draft)
                .submitLabel(.send)
                .onSubmit {
                    model.send()
                }
                .disabled(model.isStreaming)

            if model.isStreaming {
                Button {
                    model.stop()
                } label: {
                    Image(systemName: "stop.circle.fill")
                        .font(.system(size: 18))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.orange)
            } else {
                Button {
                    model.send()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 18))
                }
                .buttonStyle(.plain)
                .disabled(model.canSend == false)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.18))
    }
}

// MARK: - 气泡

/// 只在自己的内容变化时重绘：流式输出时不会让整列富文本跟着重新解析。
struct MessageBubble: View, Equatable {
    let message: ChatMessage

    static func == (lhs: MessageBubble, rhs: MessageBubble) -> Bool {
        lhs.message == rhs.message
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(message.role == .user ? "你" : "DeepSeek")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            if message.isStreaming {
                if message.text.isEmpty {
                    Text("思考中…")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                } else {
                    Text(message.text)
                        .font(.system(size: 14))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if message.isError {
                Text(message.text)
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                RichTextView(raw: message.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(background)
    }

    private var background: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(message.role == .user ? Color.accentColor.opacity(0.30) : Color.gray.opacity(0.20))
    }
}
