//
//  DeepSeekConfig.swift
//  iOS 与 watchOS 共用：配置模型 + WatchConnectivity 传输格式
//

import Foundation

struct DeepSeekConfig: Codable, Equatable {
    var apiKey: String
    var model: String
    var temperature: Double
    var systemPrompt: String
    var baseURL: String

    // MARK: - 默认值

    static let defaultBaseURL = "https://api.deepseek.com"

    /// 针对手表屏幕的作答约定：先结论、短句、公式只用 Unicode。
    /// 这是"数学/科学字符能正常显示"的第一道保险：让模型少走 LaTeX。
    static let defaultSystemPrompt = """
    你在 Apple Watch 上作答，屏幕很小。请遵守以下规则：
    1. 先给结论。默认不超过 120 字；确实需要长答时用编号分点，每点单独一行。
    2. 数学与科学公式直接用 Unicode 字符书写，例如 x²、√(a²+b²)、∑、∫、≤、≥、≈、π、Δ、Ω、mol·L⁻¹、c(H⁺)。禁止使用 LaTeX 语法：不要出现 \\frac、\\sqrt、\\cdot、\\times，也不要用 $ 或 \\[ 把公式包起来。
    3. 不使用 Markdown 表格，不输出长代码块。
    4. 默认使用简体中文；用户换成其他语言时跟随。
    """

    static let `default` = DeepSeekConfig(
        apiKey: "",
        model: "deepseek-chat",
        temperature: 1.0,
        systemPrompt: DeepSeekConfig.defaultSystemPrompt,
        baseURL: DeepSeekConfig.defaultBaseURL
    )

    init(apiKey: String, model: String, temperature: Double, systemPrompt: String, baseURL: String) {
        self.apiKey = apiKey
        self.model = model
        self.temperature = temperature
        self.systemPrompt = systemPrompt
        self.baseURL = baseURL
    }

    /// 手写解码：任一字段缺失都不至于让整份配置报废。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        model = try container.decodeIfPresent(String.self, forKey: .model) ?? "deepseek-chat"
        temperature = try container.decodeIfPresent(Double.self, forKey: .temperature) ?? 1.0
        systemPrompt = try container.decodeIfPresent(String.self, forKey: .systemPrompt)
            ?? DeepSeekConfig.defaultSystemPrompt
        baseURL = try container.decodeIfPresent(String.self, forKey: .baseURL)
            ?? DeepSeekConfig.defaultBaseURL
        if model.trimmed.isEmpty { model = "deepseek-chat" }
    }
}

// MARK: - 派生属性

extension DeepSeekConfig {
    var usableKey: String { apiKey.trimmed }

    var ready: Bool { !usableKey.isEmpty }

    var normalizedBaseURL: String {
        var value = baseURL.trimmed
        if value.isEmpty { value = DeepSeekConfig.defaultBaseURL }
        while value.hasSuffix("/") { value.removeLast() }
        return value
    }

    var chatEndpoint: URL? {
        URL(string: normalizedBaseURL + "/chat/completions")
    }
}

// MARK: - WatchConnectivity 传输

extension DeepSeekConfig {
    /// applicationContext / sendMessage 的字典键
    static let syncKey = "deepseek.config"

    /// 属性列表允许的类型：整份配置编码成一个 Data。
    var syncPayload: [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [DeepSeekConfig.syncKey: data]
    }

    static func decode(from context: [String: Any]) -> DeepSeekConfig? {
        guard let data = context[syncKey] as? Data, !data.isEmpty else { return nil }
        return try? JSONDecoder().decode(DeepSeekConfig.self, from: data)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
