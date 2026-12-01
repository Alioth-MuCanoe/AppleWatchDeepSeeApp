//
//  PhoneContentView.swift
//  iPhone 端：填写 API Key、选择模型，一键同步到 Apple Watch
//

import Foundation
import SwiftUI

@MainActor
struct PhoneContentView: View {

    private enum TestResult {
        case success(String)
        case failure(String)
    }

    @ObservedObject private var link = PhoneWatchLink.shared
    @Environment(\.scenePhase) private var scenePhase

    @State private var apiKey = ""
    @State private var model = "deepseek-chat"
    @State private var temperature = 1.0
    @State private var baseURL = DeepSeekConfig.defaultBaseURL
    @State private var systemPrompt = DeepSeekConfig.defaultSystemPrompt
    @State private var revealsKey = false
    @State private var loaded = false
    @State private var savedHint: String?
    @State private var testRunning = false
    @State private var testResult: TestResult?

    var body: some View {
        NavigationStack {
            Form {
                keySection
                modelSection
                syncSection
                testSection
                advancedSection
            }
            .navigationTitle("DeepSeek 手表版")
            .task {
                loadIfNeeded()
                PhoneWatchLink.shared.activate()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    persist()
                }
            }
        }
    }

    // MARK: - API Key

    private var keySection: some View {
        Section {
            HStack(spacing: 8) {
                if revealsKey {
                    TextField("sk-…", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                } else {
                    SecureField("sk-…", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                }
                Button {
                    revealsKey.toggle()
                } label: {
                    Image(systemName: revealsKey ? "eye.slash" : "eye")
                }
                .buttonStyle(.borderless)
            }
        } header: {
            Text("API Key")
        } footer: {
            Text("Key 存放在本机钥匙串，通过 WatchConnectivity 的加密通道同步给手表，不经过任何第三方服务器。")
                .font(.footnote)
        }
    }

    // MARK: - 模型

    private var modelSection: some View {
        Section {
            Picker("模型", selection: $model) {
                Text("deepseek-chat").tag("deepseek-chat")
                Text("deepseek-reasoner").tag("deepseek-reasoner")
            }
            .pickerStyle(.inline)
            .labelsHidden()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("随机性")
                    Spacer()
                    Text(String(format: "%.1f", temperature))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Slider(value: $temperature, in: 0...2, step: 0.1)
            }
        } header: {
            Text("模型")
        } footer: {
            Text("deepseek-reasoner 会先推理再作答，手表上等待时间略长；日常问答用 deepseek-chat 即可。")
                .font(.footnote)
        }
    }

    // MARK: - 同步

    private var syncSection: some View {
        Section {
            Button {
                saveAndSync()
            } label: {
                Label("保存并同步到手表", systemImage: "applewatch.radiowaves.left.and.right")
            }
            .buttonStyle(.borderedProminent)

            LabeledContent("连接状态") {
                Text(link.statusText)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.secondary)
            }

            if let lastSync = link.lastSync {
                LabeledContent("上次推送") {
                    Text(lastSync, style: .time)
                        .foregroundStyle(.secondary)
                }
            }

            if let savedHint {
                Text(savedHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("同步到 Apple Watch")
        } footer: {
            Text("手表端打开 App 时会自动接收；若手表没唤醒，配置会在它下次启动时送达。")
                .font(.footnote)
        }
    }

    // MARK: - 测试

    private var testSection: some View {
        Section {
            Button {
                Task { await runTest() }
            } label: {
                if testRunning {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在请求…")
                    }
                } else {
                    Label("测试连接", systemImage: "bolt.horizontal.circle")
                }
            }
            .disabled(testRunning || apiKey.trimmed.isEmpty)

            if let testResult {
                switch testResult {
                case .success(let reply):
                    VStack(alignment: .leading, spacing: 4) {
                        Text("连接成功")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.green)
                        Text(reply)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                case .failure(let message):
                    VStack(alignment: .leading, spacing: 4) {
                        Text("请求失败")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.red)
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("诊断")
        } footer: {
            Text("测试会在本机直接调用一次接口，确认 Key 与网络可用。")
                .font(.footnote)
        }
    }

    // MARK: - 高级

    private var advancedSection: some View {
        Section {
            DisclosureGroup("自定义系统提示词") {
                TextEditor(text: $systemPrompt)
                    .font(.footnote.monospaced())
                    .frame(minHeight: 160)
            }
            DisclosureGroup("服务器地址") {
                TextField("https://api.deepseek.com", text: $baseURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .font(.footnote.monospaced())
            }
        } header: {
            Text("高级")
        } footer: {
            Text("默认提示词已要求模型用 Unicode 书写公式，手表端会在此基础上再做一次 LaTeX 转换兜底。")
                .font(.footnote)
        }
    }

    // MARK: - 逻辑

    private func currentConfig() -> DeepSeekConfig {
        DeepSeekConfig(
            apiKey: apiKey.trimmed,
            model: model,
            temperature: temperature,
            systemPrompt: systemPrompt,
            baseURL: baseURL.trimmed.isEmpty ? DeepSeekConfig.defaultBaseURL : baseURL.trimmed
        )
    }

    private func loadIfNeeded() {
        guard loaded == false else { return }
        loaded = true
        guard let config = ConfigStore.shared.load() else { return }
        apiKey = config.apiKey
        model = config.model
        temperature = config.temperature
        baseURL = config.baseURL
        systemPrompt = config.systemPrompt
    }

    private func persist() {
        let config = currentConfig()
        ConfigStore.shared.save(config)
        // 切到后台时也推一次，用户改完 Key 直接锁屏/切走也不会漏同步
        PhoneWatchLink.shared.push(config)
    }

    private func saveAndSync() {
        let config = currentConfig()
        ConfigStore.shared.save(config)
        PhoneWatchLink.shared.push(config)
        savedHint = apiKey.trimmed.isEmpty ? "已保存，但 API Key 为空，手表端暂时无法对话。" : "已保存并推送到手表。"
    }

    private func runTest() async {
        guard testRunning == false else { return }
        testRunning = true
        testResult = nil
        let config = currentConfig()
        ConfigStore.shared.save(config)
        do {
            let reply = try await DeepSeekClient.shared.complete(
                config: config,
                turns: [ChatTurn(role: "user", content: "只回复四个字：连接成功")]
            )
            testResult = .success(reply.trimmed)
        } catch {
            testResult = .failure(error.localizedDescription)
        }
        testRunning = false
    }
}
