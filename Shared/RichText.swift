//
//  RichText.swift
//  Markdown 轻量化 + AttributedString 装配。
//  手表屏幕小，只保留加粗、列表符号、行内代码，标题降级为加粗。
//

import Foundation

enum RichText {

    static func attributed(_ raw: String) -> AttributedString {
        let prepared = prepare(raw)
        var options = AttributedString.MarkdownParsingOptions()
        options.interpretedSyntax = .inlineOnlyPreservingWhitespace
        if let attributed = try? AttributedString(markdown: prepared, options: options) {
            return attributed
        }
        return AttributedString(stringLiteral: prepared)
    }

    /// 先做数学字符归一，再按行做 Markdown 精简。
    static func prepare(_ raw: String) -> String {
        let normalized = MathUnicode.render(raw)
        var lines: [String] = []

        for rawLine in normalized.components(separatedBy: "\n") {
            let content = rawLine.trimmingCharacters(in: .whitespaces)
            if content.isEmpty {
                lines.append("")
                continue
            }
            if content.hasPrefix("#### ") || content.hasPrefix("### ")
                || content.hasPrefix("## ") || content.hasPrefix("# ") {
                var title = content
                while title.hasPrefix("#") { title.removeFirst() }
                lines.append("**" + escapeInline(title.trimmed) + "**")
            } else if content.hasPrefix("- ") || content.hasPrefix("* ")
                || content.hasPrefix("+ ") || content.hasPrefix("• ") {
                lines.append("• " + String(content.dropFirst(2)))
            } else if content.hasPrefix("> ") {
                lines.append(String(content.dropFirst(2)))
            } else if content == "---" || content == "***" || content == "___" {
                lines.append("————")
            } else {
                lines.append(content)
            }
        }

        var text = lines.joined(separator: "\n")
        // 数学里的乘号在 Markdown 中会被当成斜体标记，顺手换掉
        text = text.replacingOccurrences(of: " * ", with: " × ")
        return text
    }

    private static func escapeInline(_ text: String) -> String {
        text.replacingOccurrences(of: "*", with: "\\*")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}
