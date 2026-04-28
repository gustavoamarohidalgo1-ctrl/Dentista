//
//  LoginView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct LoginView: View {
    @ObservedObject var session: SessionStore

    @State private var selectedRole: UserRole = .patient
    @State private var displayName = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var password = ""
    @State private var adminCode = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    hero
                    loginPanel
                    firebasePanel
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("Clínica Dental", systemImage: "cross.case.fill")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Spacer()

                Image(systemName: "sparkles")
                    .font(.title2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Reserva y administra citas dentales")
                    .font(.largeTitle.bold())
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)

                Text("Pacientes y clínica pueden entrar desde aquí para ver su agenda, historial y reservas.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(
            LinearGradient(
                colors: [.clinicTeal, .clinicNavy],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }

    private var loginPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 15) {
                SectionTitle(title: "Ingreso", subtitle: selectedRole == .patient ? "Acceso para pacientes" : "Acceso administrativo")

                Picker("Tipo de acceso", selection: $selectedRole) {
                    ForEach(UserRole.allCases) { role in
                        Label(role.title, systemImage: role.icon).tag(role)
                    }
                }
                .pickerStyle(.segmented)

                if selectedRole == .patient {
                    LabeledTextField(title: "Nombre completo", icon: "person.fill", text: $displayName, prompt: "Ej. Ana Martínez")
                }

                LabeledTextField(title: "Correo", icon: "envelope.fill", text: $email, prompt: "correo@ejemplo.com")
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)

                if selectedRole == .patient {
                    LabeledTextField(title: "Teléfono", icon: "phone.fill", text: $phone, prompt: "Ej. 999 999 999")
                        .keyboardType(.phonePad)
                }

                LabeledTextField(title: "Contraseña", icon: "lock.fill", text: $password, prompt: "Mínimo 6 caracteres", isSecure: true)

                if selectedRole == .admin {
                    LabeledTextField(title: "Código de clínica", icon: "key.fill", text: $adminCode, prompt: "Código administrativo", isSecure: true)
                }

                Button {
                    session.signIn(
                        role: selectedRole,
                        displayName: displayName,
                        email: email,
                        phone: phone,
                        password: password,
                        adminCode: adminCode
                    )
                } label: {
                    Label(session.isWorking ? "Ingresando..." : "Entrar", systemImage: "arrow.right.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.clinicTeal)
                .disabled(session.isWorking)
            }
        }
    }

    private var firebasePanel: some View {
        Panel {
            HStack(alignment: .top, spacing: 12) {
                IconBadge(icon: session.isFirebaseReady ? "checkmark.icloud.fill" : "icloud.slash.fill", color: session.isFirebaseReady ? .clinicGreen : .clinicAmber)

                VStack(alignment: .leading, spacing: 5) {
                    Text(session.isFirebaseReady ? "Firebase conectado" : "Modo local activo")
                        .font(.headline)
                    Text(session.isFirebaseReady ? "Las cuentas y reservas se sincronizarán con la nube." : FirebaseBootstrap.statusMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
