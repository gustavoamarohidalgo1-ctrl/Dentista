//
//  BookingView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct BookingView: View {
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore
    @Binding var selectedTab: AppTab

    @State private var patientName = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var selectedServiceID = ClinicData.services[0].id
    @State private var selectedDentistID = ClinicData.services[0].doctorIDs[0]
    @State private var selectedDate = Date()
    @State private var selectedSlotID = ClinicData.slots[0].id
    @State private var notes = ""
    @State private var isFirstVisit = true
    @State private var confirmation: Appointment?

    private var selectedService: DentalService {
        ClinicData.service(with: selectedServiceID)
    }

    private var compatibleDentists: [DentistProfile] {
        ClinicData.compatibleDentists(for: selectedServiceID)
    }

    private var selectedDentist: DentistProfile {
        compatibleDentists.first { $0.id == selectedDentistID } ?? compatibleDentists[0]
    }

    private var availableSlots: [TimeSlot] {
        ClinicData.availableSlots(for: selectedDentist.id, on: selectedDate)
    }

    private var selectedSlot: TimeSlot? {
        availableSlots.first { $0.id == selectedSlotID }
    }

    private var appointmentDate: Date? {
        guard let selectedSlot else { return nil }
        return ClinicData.date(on: selectedDate, slot: selectedSlot)
    }

    private var bookingRange: ClosedRange<Date> {
        let now = Date()
        let endDate = Calendar.current.date(byAdding: .month, value: 6, to: now) ?? now
        return now...endDate
    }

    private var patientID: String {
        if user.role == .patient {
            return user.id
        }

        let cleanEmail = email.normalizedEmail
        if !cleanEmail.isEmpty {
            return "manual-\(cleanEmail.replacingOccurrences(of: ".", with: "-"))"
        }

        return "manual-\(phone.phoneDigits)"
    }

    private var isSelectedSlotTaken: Bool {
        guard let appointmentDate else { return false }
        return store.isSlotUnavailable(doctorID: selectedDentist.id, date: appointmentDate)
    }

    private var canBook: Bool {
        guard let appointmentDate else { return false }

        return !patientName.trimmed.isEmpty &&
            phone.phoneDigits.count >= 7 &&
            appointmentDate > Date() &&
            !isSelectedSlotTaken
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    patientPanel
                    servicePanel
                    paymentPanel
                    dentistPanel
                    schedulePanel
                    notesPanel
                    reserveButton
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Reservar")
            .onAppear {
                prefillPatientIfNeeded()
                normalizeSelection()
            }
            .onChange(of: selectedServiceID) { _, _ in normalizeSelection() }
            .onChange(of: selectedDentistID) { _, _ in normalizeSelectedSlot() }
            .onChange(of: selectedDate) { _, _ in normalizeSelectedSlot() }
            .alert(item: $confirmation) { appointment in
                Alert(
                    title: Text("Cita registrada"),
                    message: Text("\(appointment.serviceName)\n\(appointment.date.appointmentText)"),
                    primaryButton: .default(Text("Ver mis citas")) {
                        resetForm()
                        selectedTab = .appointments
                    },
                    secondaryButton: .cancel(Text("Nueva reserva")) {
                        resetForm()
                    }
                )
            }
        }
    }

    private var patientPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Datos del paciente", subtitle: user.role == .admin ? "Reserva creada desde clínica" : "Información para confirmar la cita")

                LabeledTextField(title: "Nombre completo", icon: "person.fill", text: $patientName, prompt: "Ej. Ana Martínez")

                LabeledTextField(title: "Teléfono", icon: "phone.fill", text: $phone, prompt: "Ej. 999 999 999")
                    .keyboardType(.phonePad)

                LabeledTextField(title: "Correo opcional", icon: "envelope.fill", text: $email, prompt: "correo@ejemplo.com")
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)

                Toggle(isOn: $isFirstVisit) {
                    Label("Primera visita", systemImage: "person.badge.plus")
                        .font(.subheadline.weight(.semibold))
                }
            }
        }
    }

    private var servicePanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Servicio", subtitle: selectedService.summary)

                VStack(spacing: 10) {
                    ForEach(ClinicData.services) { service in
                        SelectableRow(
                            title: service.name,
                            subtitle: "\(service.duration) · \(service.price)",
                            icon: service.icon,
                            color: service.tint,
                            isSelected: selectedServiceID == service.id
                        ) {
                            selectedServiceID = service.id
                        }
                    }
                }
            }
        }
    }

    private var paymentPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: "Depósito de reserva", subtitle: "La clínica revisará el pago antes de confirmar la atención")

                HStack(alignment: .top, spacing: 12) {
                    IconBadge(icon: "creditcard.fill", color: .clinicGreen)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(selectedService.depositAmount.solText)
                            .font(.title3.bold())
                        Text("Abono sugerido para asegurar \(selectedService.name.lowercased()).")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()
                }

                Link(destination: URL(string: ClinicData.paymentURLString)!) {
                    Label("Abrir pago online", systemImage: "arrow.up.right.square.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(Color.clinicGreen)
            }
        }
    }

    private var dentistPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Especialista", subtitle: "La disponibilidad cambia según doctor y servicio")

                VStack(spacing: 10) {
                    ForEach(compatibleDentists) { dentist in
                        SelectableRow(
                            title: dentist.name,
                            subtitle: "\(dentist.specialty) · \(dentist.schedule)",
                            icon: dentist.icon,
                            color: .clinicIndigo,
                            isSelected: selectedDentistID == dentist.id
                        ) {
                            selectedDentistID = dentist.id
                        }
                    }
                }
            }
        }
    }

    private var schedulePanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Horario", subtitle: appointmentDate?.appointmentText ?? "Sin horarios disponibles")

                DatePicker("Fecha", selection: $selectedDate, in: bookingRange, displayedComponents: .date)
                    .datePickerStyle(.graphical)

                if availableSlots.isEmpty {
                    InlineNotice(icon: "exclamationmark.triangle.fill", text: "\(selectedDentist.name) no atiende ese día.", color: .clinicAmber)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                        ForEach(availableSlots) { slot in
                            let slotDate = ClinicData.date(on: selectedDate, slot: slot)
                            let isTaken = store.isSlotTaken(doctorID: selectedDentist.id, date: slotDate)
                            let isBlocked = store.isSlotBlocked(doctorID: selectedDentist.id, date: slotDate)
                            let isPast = slotDate <= Date()

                            Button {
                                selectedSlotID = slot.id
                            } label: {
                                Text(slot.label)
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 38)
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(selectedSlotID == slot.id ? .white : (isTaken || isBlocked || isPast ? .secondary : .primary))
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(selectedSlotID == slot.id ? Color.clinicTeal : Color.white)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(isTaken || isBlocked ? Color.clinicCoral.opacity(0.45) : Color.clinicLine, lineWidth: 1)
                            )
                            .disabled(isTaken || isBlocked || isPast)
                        }
                    }
                }

                if isSelectedSlotTaken {
                    InlineNotice(icon: "exclamationmark.circle.fill", text: "Ese horario no está disponible. Elige otra hora.", color: .clinicCoral)
                } else if let appointmentDate, appointmentDate <= Date() {
                    InlineNotice(icon: "exclamationmark.triangle.fill", text: "El horario seleccionado ya pasó.", color: .clinicAmber)
                }
            }
        }
    }

    private var notesPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: "Notas", subtitle: "Opcional")

                TextField("Motivo de consulta, dolor o indicaciones", text: $notes, axis: .vertical)
                    .lineLimit(3...5)
                    .padding(12)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.clinicLine, lineWidth: 1)
                    )
            }
        }
    }

    private var reserveButton: some View {
        Button {
            createAppointment()
        } label: {
            Label("Confirmar reserva", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.clinicTeal)
        .disabled(!canBook)
    }

    private func createAppointment() {
        guard let appointmentDate, canBook else { return }

        let appointment = Appointment(
            id: Appointment.slotID(doctorID: selectedDentist.id, date: appointmentDate),
            patientID: patientID,
            patientName: patientName.trimmed,
            phone: phone.trimmed,
            email: email.trimmed,
            serviceID: selectedService.id,
            serviceName: selectedService.name,
            doctorID: selectedDentist.id,
            doctorName: selectedDentist.name,
            date: appointmentDate,
            notes: notes.trimmed,
            isFirstVisit: isFirstVisit,
            status: .pending,
            payment: PaymentInfo.deposit(requiredAmount: selectedService.depositAmount, paymentLink: ClinicData.paymentURLString),
            rescheduleRequest: nil,
            createdAt: Date(),
            updatedAt: Date()
        )

        if store.add(appointment) {
            confirmation = appointment
        }
    }

    private func prefillPatientIfNeeded() {
        guard user.role == .patient else { return }

        if patientName.isEmpty {
            patientName = user.displayName
            phone = user.phone
            email = user.email
        }
    }

    private func normalizeSelection() {
        let doctors = compatibleDentists
        if !doctors.contains(where: { $0.id == selectedDentistID }) {
            selectedDentistID = doctors[0].id
        }

        normalizeSelectedSlot()
    }

    private func normalizeSelectedSlot() {
        if !availableSlots.contains(where: { $0.id == selectedSlotID }) {
            selectedSlotID = availableSlots.first?.id ?? ClinicData.slots[0].id
        }
    }

    private func resetForm() {
        if user.role == .admin {
            patientName = ""
            phone = ""
            email = ""
        } else {
            prefillPatientIfNeeded()
        }

        selectedServiceID = ClinicData.services[0].id
        selectedDentistID = ClinicData.services[0].doctorIDs[0]
        selectedDate = Date()
        selectedSlotID = ClinicData.slots[0].id
        notes = ""
        isFirstVisit = true
        normalizeSelection()
    }
}
