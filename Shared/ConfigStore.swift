//
//  ConfigStore.swift
//  iOS 与 watchOS 共用：配置持久化（Keychain 优先，UserDefaults 兜底）
//

import Foundation
import Security

final class ConfigStore {
    static let shared = ConfigStore()

    private let service: String
    private let account = "deepseek-config"
    private let fallbackKey = "deepseek.config.json"
    private let queue = DispatchQueue(label: "deepseek.config.store")

    private init() {
        let bundleID = Bundle.main.bundleIdentifier ?? "DeepSeekWatch"
        service = bundleID + ".config"
    }

    func load() -> DeepSeekConfig? {
        queue.sync { () -> DeepSeekConfig? in
            if let data = Keychain.read(service: service, account: account),
               let config = try? JSONDecoder().decode(DeepSeekConfig.self, from: data) {
                return config
            }
            if let data = UserDefaults.standard.data(forKey: fallbackKey),
               let config = try? JSONDecoder().decode(DeepSeekConfig.self, from: data) {
                return config
            }
            return nil
        }
    }

    func save(_ config: DeepSeekConfig) {
        guard let data = try? JSONEncoder().encode(config) else { return }
        queue.sync {
            // 主存储：Keychain。写失败（极少见）时才退回 UserDefaults。
            if Keychain.write(data: data, service: service, account: account) == false {
                UserDefaults.standard.set(data, forKey: fallbackKey)
            }
        }
    }

    func clear() {
        queue.sync {
            Keychain.remove(service: service, account: account)
            UserDefaults.standard.removeObject(forKey: fallbackKey)
        }
    }
}

// MARK: - Keychain

private enum Keychain {
    @discardableResult
    static func write(data: Data, service: String, account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)

        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    static func read(service: String, account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    static func remove(service: String, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
