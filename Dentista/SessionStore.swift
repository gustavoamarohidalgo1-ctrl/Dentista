//
//  SessionStore.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import Combine
import Foundation

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

@MainActor
final class SessionStore: ObservableObject {
    @Published var currentUser: ClinicUser?
    @Published var notice: AppNotice?
    @Published var isWorking = false

    private let userKey = "clinicadental.currentUser.v2"
    private let roleKey = "clinicadental.lastRole.v2"
    private let adminAccessCode = "CLINICA2026"

    init() {
        restoreSession()
    }

    var isFirebaseReady: Bool {
        FirebaseBootstrap.isConfigured
    }

    func signIn(
        role: UserRole,
        displayName: String,
        email: String,
        phone: String,
        password: String,
        adminCode: String
    ) {
        let cleanName = displayName.trimmed
        let cleanEmail = email.normalizedEmail
        let cleanPhone = phone.trimmed

        guard cleanEmail.contains("@") else {
            notice = AppNotice(title: "Correo inválido", message: "Ingresa un correo válido para continuar.")
            return
        }

        guard password.count >= 6 else {
            notice = AppNotice(title: "Contraseña corta", message: "Usa una contraseña de al menos 6 caracteres.")
            return
        }

        if role == .admin && adminCode.trimmed != adminAccessCode {
            notice = AppNotice(title: "Código incorrecto", message: "El acceso de clínica necesita el código administrativo.")
            return
        }

        if role == .patient {
            guard !cleanName.isEmpty else {
                notice = AppNotice(title: "Nombre requerido", message: "Ingresa el nombre del paciente.")
                return
            }

            guard cleanPhone.phoneDigits.count >= 7 else {
                notice = AppNotice(title: "Teléfono requerido", message: "Ingresa un número de contacto válido.")
                return
            }
        }

        isWorking = true

        #if canImport(FirebaseAuth)
        if FirebaseBootstrap.isConfigured {
            signInWithFirebase(
                role: role,
                displayName: cleanName,
                email: cleanEmail,
                phone: cleanPhone,
                password: password
            )
            return
        }
        #endif

        let localUser = ClinicUser(
            id: localID(for: cleanEmail, role: role),
            displayName: cleanName.isEmpty ? role.title : cleanName,
            email: cleanEmail,
            phone: cleanPhone,
            role: role
        )

        finishSignIn(localUser)
    }

    func signOut() {
        #if canImport(FirebaseAuth)
        if FirebaseBootstrap.isConfigured {
            try? Auth.auth().signOut()
        }
        #endif

        currentUser = nil
        UserDefaults.standard.removeObject(forKey: userKey)
    }

    private func restoreSession() {
        #if canImport(FirebaseAuth)
        if FirebaseBootstrap.isConfigured, let firebaseUser = Auth.auth().currentUser {
            let savedUser = loadSavedUser()
            currentUser = ClinicUser(
                id: firebaseUser.uid,
                displayName: savedUser?.displayName ?? firebaseUser.displayName ?? "Paciente",
                email: firebaseUser.email ?? savedUser?.email ?? "",
                phone: savedUser?.phone ?? "",
                role: savedUser?.role ?? savedRole()
            )
            return
        }
        #endif

        currentUser = loadSavedUser()
    }

    private func finishSignIn(_ user: ClinicUser) {
        currentUser = user
        isWorking = false
        save(user)
    }

    private func save(_ user: ClinicUser) {
        guard let data = try? JSONEncoder().encode(user) else { return }
        UserDefaults.standard.set(data, forKey: userKey)
        UserDefaults.standard.set(user.role.rawValue, forKey: roleKey)
    }

    private func loadSavedUser() -> ClinicUser? {
        guard let data = UserDefaults.standard.data(forKey: userKey) else { return nil }
        return try? JSONDecoder().decode(ClinicUser.self, from: data)
    }

    private func savedRole() -> UserRole {
        guard let rawValue = UserDefaults.standard.string(forKey: roleKey) else { return .patient }
        return UserRole(rawValue: rawValue) ?? .patient
    }

    private func localID(for email: String, role: UserRole) -> String {
        "\(role.rawValue)-\(email.replacingOccurrences(of: ".", with: "-"))"
    }

    #if canImport(FirebaseAuth)
    private func signInWithFirebase(
        role: UserRole,
        displayName: String,
        email: String,
        phone: String,
        password: String
    ) {
        Auth.auth().createUser(withEmail: email, password: password) { [weak self] result, _ in
            if let result {
                Task { @MainActor in
                    self?.completeFirebaseLogin(
                        firebaseUser: result.user,
                        role: role,
                        displayName: displayName,
                        email: email,
                        phone: phone
                    )
                }
                return
            }

            Auth.auth().signIn(withEmail: email, password: password) { [weak self] result, error in
                if let result {
                    Task { @MainActor in
                        self?.completeFirebaseLogin(
                            firebaseUser: result.user,
                            role: role,
                            displayName: displayName,
                            email: email,
                            phone: phone
                        )
                    }
                } else {
                    Task { @MainActor in
                        self?.isWorking = false
                        self?.notice = AppNotice(
                            title: "No se pudo iniciar sesión",
                            message: error?.localizedDescription ?? "Revisa tus datos e intenta nuevamente."
                        )
                    }
                }
            }
        }
    }

    private func completeFirebaseLogin(
        firebaseUser: FirebaseAuth.User,
        role: UserRole,
        displayName: String,
        email: String,
        phone: String
    ) {
        let request = firebaseUser.createProfileChangeRequest()
        request.displayName = displayName.isEmpty ? role.title : displayName
        request.commitChanges()

        let user = ClinicUser(
            id: firebaseUser.uid,
            displayName: displayName.isEmpty ? role.title : displayName,
            email: email,
            phone: phone,
            role: role
        )

        Task { @MainActor in
            self.finishSignIn(user)
        }
    }
    #endif
}
