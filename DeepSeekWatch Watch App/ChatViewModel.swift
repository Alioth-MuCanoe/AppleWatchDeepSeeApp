//
//  ChatViewModel.swift
//

import Foundation

@MainActor
final class ChatViewModel: ObservableObject {

    @Published private(set) var messages: [ChatMessage] = []
    @Published var draft = ""
    @Published private(set) var isStreaming = false
    @Published private(set) var errorText: String?

    private let client = DeepSeekClient.shared
    private var currentTask: Task<Void, Never>?

    var canSend: Bool {
        draft.trimmed.isEmpty == false && isStreaming == false
    }

    // MARK: - 发送

    func send() {
        guard canSend else { return }

        let config = WatchLink.shared.config
        guard config.ready else {
            // 先把话说清楚，再清空输入框——别把用户刚打的字吞掉
            errorText = "尚未同步 API Key。请在 iPhone 端填写后保存，再回到手表重试。"
            return
        }

        let text = draft.trimmed
        draft = ""
        errorText = nil
        messages.append(ChatMessage(role: .user, text: text))

        var turns: [ChatTurn] = []
        if config.systemPrompt.trimmed.isEmpty == false {
            turns.append(ChatTurn(role: "system", content: config.systemPrompt))
        }
        var history: [ChatTurn] = []
        for message in messages where message.isStreaming == false && message.isError == false {
            history.append(ChatTurn(role: message.role.rawValue, content: message.text))
        }
        // 系统提示词单独保留，只截断对话历史
        turns.append(contentsOf: history.suffix(11))

        let placeholder = ChatMessage(role: .assistant, text: "", isStreaming: true)
        messages.append(placeholder)
        let placeholderID = placeholder.id

        isStreaming = true
        currentTask = Task { [weak self] in
            guard let self else { return }
            await self.run(config: config, turns: turns, placeholderID: placeholderID)
        }
    }

    func stop() {
        currentTask?.cancel()
    }

    func clear() {
        currentTask?.cancel()
        currentTask = nil
        messages.removeAll()
        errorText = nil
        isStreaming = false
    }

    // MARK: - 流式接收

    private func run(config: DeepSeekConfig, turns: [ChatTurn], placeholderID: UUID) async {
        var buffer = ""

        do {
            var wasCancelled = false
            for try await delta in client.stream(config: config, turns: turns) {
                if Task.isCancelled {
                    wasCancelled = true
                    break
                }
                buffer += delta
                update(id: placeholderID, text: buffer, streaming: true, isError: false)
            }
            if wasCancelled {
                update(id: placeholderID,
                       text: buffer.isEmpty ? "已停止。" : buffer,
                       streaming: false,
                       isError: false)
            } else if buffer.trimmed.isEmpty {
                update(id: placeholderID, text: "没有收到内容，请再试一次。", streaming: false, isError: true)
            } else {
                update(id: placeholderID, text: buffer, streaming: false, isError: false)
            }
        } catch is CancellationError {
            update(id: placeholderID,
                   text: buffer.isEmpty ? "已停止。" : buffer,
                   streaming: false,
                   isError: false)
        } catch {
            let message = error.localizedDescription
            if buffer.trimmed.isEmpty {
                update(id: placeholderID, text: message, streaming: false, isError: true)
            } else {
                update(id: placeholderID, text: buffer + "\n\n（中断：\(message)）", streaming: false, isError: false)
            }
        }

        isStreaming = false
        currentTask = nil
    }

    private func update(id: UUID, text: String, streaming: Bool, isError: Bool) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        var copy = messages
        copy[index].text = text
        copy[index].isStreaming = streaming
        copy[index].isError = isError
        messages = copy
    }
}
