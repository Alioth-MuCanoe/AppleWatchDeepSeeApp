//
//  DeepSeekWatchApp.swift
//  iOS App 入口
//

import SwiftUI

@main
struct DeepSeekWatchApp: App {

    init() {
        PhoneWatchLink.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            PhoneContentView()
        }
    }
}
