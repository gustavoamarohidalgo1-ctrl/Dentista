//
//  DentistaApp.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

@main
struct DentistaApp: App {
    init() {
        FirebaseBootstrap.configureIfPossible()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
