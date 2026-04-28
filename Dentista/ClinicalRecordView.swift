//
//  ClinicalRecordView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct ClinicalRecordView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: AppointmentStore
    let user: ClinicUser
    let appointment: Appointment?

    @State private var allergies = ""
    @State private var medicalHistory = ""
    @State private var medications = ""
    @State private var doctorNotes = ""
    @State private var attachments: [ClinicalAttachment] = []
    @State private var attachmentTitle = ""
    @State private var attachmentURL = ""
    @State private var attachmentNote = ""

    private var patient: ClinicUser {
        if let appointment {
            return ClinicUser(
                id: appointment.patientID,
                displayName: appointment.patientName,
                email: appointment.email,
                phone: appointment.phone,
                role: .patient
            )
        }

        return user
    }

    private var canEdit: Bool {
        user.role == .admin
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summaryPanel
                    healthPanel
                    attachmentsPanel
                    saveButton
                }
                .padding(18)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Ficha clínica")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                }
            }
            .onAppear(perform: loadRecord)
        }
    }

    private var summaryPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: patient.displayName, subtitle: canEdit ? "Ficha editable por la clínica" : "Ficha visible para el paciente")

                if !patient.phone.isEmpty {
                    InfoRow(icon: "phone.fill", title: "Teléfono", value: patient.phone)
                }

                if !patient.email.isEmpty {
                    InfoRow(icon: "envelope.fill", title: "Correo", value: patient.email)
                }

                if !canEdit && allergies.isEmpty && medicalHistory.isEmpty && medications.isEmpty && doctorNotes.isEmpty && attachments.isEmpty {
                    InlineNotice(icon: "doc.text.fill", text: "La clínica aún no ha completado tu ficha clínica.", color: .clinicAmber)
                }
            }
        }
    }

    private var healthPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Datos médicos", subtitle: "Información importante antes de atender al paciente")

                clinicalTextField(title: "Alergias", icon: "allergens.fill", text: $allergies, prompt: "Ej. Penicilina, anestesia, látex")
                clinicalTextField(title: "Antecedentes", icon: "heart.text.square.fill", text: $medicalHistory, prompt: "Enfermedades, cirugías, presión, diabetes")
                clinicalTextField(title: "Medicamentos", icon: "pills.fill", text: $medications, prompt: "Medicamentos actuales")
                clinicalTextField(title: "Notas del doctor", icon: "note.text", text: $doctorNotes, prompt: "Diagnóstico, tratamiento realizado o indicaciones")
            }
        }
    }

    private var attachmentsPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Archivos", subtitle: "Radiografías, fotos, presupuestos o documentos por enlace")

                if attachments.isEmpty {
                    InlineNotice(icon: "paperclip", text: "No hay archivos agregados.", color: .clinicTeal)
                } else {
                    VStack(spacing: 10) {
                        ForEach(attachments) { attachment in
                            HStack(alignment: .top, spacing: 12) {
                                IconBadge(icon: "paperclip", color: .clinicIndigo)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(attachment.title)
                                        .font(.headline)

                                    if let url = URL(string: attachment.url), !attachment.url.isEmpty {
                                        Link(attachment.url, destination: url)
                                            .font(.caption)
                                            .lineLimit(2)
                                    }

                                    if !attachment.note.isEmpty {
                                        Text(attachment.note)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()

                                if canEdit {
                                    Button(role: .destructive) {
                                        attachments.removeAll { $0.id == attachment.id }
                                    } label: {
                                        Image(systemName: "trash.fill")
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                            .padding(12)
                            .background(Color.clinicBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }

                if canEdit {
                    Divider()

                    LabeledTextField(title: "Nombre del archivo", icon: "doc.fill", text: $attachmentTitle, prompt: "Ej. Radiografía inicial")
                    LabeledTextField(title: "Enlace", icon: "link", text: $attachmentURL, prompt: "https://...")

                    TextField("Nota opcional", text: $attachmentNote, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.clinicLine, lineWidth: 1)
                        )

                    Button {
                        addAttachment()
                    } label: {
                        Label("Agregar archivo", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.clinicIndigo)
                    .disabled(attachmentTitle.trimmed.isEmpty)
                }
            }
        }
    }

    @ViewBuilder
    private var saveButton: some View {
        if canEdit {
            Button {
                saveRecord()
            } label: {
                Label("Guardar ficha", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.clinicTeal)
        }
    }

    private func clinicalTextField(title: String, icon: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField(prompt, text: text, axis: .vertical)
                .lineLimit(3...6)
                .disabled(!canEdit)
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.clinicLine, lineWidth: 1)
                )
        }
    }

    private func loadRecord() {
        let record = store.clinicalRecord(for: patient.id) ?? ClinicalRecord.empty(for: patient)
        allergies = record.allergies
        medicalHistory = record.medicalHistory
        medications = record.medications
        doctorNotes = record.doctorNotes
        attachments = record.attachments
    }

    private func addAttachment() {
        let attachment = ClinicalAttachment(
            id: UUID().uuidString,
            title: attachmentTitle.trimmed,
            url: attachmentURL.trimmed,
            note: attachmentNote.trimmed,
            createdAt: Date()
        )

        attachments.append(attachment)
        attachmentTitle = ""
        attachmentURL = ""
        attachmentNote = ""
    }

    private func saveRecord() {
        let record = ClinicalRecord(
            patientID: patient.id,
            patientName: patient.displayName,
            phone: patient.phone,
            email: patient.email,
            allergies: allergies.trimmed,
            medicalHistory: medicalHistory.trimmed,
            medications: medications.trimmed,
            doctorNotes: doctorNotes.trimmed,
            attachments: attachments,
            updatedAt: Date()
        )

        store.saveClinicalRecord(record)
        dismiss()
    }
}
