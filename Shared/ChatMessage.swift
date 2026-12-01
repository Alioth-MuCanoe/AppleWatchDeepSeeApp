//
//  ChatMessage.swift
//

import Foundation

struct ChatMessage: Identifiable, Equatable {
    enum Role: String {
        case user = "user"
        case assistant = "assistant"
    }

    let id: UUID
    let role: Role
    var text: String
    /// 流式输出中：此时正文按原文显示，不做数学字符转换，避免半截 LaTeX 闪烁。
    var isStreaming: Bool
    var isError: Bool

    init(id: UUID = UUID(), role: Role, text: String, isStreaming: Bool = false, isError: Bool = false) {
        self.id = id
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.isError = isError
    }
}
