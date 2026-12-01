//
//  APIClient.swift
//  DeepSeek Chat Completions：流式 + 一次性，两种模式共用一份请求构造
//

import Foundation

struct ChatTurn: Codable, Equatable {
    let role: String
    let content: String

    init(role: String, content: String) {
        self.role = role
        self.content = content
    }
}

enum APIClientError: LocalizedError {
    case missingAPIKey
    case invalidEndpoint
    case badStatus(Int, String)
    case emptyResponse
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "尚未填写 API Key。请在 iPhone 端填写后同步到手表。"
        case .invalidEndpoint:
            return "接口地址无效，请检查 iPhone 端的服务器地址设置。"
        case .badStatus(let code, let detail):
            let text = detail.trimmed
            if text.isEmpty { return "接口返回状态码 \(code)。" }
            let snippet = text.count > 180 ? String(text.prefix(180)) + "…" : text
            return "接口返回状态码 \(code)。\(snippet)"
        case .emptyResponse:
            return "接口没有返回内容，请重试一次。"
        case .network(let message):
            return "网络异常：\(message)"
        }
    }
}

final class DeepSeekClient {
    static let shared = DeepSeekClient()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 180
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    // MARK: - 请求体 / 响应体

    private struct RequestBody: Encodable {
        let model: String
        let messages: [ChatTurn]
        let stream: Bool
        let temperature: Double
    }

    private struct StreamChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta?
        }
        let choices: [Choice]
    }

    private struct FullResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message?
        }
        let choices: [Choice]
    }

    // MARK: - 请求构造

    private func makeRequest(config: DeepSeekConfig, turns: [ChatTurn], stream: Bool) throws -> URLRequest {
        guard config.ready else { throw APIClientError.missingAPIKey }
        guard let endpoint = config.chatEndpoint else { throw APIClientError.invalidEndpoint }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.usableKey)", forHTTPHeaderField: "Authorization")
        request.setValue(stream ? "text/event-stream" : "application/json", forHTTPHeaderField: "Accept")
        let body = RequestBody(
            model: config.model,
            messages: turns,
            stream: stream,
            temperature: config.temperature
        )
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    // MARK: - 流式对话

    /// 产出增量文本；调用方取消 Task 时会同时结束底层连接。
    func stream(config: DeepSeekConfig, turns: [ChatTurn]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task { [session = self.session] in
                do {
                    let request = try self.makeRequest(config: config, turns: turns, stream: true)
                    let (bytes, response) = try await session.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw APIClientError.emptyResponse
                    }
                    guard http.statusCode == 200 else {
                        var data = Data()
                        for try await byte in bytes { data.append(byte) }
                        throw self.makeStatusError(status: http.statusCode, data: data)
                    }

                    var received = ""
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload.isEmpty { continue }
                        if payload == "[DONE]" { break }
                        guard let data = payload.data(using: .utf8),
                              let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data),
                              let delta = chunk.choices.first?.delta?.content,
                              delta.isEmpty == false else { continue }
                        received += delta
                        continuation.yield(delta)
                    }
                    if received.isEmpty { throw APIClientError.emptyResponse }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    // MARK: - 一次性对话（iPhone 端测试连接用）

    func complete(config: DeepSeekConfig, turns: [ChatTurn]) async throws -> String {
        let request = try makeRequest(config: config, turns: turns, stream: false)
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw APIClientError.emptyResponse
            }
            guard http.statusCode == 200 else {
                throw makeStatusError(status: http.statusCode, data: data)
            }
            guard let decoded = try? JSONDecoder().decode(FullResponse.self, from: data),
                  let content = decoded.choices.first?.message?.content,
                  content.trimmed.isEmpty == false else {
                throw APIClientError.emptyResponse
            }
            return content
        } catch let error as APIClientError {
            throw error
        } catch let error as URLError {
            throw APIClientError.network(error.localizedDescription)
        }
    }

    // MARK: - 错误整理

    private func makeStatusError(status: Int, data: Data) -> APIClientError {
        var detail = String(data: data, encoding: .utf8) ?? ""
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = object["error"] as? [String: Any],
           let message = error["message"] as? String {
            detail = message
        }
        switch status {
        case 401:
            detail = "API Key 无效或已过期。" + detail
        case 402:
            detail = "账户余额不足。" + detail
        case 429:
            detail = "请求过于频繁，请稍后重试。" + detail
        default:
            break
        }
        return .badStatus(status, detail)
    }
}
