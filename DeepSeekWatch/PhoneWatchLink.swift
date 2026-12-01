//
//  PhoneWatchLink.swift
//  iOS 侧：把 API Key / 模型配置推送到手表
//

import Foundation
import WatchConnectivity

final class PhoneWatchLink: NSObject, ObservableObject {

    static let shared = PhoneWatchLink()

    @Published private(set) var statusText = "尚未与手表通信"
    @Published private(set) var watchAppInstalled = false
    @Published private(set) var watchReachable = false
    @Published private(set) var lastSync: Date?

    private var pendingConfig: DeepSeekConfig?

    func activate() {
        guard WCSession.isSupported() else {
            statusText = "本机不支持与手表通信"
            return
        }
        let session = WCSession.default
        session.delegate = self
        if session.activationState == .activated {
            refreshStatus(session)
        } else {
            session.activate()
        }
    }

    /// 写入 applicationContext：手表 App 没开也会在下次启动时收到。
    func push(_ config: DeepSeekConfig) {
        guard WCSession.isSupported() else {
            statusText = "本机不支持与手表通信"
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            pendingConfig = config
            statusText = "等待与手表建立连接"
            return
        }

        do {
            try session.updateApplicationContext(config.syncPayload)
            lastSync = Date()
        } catch {
            pendingConfig = config
            statusText = "同步失败，稍后自动重试"
        }

        if session.isReachable {
            session.sendMessage(config.syncPayload, replyHandler: nil, errorHandler: nil)
            statusText = "已发送到手表"
        }
        refreshStatus(session)
    }

    private func refreshStatus(_ session: WCSession) {
        watchAppInstalled = session.isWatchAppInstalled
        watchReachable = session.isReachable
        guard session.activationState == .activated else {
            statusText = "正在连接手表…"
            return
        }
        if session.isReachable {
            statusText = "手表在线，配置已同步"
        } else if session.isWatchAppInstalled {
            statusText = "手表未唤醒，配置会在其打开时送达"
        } else {
            statusText = "尚未在手表上安装本应用"
        }
    }
}

extension PhoneWatchLink: WCSessionDelegate {

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        DispatchQueue.main.async {
            self.refreshStatus(session)
            if activationState == .activated, let config = self.pendingConfig {
                self.pendingConfig = nil
                self.push(config)
            }
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {
        DispatchQueue.main.async {
            self.refreshStatus(session)
        }
    }

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.refreshStatus(session)
            if session.isReachable, let config = self.pendingConfig {
                self.pendingConfig = nil
                self.push(config)
            }
        }
    }

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        if message["command"] as? String == "requestConfig" {
            let config = ConfigStore.shared.load() ?? DeepSeekConfig.default
            replyHandler(config.syncPayload)
        } else {
            replyHandler([:])
        }
    }
}
