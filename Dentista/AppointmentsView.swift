//
//  AppointmentsView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct AppointmentsView: View {
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore
    @State private var filter: AppointmentFilter = .active

    private var visibleFilters: [AppointmentFilter] {
        user.role == .admin ? [.active, .today, .pending, .completed, .all] : [.active, .completed, .all]
    }

    private var filteredAppointments: [Appointment] {
        ClinicData.filteredAppointments(store.appointments, by: filter)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Filtro", selection: $filter) {
                        ForEach(visibleFilters) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    if filteredAppointments.isEmpty {
                        EmptyAppointmentsView(filter: filter)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredAppointments) { appointment in
                                AppointmentCard(appointment: appointment, user: user, store: store)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle(user.role == .admin ? "Agenda" : "Mis citas")
        }
    }
}

struct AppointmentCard: View {
    let appointment: Appointment
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore
    @State private var showingReschedule = false
    @State private var showingRescheduleRequest = false
    @State private var showingPayment = false
    @State private var showingClinicalRecord = false
    @State private var showingMessage = false

    private var canManage: Bool {
        user.role == .admin
    }

    private var canEditAsPatient: Bool {
        user.role == .patient && (appointment.status == .pending || appointment.status == .confirmed)
    }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                header
                Divider()
                patientDetails
                paymentDetails
                rescheduleDetails
                actionBar
            }
        }
        .sheet(isPresented: $showingReschedule) {
            RescheduleView(store: store, appointment: appointment)
        }
        .sheet(isPresented: $showingRescheduleRequest) {
            RescheduleRequestView(store: store, appointment: appointment)
        }
        .sheet(isPresented: $showingPayment) {
            PaymentDepositView(store: store, appointment: appointment)
        }
        .sheet(isPresented: $showingClinicalRecord) {
            ClinicalRecordView(store: store, user: user, appointment: appointment)
        }
        .sheet(isPresented: $showingMessage) {
            MessagesView(user: user, store: store, focusedPatient: appointment.patientUser, appointmentID: appointment.id)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(icon: appointment.status.icon, color: appointment.status.color)

            VStack(alignment: .leading, spacing: 5) {
                Text(appointment.serviceName)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(appointment.date.appointmentText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.clinicNavy)
                Text(appointment.doctorName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            StatusPill(status: appointment.status)
        }
    }

    private var patientDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            InfoRow(icon: "person.fill", title: "Paciente", value: appointment.patientName)
            InfoRow(icon: "phone.fill", title: "Teléfono", value: appointment.phone)

            if !appointment.email.isEmpty {
                InfoRow(icon: "envelope.fill", title: "Correo", value: appointment.email)
            }

            InfoRow(icon: "person.badge.plus", title: "Primera visita", value: appointment.isFirstVisit ? "Sí" : "No")

            if !appointment.notes.isEmpty {
                InfoRow(icon: "text.bubble.fill", title: "Notas", value: appointment.notes)
            }
        }
    }

    private var paymentDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: appointment.payment.status.icon)
                    .font(.subheadline)
                    .foregroundStyle(appointment.payment.status.color)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Depósito")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        PaymentPill(status: appointment.payment.status)
                    }

                    Text("Requerido: \(appointment.payment.requiredAmount.solText)")
                        .font(.subheadline)

                    if appointment.payment.paidAmount > 0 {
                        Text("Reportado: \(appointment.payment.paidAmount.solText) · \(appointment.payment.method)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !appointment.payment.operationCode.isEmpty {
                        Text("Operación: \(appointment.payment.operationCode)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var rescheduleDetails: some View {
        if let request = appointment.rescheduleRequest {
            VStack(alignment: .leading, spacing: 8) {
                Divider()

                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: request.status.icon)
                        .font(.subheadline)
                        .foregroundStyle(request.status.color)
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("Solicitud de cambio")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ReschedulePill(status: request.status)
                        }

                        Text("\(request.doctorName) · \(request.requestedDate.appointmentText)")
                            .font(.subheadline)

                        if !request.reason.isEmpty {
                            Text(request.reason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if !request.responseNote.isEmpty {
                            Text("Respuesta: \(request.responseNote)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var actionBar: some View {
        if canManage {
            adminActions
        } else if canEditAsPatient {
            patientActions
        }
    }

    private var adminActions: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
            if appointment.status == .pending {
                Button {
                    store.updateStatus(for: appointment, to: .confirmed)
                } label: {
                    Label("Confirmar", systemImage: "checkmark.seal.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.clinicTeal)
            }

            if appointment.status == .confirmed {
                Button {
                    store.updateStatus(for: appointment, to: .completed)
                } label: {
                    Label("Atendida", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.clinicGreen)
            }

            if appointment.status == .pending || appointment.status == .confirmed {
                if appointment.payment.status == .pendingReview {
                    Button {
                        store.updatePaymentStatus(for: appointment, to: .verified)
                    } label: {
                        Label("Validar pago", systemImage: "creditcard.and.123")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicGreen)

                    Button(role: .destructive) {
                        store.updatePaymentStatus(for: appointment, to: .rejected)
                    } label: {
                        Label("Observar pago", systemImage: "exclamationmark.triangle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                if appointment.rescheduleRequest?.status == .pending {
                    Button {
                        store.respondToReschedule(appointment, approve: true, responseNote: "Solicitud aprobada por la clínica.")
                    } label: {
                        Label("Aprobar cambio", systemImage: "calendar.badge.checkmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicIndigo)

                    Button(role: .destructive) {
                        store.respondToReschedule(appointment, approve: false, responseNote: "La clínica no pudo aprobar ese horario.")
                    } label: {
                        Label("Rechazar cambio", systemImage: "calendar.badge.exclamationmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    showingReschedule = true
                } label: {
                    Label("Reagendar", systemImage: "calendar")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(Color.clinicIndigo)

                Button(role: .destructive) {
                    store.updateStatus(for: appointment, to: .cancelled)
                } label: {
                    Label("Cancelar", systemImage: "xmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                    .buttonStyle(.bordered)
            } else {
                Button(role: .destructive) {
                    store.delete(appointment)
                } label: {
                    Label("Eliminar", systemImage: "trash.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            Button {
                showingClinicalRecord = true
            } label: {
                Label("Ficha", systemImage: "doc.text.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Color.clinicTeal)

            Button {
                showingMessage = true
            } label: {
                Label("Mensaje", systemImage: "message.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Color.clinicGreen)
        }
    }

    private var patientActions: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
            if appointment.payment.status == .unpaid || appointment.payment.status == .rejected {
                Button {
                    showingPayment = true
                } label: {
                    Label("Pagar depósito", systemImage: "creditcard.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.clinicGreen)
            }

            Button {
                showingRescheduleRequest = true
            } label: {
                Label("Solicitar cambio", systemImage: "calendar.badge.clock")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Color.clinicIndigo)

            Button(role: .destructive) {
                store.updateStatus(for: appointment, to: .cancelled)
            } label: {
                Label("Cancelar", systemImage: "xmark.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button {
                showingMessage = true
            } label: {
                Label("Mensaje", systemImage: "message.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Color.clinicGreen)
        }
    }
}

private extension Appointment {
    var patientUser: ClinicUser {
        ClinicUser(
            id: patientID,
            displayName: patientName,
            email: email,
            phone: phone,
            role: .patient
        )
    }
}

struct PaymentDepositView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: AppointmentStore
    let appointment: Appointment

    @State private var amount: Double
    @State private var method = ClinicData.paymentMethods[0]
    @State private var operationCode = ""
    @State private var note = ""

    init(store: AppointmentStore, appointment: Appointment) {
        self.store = store
        self.appointment = appointment
        _amount = State(initialValue: appointment.payment.requiredAmount)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Depósito online", subtitle: appointment.serviceName)

                            InfoRow(icon: "calendar", title: "Cita", value: appointment.date.appointmentText)
                            InfoRow(icon: "creditcard.fill", title: "Monto requerido", value: appointment.payment.requiredAmount.solText)

                            Link(destination: URL(string: appointment.payment.paymentLink)!) {
                                Label("Abrir enlace de pago", systemImage: "arrow.up.right.square.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.clinicGreen)
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Comprobante", subtitle: "La clínica verificará estos datos")

                            Picker("Método", selection: $method) {
                                ForEach(ClinicData.paymentMethods, id: \.self) { option in
                                    Text(option).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)

                            Stepper("Monto abonado: \(amount.solText)", value: $amount, in: 1...999, step: 5)
                                .font(.subheadline.weight(.semibold))

                            LabeledTextField(title: "Código de operación", icon: "number", text: $operationCode, prompt: "Ej. 827364")

                            TextField("Nota opcional", text: $note, axis: .vertical)
                                .lineLimit(2...4)
                                .padding(12)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.clinicLine, lineWidth: 1)
                                )
                        }
                    }

                    Button {
                        store.submitPayment(
                            for: appointment,
                            amount: amount,
                            method: method,
                            operationCode: operationCode,
                            note: note
                        )
                        dismiss()
                    } label: {
                        Label("Enviar comprobante", systemImage: "paperplane.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicTeal)
                }
                .padding(18)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Pago")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct RescheduleRequestView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: AppointmentStore
    let appointment: Appointment

    @State private var selectedDentistID: String
    @State private var selectedDate: Date
    @State private var selectedSlotID: String
    @State private var reason = ""

    init(store: AppointmentStore, appointment: Appointment) {
        self.store = store
        self.appointment = appointment
        _selectedDentistID = State(initialValue: appointment.doctorID)
        _selectedDate = State(initialValue: appointment.date)
        _selectedSlotID = State(initialValue: ClinicData.slot(matching: appointment.date).id)
    }

    private var compatibleDentists: [DentistProfile] {
        ClinicData.compatibleDentists(for: appointment.serviceID)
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

    private var requestedDate: Date? {
        guard let selectedSlot else { return nil }
        return ClinicData.date(on: selectedDate, slot: selectedSlot)
    }

    private var bookingRange: ClosedRange<Date> {
        let now = Date()
        let endDate = Calendar.current.date(byAdding: .month, value: 6, to: now) ?? now
        return now...endDate
    }

    private var canSend: Bool {
        guard let requestedDate else { return false }
        return requestedDate > Date() &&
            !store.isSlotUnavailable(doctorID: selectedDentist.id, date: requestedDate, excluding: appointment.id)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Solicitar cambio", subtitle: "La clínica revisará y aprobará el nuevo horario")

                            ForEach(compatibleDentists) { dentist in
                                SelectableRow(
                                    title: dentist.name,
                                    subtitle: "\(dentist.specialty) · \(dentist.schedule)",
                                    icon: dentist.icon,
                                    color: .clinicIndigo,
                                    isSelected: selectedDentistID == dentist.id
                                ) {
                                    selectedDentistID = dentist.id
                                    normalizeSlot()
                                }
                            }
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Horario solicitado", subtitle: requestedDate?.appointmentText ?? "Sin horario")

                            DatePicker("Fecha", selection: $selectedDate, in: bookingRange, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                                .onChange(of: selectedDate) { _, _ in normalizeSlot() }

                            if availableSlots.isEmpty {
                                InlineNotice(icon: "exclamationmark.triangle.fill", text: "\(selectedDentist.name) no atiende ese día.", color: .clinicAmber)
                            } else {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                                    ForEach(availableSlots) { slot in
                                        let slotDate = ClinicData.date(on: selectedDate, slot: slot)
                                        let isUnavailable = store.isSlotUnavailable(doctorID: selectedDentist.id, date: slotDate, excluding: appointment.id)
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
                                        .foregroundStyle(selectedSlotID == slot.id ? .white : (isUnavailable || isPast ? .secondary : .primary))
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(selectedSlotID == slot.id ? Color.clinicTeal : Color.white)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(isUnavailable ? Color.clinicCoral.opacity(0.45) : Color.clinicLine, lineWidth: 1)
                                        )
                                        .disabled(isUnavailable || isPast)
                                    }
                                }
                            }
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "Motivo", subtitle: "Opcional")

                            TextField("Ej. No podré llegar a la hora inicial", text: $reason, axis: .vertical)
                                .lineLimit(3...5)
                                .padding(12)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.clinicLine, lineWidth: 1)
                                )
                        }
                    }

                    Button {
                        send()
                    } label: {
                        Label("Enviar solicitud", systemImage: "paperplane.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicTeal)
                    .disabled(!canSend)
                }
                .padding(18)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Cambio")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func normalizeSlot() {
        if !availableSlots.contains(where: { $0.id == selectedSlotID }) {
            selectedSlotID = availableSlots.first?.id ?? ClinicData.slots[0].id
        }
    }

    private func send() {
        guard let selectedSlot else { return }

        if store.requestReschedule(appointment, dentist: selectedDentist, slot: selectedSlot, on: selectedDate, reason: reason) {
            dismiss()
        }
    }
}

struct EmptyAppointmentsView: View {
    let filter: AppointmentFilter

    var body: some View {
        Panel {
            VStack(spacing: 14) {
                IconBadge(icon: "calendar", color: .clinicTeal)

                VStack(spacing: 5) {
                    Text(emptyTitle)
                        .font(.headline)
                    Text("Las reservas aparecerán en esta sección cuando se registren.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        }
    }

    private var emptyTitle: String {
        switch filter {
        case .active:
            return "No hay citas activas"
        case .today:
            return "No hay citas para hoy"
        case .pending:
            return "No hay citas pendientes"
        case .completed:
            return "No hay atenciones cerradas"
        case .all:
            return "No hay citas registradas"
        }
    }
}

struct RescheduleView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: AppointmentStore
    let appointment: Appointment

    @State private var selectedDentistID: String
    @State private var selectedDate: Date
    @State private var selectedSlotID: String

    init(store: AppointmentStore, appointment: Appointment) {
        self.store = store
        self.appointment = appointment
        _selectedDentistID = State(initialValue: appointment.doctorID)
        _selectedDate = State(initialValue: appointment.date)
        _selectedSlotID = State(initialValue: ClinicData.slot(matching: appointment.date).id)
    }

    private var compatibleDentists: [DentistProfile] {
        ClinicData.compatibleDentists(for: appointment.serviceID)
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

    private var selectedAppointmentDate: Date? {
        guard let selectedSlot else { return nil }
        return ClinicData.date(on: selectedDate, slot: selectedSlot)
    }

    private var bookingRange: ClosedRange<Date> {
        let now = Date()
        let endDate = Calendar.current.date(byAdding: .month, value: 6, to: now) ?? now
        return now...endDate
    }

    private var canSave: Bool {
        guard let selectedAppointmentDate else { return false }

        return selectedAppointmentDate > Date() &&
            !store.isSlotUnavailable(doctorID: selectedDentist.id, date: selectedAppointmentDate, excluding: appointment.id)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Reagendar", subtitle: appointment.serviceName)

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
                                        normalizeSlot()
                                    }
                                }
                            }
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Nuevo horario", subtitle: selectedAppointmentDate?.appointmentText ?? "Sin horario")

                            DatePicker("Fecha", selection: $selectedDate, in: bookingRange, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                                .onChange(of: selectedDate) { _, _ in normalizeSlot() }

                            if availableSlots.isEmpty {
                                InlineNotice(icon: "exclamationmark.triangle.fill", text: "\(selectedDentist.name) no atiende ese día.", color: .clinicAmber)
                            } else {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                                    ForEach(availableSlots) { slot in
                                        let slotDate = ClinicData.date(on: selectedDate, slot: slot)
                                        let isUnavailable = store.isSlotUnavailable(doctorID: selectedDentist.id, date: slotDate, excluding: appointment.id)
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
                                        .foregroundStyle(selectedSlotID == slot.id ? .white : (isUnavailable || isPast ? .secondary : .primary))
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(selectedSlotID == slot.id ? Color.clinicTeal : Color.white)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(isUnavailable ? Color.clinicCoral.opacity(0.45) : Color.clinicLine, lineWidth: 1)
                                        )
                                        .disabled(isUnavailable || isPast)
                                    }
                                }
                            }
                        }
                    }

                    Button {
                        save()
                    } label: {
                        Label("Guardar cambio", systemImage: "checkmark.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicTeal)
                    .disabled(!canSave)
                }
                .padding(18)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Reagendar")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func normalizeSlot() {
        if !availableSlots.contains(where: { $0.id == selectedSlotID }) {
            selectedSlotID = availableSlots.first?.id ?? ClinicData.slots[0].id
        }
    }

    private func save() {
        guard let selectedSlot else { return }

        if store.reschedule(appointment, dentist: selectedDentist, slot: selectedSlot, on: selectedDate) {
            dismiss()
        }
    }
}
