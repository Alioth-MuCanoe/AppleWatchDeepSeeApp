//
//  WatchLink.swift
//  watchOS 侧：接收 iPhone 同步过来的 API Key / 模型配置，并落盘
//

import Foundation
import WatchConnectivity

final class WatchLink: NSObject, ObservableObject {

    static let shared = WatchLink()

    @Published private(set) var config: DeepSeekConfig
    @Published private(set) var phoneReachable = false
    @Published private(set) var lastUpdate: Date?

    private var requesting = false

    override init() {
        config = ConfigStore.shared.load() ?? DeepSeekConfig.default
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState == .activated {
            apply(session.receivedApplicationContext)
            phoneReachable = session.isReachable
        } else {
            session.activate()
        }
    }

    /// 手表本地还没有 Key 时，向 iPhone 主动要一次。
    func requestConfigFromPhone() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable, requesting == false else { return }
        requesting = true
        session.sendMessage(["command": "requestConfig"], replyHandler: { [weak self] reply in
            DispatchQueue.main.async {
                self?.requesting = false
                self?.apply(reply)
            }
        }, errorHandler: { [weak self] _ in
            DispatchQueue.main.async {
                self?.requesting = false
            }
        })
    }

    private func apply(_ context: [String: Any]) {
        guard let incoming = DeepSeekConfig.decode(from: context) else { return }
        if incoming == config { return }
        config = incoming
        ConfigStore.shared.save(incoming)
        lastUpdate = Date()
    }
}

extension WatchLink: WCSessionDelegate {

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        guard activationState == .activated else { return }
        let context = session.receivedApplicationContext
        let reachable = session.isReachable
        DispatchQueue.main.async {
            self.apply(context)
            self.phoneReachable = reachable
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        DispatchQueue.main.async {
            self.phoneReachable = reachable
            if reachable, self.config.ready == false {
                self.requestConfigFromPhone()
            }
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async {
            self.apply(applicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async {
            self.apply(message)
        }
    }

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        DispatchQueue.main.async {
            self.apply(message)
        }
        replyHandler(["ok": true])
    }
}
