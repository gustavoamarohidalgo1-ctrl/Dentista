//
//  FirebaseBootstrap.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif

enum FirebaseBootstrap {
    private(set) static var isConfigured = false
    private(set) static var statusMessage = "Modo local"

    static func configureIfPossible() {
        guard !isConfigured else { return }

        #if canImport(FirebaseCore)
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            statusMessage = "Falta GoogleService-Info.plist"
            return
        }

        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }

        isConfigured = FirebaseApp.app() != nil
        statusMessage = isConfigured ? "Firebase conectado" : "Modo local"
        #else
        statusMessage = "SDK Firebase no instalado"
        #endif
    }
}
