//
//  MessagesView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct MessagesView: View {
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore
    var focusedPatient: ClinicUser?
    var appointmentID: String?

    @State private var selectedPatientID = ""
    @State private var draft = ""

    private var patients: [ClinicUser] {
        if user.role == .patient {
            return [user]
        }

        var list = ClinicData.recentPatients(from: store.appointments, messages: store.messages)

        if let focusedPatient, !list.contains(where: { $0.id == focusedPatient.id }) {
            list.insert(focusedPatient, at: 0)
        }

        return list
    }

    private var selectedPatient: ClinicUser? {
        if let focusedPatient, selectedPatientID.isEmpty {
            return focusedPatient
        }

        return patients.first { $0.id == selectedPatientID } ?? patients.first
    }

    private var visibleMessages: [ClinicMessage] {
        guard let selectedPatient else { return [] }
        return store.messages(for: selectedPatient.id)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        headerPanel
                        messagesPanel
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 18)
                }
                .background(Color.clinicBackground)

                composer
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Mensajes")
            .onAppear {
                if selectedPatientID.isEmpty {
                    selectedPatientID = focusedPatient?.id ?? patients.first?.id ?? ""
                }
            }
        }
    }

    private var headerPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Conversación", subtitle: user.role == .admin ? "Comunicación con pacientes" : "Comunicación directa con la clínica")

                if user.role == .admin {
                    if patients.isEmpty {
                        InlineNotice(icon: "person.fill.questionmark", text: "Aún no hay pacientes con citas o mensajes.", color: .clinicAmber)
                    } else {
                        Picker("Paciente", selection: $selectedPatientID) {
                            ForEach(patients) { patient in
                                Text(patient.displayName).tag(patient.id)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                } else {
                    InfoRow(icon: "cross.case.fill", title: "Destino", value: "Clínica Sonrisa")
                }
            }
        }
    }

    private var messagesPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if visibleMessages.isEmpty {
                Panel {
                    VStack(spacing: 12) {
                        IconBadge(icon: "message.fill", color: .clinicTeal)
                        Text("No hay mensajes todavía")
                            .font(.headline)
                        Text("Los mensajes sobre citas, tratamientos o indicaciones aparecerán aquí.")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            } else {
                ForEach(visibleMessages) { message in
                    MessageBubble(message: message, isMine: message.senderID == user.id)
                }
            }
        }
    }

    private var composer: some View {
        VStack(spacing: 10) {
            Divider()

            HStack(alignment: .bottom, spacing: 10) {
                TextField("Escribe un mensaje", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(12)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.clinicLine, lineWidth: 1)
                    )

                Button {
                    send()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.clinicTeal)
                .disabled(selectedPatient == nil || draft.trimmed.isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .background(Color.clinicBackground)
    }

    private func send() {
        guard let selectedPatient else { return }

        store.sendMessage(
            to: selectedPatient,
            appointmentID: appointmentID,
            body: draft,
            from: user
        )
        draft = ""
    }
}

struct MessageBubble: View {
    let message: ClinicMessage
    let isMine: Bool

    var body: some View {
        HStack {
            if isMine {
                Spacer(minLength: 44)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: message.senderRole.icon)
                    Text(message.senderName)
                    Text(message.createdAt.shortTimeText)
                        .foregroundStyle(.secondary)
                }
                .font(.caption.weight(.semibold))

                Text(message.body)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .foregroundStyle(isMine ? .white : .primary)
            .background(
                isMine ? Color.clinicTeal : Color.white,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isMine ? Color.clear : Color.clinicLine, lineWidth: 1)
            )

            if !isMine {
                Spacer(minLength: 44)
            }
        }
    }
}
