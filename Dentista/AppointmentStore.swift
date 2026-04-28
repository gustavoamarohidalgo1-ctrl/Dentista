//
//  AppointmentStore.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import Combine
import Foundation

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

@MainActor
final class AppointmentStore: ObservableObject {
    @Published private(set) var appointments: [Appointment] = []
    @Published private(set) var blockedTimes: [BlockedTime] = []
    @Published private(set) var clinicalRecords: [ClinicalRecord] = []
    @Published private(set) var messages: [ClinicMessage] = []
    @Published private(set) var connectionLabel = "Modo local"
    @Published var notice: AppNotice?

    private var allAppointments: [Appointment] = []
    private var allBlockedTimes: [BlockedTime] = []
    private var allClinicalRecords: [ClinicalRecord] = []
    private var allMessages: [ClinicMessage] = []
    private var currentUser: ClinicUser?
    private let localStorageKey = "clinicadental.appointments.v3"
    private let localBlockedTimesKey = "clinicadental.blockedTimes.v1"
    private let localClinicalRecordsKey = "clinicadental.clinicalRecords.v1"
    private let localMessagesKey = "clinicadental.messages.v1"

    #if canImport(FirebaseFirestore)
    private var appointmentsListener: ListenerRegistration?
    private var blockedTimesListener: ListenerRegistration?
    private var clinicalRecordsListener: ListenerRegistration?
    private var messagesListener: ListenerRegistration?
    #endif

    deinit {
        #if canImport(FirebaseFirestore)
        appointmentsListener?.remove()
        blockedTimesListener?.remove()
        clinicalRecordsListener?.remove()
        messagesListener?.remove()
        #endif
    }

    var pendingCount: Int {
        appointments.filter { $0.status == .pending }.count
    }

    var confirmedCount: Int {
        appointments.filter { $0.status == .confirmed }.count
    }

    var pendingPaymentCount: Int {
        appointments.filter { $0.payment.status == .pendingReview }.count
    }

    var pendingRescheduleCount: Int {
        appointments.filter { $0.rescheduleRequest?.status == .pending }.count
    }

    var todayCount: Int {
        let today = Date()
        return appointments.filter { Calendar.current.isDate($0.date, inSameDayAs: today) }.count
    }

    var upcomingAppointments: [Appointment] {
        appointments
            .filter { $0.status != .cancelled && $0.status != .completed && $0.date >= Calendar.current.startOfDay(for: Date()) }
            .sorted { $0.date < $1.date }
    }

    func bind(to user: ClinicUser?) {
        currentUser = user

        #if canImport(FirebaseFirestore)
        appointmentsListener?.remove()
        blockedTimesListener?.remove()
        clinicalRecordsListener?.remove()
        messagesListener?.remove()
        appointmentsListener = nil
        blockedTimesListener = nil
        clinicalRecordsListener = nil
        messagesListener = nil
        #endif

        guard let user else {
            allAppointments = []
            appointments = []
            allBlockedTimes = []
            blockedTimes = []
            allClinicalRecords = []
            clinicalRecords = []
            allMessages = []
            messages = []
            return
        }

        if usesFirebase {
            startFirestoreListeners(for: user)
        } else {
            connectionLabel = FirebaseBootstrap.statusMessage
            loadLocalData()
            refreshVisibleData()
        }
    }

    func isSlotTaken(doctorID: String, date: Date, excluding appointmentID: String? = nil) -> Bool {
        allAppointments.contains { appointment in
            guard appointment.id != appointmentID else { return false }
            guard appointment.status != .cancelled else { return false }
            guard appointment.doctorID == doctorID else { return false }
            return Calendar.current.isDate(appointment.date, equalTo: date, toGranularity: .minute)
        }
    }

    func isSlotBlocked(doctorID: String, date: Date) -> Bool {
        allBlockedTimes.contains { blockedTime in
            blockedTime.dentistID == doctorID && blockedTime.contains(date)
        }
    }

    func isSlotUnavailable(doctorID: String, date: Date, excluding appointmentID: String? = nil) -> Bool {
        isSlotTaken(doctorID: doctorID, date: date, excluding: appointmentID) || isSlotBlocked(doctorID: doctorID, date: date)
    }

    @discardableResult
    func add(_ appointment: Appointment) -> Bool {
        guard !isSlotUnavailable(doctorID: appointment.doctorID, date: appointment.date) else {
            notice = AppNotice(title: "Horario no disponible", message: "Ese doctor ya tiene una cita o bloqueo en ese horario.")
            return false
        }

        if usesFirebase {
            writeAppointmentToFirestore(appointment, scheduleNotification: true)
        } else {
            allAppointments.append(appointment)
            persistLocalAppointments()
            refreshVisibleData()
            NotificationScheduler.scheduleReminder(for: appointment)
        }

        return true
    }

    func updateStatus(for appointment: Appointment, to status: AppointmentStatus) {
        var updated = appointment
        updated.status = status
        updated.updatedAt = Date()

        if usesFirebase {
            updateFirestoreAppointment(updated, scheduleNotification: status == .pending || status == .confirmed)
        } else {
            replaceLocalAppointment(updated, replacing: appointment.id)
        }

        if status == .cancelled || status == .completed {
            NotificationScheduler.cancelReminder(for: appointment.id)
        }
    }

    @discardableResult
    func reschedule(_ appointment: Appointment, dentist: DentistProfile, slot: TimeSlot, on date: Date) -> Bool {
        let newDate = ClinicData.date(on: date, slot: slot)
        let newID = Appointment.slotID(doctorID: dentist.id, date: newDate)

        guard newDate > Date() else {
            notice = AppNotice(title: "Horario inválido", message: "Elige una fecha y hora futura.")
            return false
        }

        guard !isSlotUnavailable(doctorID: dentist.id, date: newDate, excluding: appointment.id) else {
            notice = AppNotice(title: "Horario no disponible", message: "Ese doctor ya tiene una cita o bloqueo en ese horario.")
            return false
        }

        var updated = appointment
        updated.id = newID
        updated.doctorID = dentist.id
        updated.doctorName = dentist.name
        updated.date = newDate
        updated.updatedAt = Date()

        if usesFirebase {
            rescheduleFirestoreAppointment(updated, replacing: appointment.id)
        } else {
            replaceLocalAppointment(updated, replacing: appointment.id)
        }

        NotificationScheduler.cancelReminder(for: appointment.id)
        NotificationScheduler.scheduleReminder(for: updated)
        return true
    }

    func delete(_ appointment: Appointment) {
        if usesFirebase {
            deleteFirestoreAppointment(appointment)
        } else {
            allAppointments.removeAll { $0.id == appointment.id }
            persistLocalAppointments()
            refreshVisibleData()
        }

        NotificationScheduler.cancelReminder(for: appointment.id)
    }

    @discardableResult
    func addBlockedTime(dentist: DentistProfile, slot: TimeSlot, on date: Date, reason: String, createdBy: ClinicUser) -> Bool {
        let startDate = ClinicData.date(on: date, slot: slot)

        guard !isSlotTaken(doctorID: dentist.id, date: startDate) else {
            notice = AppNotice(title: "No se puede bloquear", message: "Ya existe una cita en ese horario.")
            return false
        }

        let blockedTime = BlockedTime(
            id: ClinicData.blockID(dentistID: dentist.id, date: startDate),
            dentistID: dentist.id,
            dentistName: dentist.name,
            startDate: startDate,
            endDate: ClinicData.blockEndDate(startDate: startDate),
            reason: reason.trimmed.isEmpty ? "Bloqueo de agenda" : reason.trimmed,
            createdBy: createdBy.displayName,
            createdAt: Date()
        )

        if usesFirebase {
            writeBlockedTimeToFirestore(blockedTime)
        } else {
            allBlockedTimes.removeAll { $0.id == blockedTime.id }
            allBlockedTimes.append(blockedTime)
            persistLocalBlockedTimes()
            refreshVisibleData()
        }

        return true
    }

    func deleteBlockedTime(_ blockedTime: BlockedTime) {
        if usesFirebase {
            deleteFirestoreBlockedTime(blockedTime)
        } else {
            allBlockedTimes.removeAll { $0.id == blockedTime.id }
            persistLocalBlockedTimes()
            refreshVisibleData()
        }
    }

    func submitPayment(for appointment: Appointment, amount: Double, method: String, operationCode: String, note: String) {
        guard amount > 0 else {
            notice = AppNotice(title: "Monto inválido", message: "Ingresa el monto abonado.")
            return
        }

        guard !operationCode.trimmed.isEmpty else {
            notice = AppNotice(title: "Código requerido", message: "Ingresa el código u operación del pago.")
            return
        }

        var updated = appointment
        updated.payment.paidAmount = amount
        updated.payment.method = method
        updated.payment.operationCode = operationCode.trimmed
        updated.payment.note = note.trimmed
        updated.payment.status = .pendingReview
        updated.payment.submittedAt = Date()
        updated.payment.verifiedAt = nil
        updated.updatedAt = Date()

        updateAppointmentRecord(updated, replacing: appointment.id, scheduleNotification: false)
    }

    func updatePaymentStatus(for appointment: Appointment, to status: PaymentStatus) {
        var updated = appointment
        updated.payment.status = status
        updated.payment.verifiedAt = status == .verified ? Date() : nil
        updated.updatedAt = Date()

        updateAppointmentRecord(updated, replacing: appointment.id, scheduleNotification: false)
    }

    @discardableResult
    func requestReschedule(_ appointment: Appointment, dentist: DentistProfile, slot: TimeSlot, on date: Date, reason: String) -> Bool {
        let requestedDate = ClinicData.date(on: date, slot: slot)

        guard requestedDate > Date() else {
            notice = AppNotice(title: "Horario inválido", message: "Elige una fecha y hora futura.")
            return false
        }

        guard !isSlotUnavailable(doctorID: dentist.id, date: requestedDate, excluding: appointment.id) else {
            notice = AppNotice(title: "Horario no disponible", message: "Ese doctor ya tiene una cita o bloqueo en ese horario.")
            return false
        }

        var updated = appointment
        updated.rescheduleRequest = RescheduleRequest(
            id: UUID().uuidString,
            doctorID: dentist.id,
            doctorName: dentist.name,
            requestedDate: requestedDate,
            reason: reason.trimmed,
            status: .pending,
            requestedAt: Date(),
            reviewedAt: nil,
            responseNote: ""
        )
        updated.updatedAt = Date()

        updateAppointmentRecord(updated, replacing: appointment.id, scheduleNotification: false)
        return true
    }

    func respondToReschedule(_ appointment: Appointment, approve: Bool, responseNote: String) {
        guard var request = appointment.rescheduleRequest, request.status == .pending else { return }

        request.reviewedAt = Date()
        request.responseNote = responseNote.trimmed

        if approve {
            guard request.requestedDate > Date() else {
                notice = AppNotice(title: "Horario vencido", message: "La hora solicitada ya pasó.")
                return
            }

            guard !isSlotUnavailable(doctorID: request.doctorID, date: request.requestedDate, excluding: appointment.id) else {
                notice = AppNotice(title: "Horario ocupado", message: "El horario solicitado ya no está disponible.")
                return
            }

            request.status = .approved

            var updated = appointment
            updated.id = Appointment.slotID(doctorID: request.doctorID, date: request.requestedDate)
            updated.doctorID = request.doctorID
            updated.doctorName = request.doctorName
            updated.date = request.requestedDate
            updated.rescheduleRequest = request
            updated.updatedAt = Date()

            updateAppointmentRecord(updated, replacing: appointment.id, scheduleNotification: true)
            NotificationScheduler.cancelReminder(for: appointment.id)
            NotificationScheduler.scheduleReminder(for: updated)
        } else {
            request.status = .rejected

            var updated = appointment
            updated.rescheduleRequest = request
            updated.updatedAt = Date()

            updateAppointmentRecord(updated, replacing: appointment.id, scheduleNotification: false)
        }
    }

    func clinicalRecord(for patientID: String) -> ClinicalRecord? {
        allClinicalRecords.first { $0.patientID == patientID }
    }

    func saveClinicalRecord(_ record: ClinicalRecord) {
        var updated = record
        updated.updatedAt = Date()

        if usesFirebase {
            writeClinicalRecordToFirestore(updated)
        } else {
            allClinicalRecords.removeAll { $0.patientID == updated.patientID }
            allClinicalRecords.append(updated)
            persistLocalClinicalRecords()
            refreshVisibleData()
        }
    }

    func sendMessage(to patient: ClinicUser, appointmentID: String?, body: String, from sender: ClinicUser) {
        let cleanBody = body.trimmed
        guard !cleanBody.isEmpty else { return }

        let message = ClinicMessage(
            id: UUID().uuidString,
            patientID: patient.id,
            patientName: patient.displayName,
            appointmentID: appointmentID,
            senderID: sender.id,
            senderName: sender.displayName,
            senderRole: sender.role,
            body: cleanBody,
            createdAt: Date()
        )

        if usesFirebase {
            writeMessageToFirestore(message)
        } else {
            allMessages.append(message)
            persistLocalMessages()
            refreshVisibleData()
        }
    }

    func messages(for patientID: String) -> [ClinicMessage] {
        messages
            .filter { $0.patientID == patientID }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var usesFirebase: Bool {
        #if canImport(FirebaseFirestore)
        return FirebaseBootstrap.isConfigured
        #else
        return false
        #endif
    }

    private func updateAppointmentRecord(_ appointment: Appointment, replacing oldID: String, scheduleNotification: Bool) {
        if usesFirebase {
            if oldID == appointment.id {
                updateFirestoreAppointment(appointment, scheduleNotification: scheduleNotification)
            } else {
                rescheduleFirestoreAppointment(appointment, replacing: oldID)
            }
        } else {
            replaceLocalAppointment(appointment, replacing: oldID)
        }
    }

    private func replaceLocalAppointment(_ appointment: Appointment, replacing oldID: String) {
        allAppointments.removeAll { $0.id == oldID }
        allAppointments.append(appointment)
        persistLocalAppointments()
        refreshVisibleData()

        if appointment.status == .pending || appointment.status == .confirmed {
            NotificationScheduler.scheduleReminder(for: appointment)
        }
    }

    private func refreshVisibleData() {
        guard let currentUser else {
            appointments = []
            blockedTimes = []
            clinicalRecords = []
            messages = []
            return
        }

        if currentUser.role == .admin {
            appointments = allAppointments.sorted { $0.date < $1.date }
            clinicalRecords = allClinicalRecords.sorted { $0.patientName < $1.patientName }
            messages = allMessages.sorted { $0.createdAt < $1.createdAt }
        } else {
            appointments = allAppointments
                .filter { $0.patientID == currentUser.id }
                .sorted { $0.date < $1.date }
            clinicalRecords = allClinicalRecords
                .filter { $0.patientID == currentUser.id }
                .sorted { $0.updatedAt > $1.updatedAt }
            messages = allMessages
                .filter { $0.patientID == currentUser.id }
                .sorted { $0.createdAt < $1.createdAt }
        }

        blockedTimes = allBlockedTimes.sorted { $0.startDate < $1.startDate }
    }

    private func loadLocalData() {
        loadLocalAppointments()
        loadLocalBlockedTimes()
        loadLocalClinicalRecords()
        loadLocalMessages()
    }

    private func loadLocalAppointments() {
        guard let data = UserDefaults.standard.data(forKey: localStorageKey) else {
            allAppointments = []
            return
        }

        allAppointments = (try? JSONDecoder().decode([Appointment].self, from: data)) ?? []
    }

    private func persistLocalAppointments() {
        guard let data = try? JSONEncoder().encode(allAppointments) else { return }
        UserDefaults.standard.set(data, forKey: localStorageKey)
    }

    private func loadLocalBlockedTimes() {
        guard let data = UserDefaults.standard.data(forKey: localBlockedTimesKey) else {
            allBlockedTimes = []
            return
        }

        allBlockedTimes = (try? JSONDecoder().decode([BlockedTime].self, from: data)) ?? []
    }

    private func persistLocalBlockedTimes() {
        guard let data = try? JSONEncoder().encode(allBlockedTimes) else { return }
        UserDefaults.standard.set(data, forKey: localBlockedTimesKey)
    }

    private func loadLocalClinicalRecords() {
        guard let data = UserDefaults.standard.data(forKey: localClinicalRecordsKey) else {
            allClinicalRecords = []
            return
        }

        allClinicalRecords = (try? JSONDecoder().decode([ClinicalRecord].self, from: data)) ?? []
    }

    private func persistLocalClinicalRecords() {
        guard let data = try? JSONEncoder().encode(allClinicalRecords) else { return }
        UserDefaults.standard.set(data, forKey: localClinicalRecordsKey)
    }

    private func loadLocalMessages() {
        guard let data = UserDefaults.standard.data(forKey: localMessagesKey) else {
            allMessages = []
            return
        }

        allMessages = (try? JSONDecoder().decode([ClinicMessage].self, from: data)) ?? []
    }

    private func persistLocalMessages() {
        guard let data = try? JSONEncoder().encode(allMessages) else { return }
        UserDefaults.standard.set(data, forKey: localMessagesKey)
    }
}

#if canImport(FirebaseFirestore)
private extension AppointmentStore {
    var appointmentsCollection: CollectionReference {
        Firestore.firestore().collection("appointments")
    }

    var blockedTimesCollection: CollectionReference {
        Firestore.firestore().collection("blockedTimes")
    }

    var clinicalRecordsCollection: CollectionReference {
        Firestore.firestore().collection("clinicalRecords")
    }

    var messagesCollection: CollectionReference {
        Firestore.firestore().collection("messages")
    }

    func startFirestoreListeners(for user: ClinicUser) {
        connectionLabel = "Firebase conectado"
        startAppointmentsListener(for: user)
        startBlockedTimesListener()
        startClinicalRecordsListener(for: user)
        startMessagesListener(for: user)
    }

    func startAppointmentsListener(for user: ClinicUser) {
        let query: Query
        if user.role == .admin {
            query = appointmentsCollection
        } else {
            query = appointmentsCollection.whereField("patientID", isEqualTo: user.id)
        }

        appointmentsListener = query.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor in
                guard let self else { return }

                if let error {
                    self.notice = AppNotice(title: "Error de citas", message: error.localizedDescription)
                    return
                }

                self.allAppointments = snapshot?.documents.compactMap { document in
                    Appointment(id: document.documentID, firestoreData: document.data())
                } ?? []

                self.refreshVisibleData()
            }
        }
    }

    func startBlockedTimesListener() {
        blockedTimesListener = blockedTimesCollection.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor in
                guard let self else { return }

                if let error {
                    self.notice = AppNotice(title: "Error de bloqueos", message: error.localizedDescription)
                    return
                }

                self.allBlockedTimes = snapshot?.documents.compactMap { document in
                    BlockedTime(id: document.documentID, firestoreData: document.data())
                } ?? []

                self.refreshVisibleData()
            }
        }
    }

    func startClinicalRecordsListener(for user: ClinicUser) {
        let query: Query
        if user.role == .admin {
            query = clinicalRecordsCollection
        } else {
            query = clinicalRecordsCollection.whereField("patientID", isEqualTo: user.id)
        }

        clinicalRecordsListener = query.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor in
                guard let self else { return }

                if let error {
                    self.notice = AppNotice(title: "Error de fichas", message: error.localizedDescription)
                    return
                }

                self.allClinicalRecords = snapshot?.documents.compactMap { document in
                    ClinicalRecord(id: document.documentID, firestoreData: document.data())
                } ?? []

                self.refreshVisibleData()
            }
        }
    }

    func startMessagesListener(for user: ClinicUser) {
        let query: Query
        if user.role == .admin {
            query = messagesCollection
        } else {
            query = messagesCollection.whereField("patientID", isEqualTo: user.id)
        }

        messagesListener = query.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor in
                guard let self else { return }

                if let error {
                    self.notice = AppNotice(title: "Error de mensajes", message: error.localizedDescription)
                    return
                }

                self.allMessages = snapshot?.documents.compactMap { document in
                    ClinicMessage(id: document.documentID, firestoreData: document.data())
                } ?? []

                self.refreshVisibleData()
            }
        }
    }

    func writeAppointmentToFirestore(_ appointment: Appointment, scheduleNotification: Bool) {
        appointmentsCollection.document(appointment.id).setData(appointment.firestoreData) { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(
                        title: "No se pudo guardar",
                        message: error.localizedDescription
                    )
                    return
                }

                if scheduleNotification {
                    NotificationScheduler.scheduleReminder(for: appointment)
                }
            }
        }
    }

    func updateFirestoreAppointment(_ appointment: Appointment, scheduleNotification: Bool) {
        appointmentsCollection.document(appointment.id).setData(appointment.firestoreData) { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo actualizar", message: error.localizedDescription)
                    return
                }

                if scheduleNotification {
                    NotificationScheduler.scheduleReminder(for: appointment)
                }
            }
        }
    }

    func rescheduleFirestoreAppointment(_ appointment: Appointment, replacing oldID: String) {
        let newReference = appointmentsCollection.document(appointment.id)
        let oldReference = appointmentsCollection.document(oldID)

        newReference.setData(appointment.firestoreData) { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo reagendar", message: error.localizedDescription)
                    return
                }

                if oldID != appointment.id {
                    oldReference.delete()
                }
            }
        }
    }

    func deleteFirestoreAppointment(_ appointment: Appointment) {
        appointmentsCollection.document(appointment.id).delete { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo eliminar", message: error.localizedDescription)
                }
            }
        }
    }

    func writeBlockedTimeToFirestore(_ blockedTime: BlockedTime) {
        blockedTimesCollection.document(blockedTime.id).setData(blockedTime.firestoreData) { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo bloquear", message: error.localizedDescription)
                }
            }
        }
    }

    func deleteFirestoreBlockedTime(_ blockedTime: BlockedTime) {
        blockedTimesCollection.document(blockedTime.id).delete { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo liberar", message: error.localizedDescription)
                }
            }
        }
    }

    func writeClinicalRecordToFirestore(_ record: ClinicalRecord) {
        clinicalRecordsCollection.document(record.patientID).setData(record.firestoreData) { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo guardar ficha", message: error.localizedDescription)
                }
            }
        }
    }

    func writeMessageToFirestore(_ message: ClinicMessage) {
        messagesCollection.document(message.id).setData(message.firestoreData) { error in
            Task { @MainActor [weak self] in
                if let error {
                    self?.notice = AppNotice(title: "No se pudo enviar", message: error.localizedDescription)
                }
            }
        }
    }
}

private extension Appointment {
    init?(id: String, firestoreData data: [String: Any]) {
        guard
            let patientID = data["patientID"] as? String,
            let patientName = data["patientName"] as? String,
            let phone = data["phone"] as? String,
            let email = data["email"] as? String,
            let serviceID = data["serviceID"] as? String,
            let serviceName = data["serviceName"] as? String,
            let doctorID = data["doctorID"] as? String,
            let doctorName = data["doctorName"] as? String,
            let statusRaw = data["status"] as? String,
            let status = AppointmentStatus(rawValue: statusRaw)
        else {
            return nil
        }

        self.id = id
        self.patientID = patientID
        self.patientName = patientName
        self.phone = phone
        self.email = email
        self.serviceID = serviceID
        self.serviceName = serviceName
        self.doctorID = doctorID
        self.doctorName = doctorName
        self.date = (data["date"] as? Timestamp)?.dateValue() ?? Date()
        self.notes = data["notes"] as? String ?? ""
        self.isFirstVisit = data["isFirstVisit"] as? Bool ?? false
        self.status = status
        self.payment = PaymentInfo(
            firestoreData: data["payment"] as? [String: Any],
            fallbackAmount: ClinicData.service(with: serviceID).depositAmount
        )
        self.rescheduleRequest = RescheduleRequest(firestoreData: data["rescheduleRequest"] as? [String: Any])
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
        self.updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue() ?? Date()
    }

    var firestoreData: [String: Any] {
        var data: [String: Any] = [
            "patientID": patientID,
            "patientName": patientName,
            "phone": phone,
            "email": email,
            "serviceID": serviceID,
            "serviceName": serviceName,
            "doctorID": doctorID,
            "doctorName": doctorName,
            "date": Timestamp(date: date),
            "notes": notes,
            "isFirstVisit": isFirstVisit,
            "status": status.rawValue,
            "payment": payment.firestoreData,
            "createdAt": Timestamp(date: createdAt),
            "updatedAt": Timestamp(date: updatedAt)
        ]

        data["rescheduleRequest"] = rescheduleRequest.map { $0.firestoreData as Any } ?? NSNull()
        return data
    }
}

private extension PaymentInfo {
    init(firestoreData data: [String: Any]?, fallbackAmount: Double) {
        let statusRaw = data?["status"] as? String

        self.requiredAmount = data?["requiredAmount"] as? Double ?? fallbackAmount
        self.paidAmount = data?["paidAmount"] as? Double ?? 0
        self.method = data?["method"] as? String ?? ""
        self.operationCode = data?["operationCode"] as? String ?? ""
        self.note = data?["note"] as? String ?? ""
        self.status = PaymentStatus(rawValue: statusRaw ?? "") ?? .unpaid
        self.submittedAt = (data?["submittedAt"] as? Timestamp)?.dateValue()
        self.verifiedAt = (data?["verifiedAt"] as? Timestamp)?.dateValue()
        self.paymentLink = data?["paymentLink"] as? String ?? ClinicData.paymentURLString
    }

    var firestoreData: [String: Any] {
        [
            "requiredAmount": requiredAmount,
            "paidAmount": paidAmount,
            "method": method,
            "operationCode": operationCode,
            "note": note,
            "status": status.rawValue,
            "submittedAt": submittedAt.map { Timestamp(date: $0) as Any } ?? NSNull(),
            "verifiedAt": verifiedAt.map { Timestamp(date: $0) as Any } ?? NSNull(),
            "paymentLink": paymentLink
        ]
    }
}

private extension RescheduleRequest {
    init?(firestoreData data: [String: Any]?) {
        guard
            let data,
            let id = data["id"] as? String,
            let doctorID = data["doctorID"] as? String,
            let doctorName = data["doctorName"] as? String,
            let requestedDate = (data["requestedDate"] as? Timestamp)?.dateValue(),
            let statusRaw = data["status"] as? String,
            let status = RescheduleRequestStatus(rawValue: statusRaw)
        else {
            return nil
        }

        self.id = id
        self.doctorID = doctorID
        self.doctorName = doctorName
        self.requestedDate = requestedDate
        self.reason = data["reason"] as? String ?? ""
        self.status = status
        self.requestedAt = (data["requestedAt"] as? Timestamp)?.dateValue() ?? Date()
        self.reviewedAt = (data["reviewedAt"] as? Timestamp)?.dateValue()
        self.responseNote = data["responseNote"] as? String ?? ""
    }

    var firestoreData: [String: Any] {
        [
            "id": id,
            "doctorID": doctorID,
            "doctorName": doctorName,
            "requestedDate": Timestamp(date: requestedDate),
            "reason": reason,
            "status": status.rawValue,
            "requestedAt": Timestamp(date: requestedAt),
            "reviewedAt": reviewedAt.map { Timestamp(date: $0) as Any } ?? NSNull(),
            "responseNote": responseNote
        ]
    }
}

private extension BlockedTime {
    init?(id: String, firestoreData data: [String: Any]) {
        guard
            let dentistID = data["dentistID"] as? String,
            let dentistName = data["dentistName"] as? String,
            let startDate = (data["startDate"] as? Timestamp)?.dateValue(),
            let endDate = (data["endDate"] as? Timestamp)?.dateValue()
        else {
            return nil
        }

        self.id = id
        self.dentistID = dentistID
        self.dentistName = dentistName
        self.startDate = startDate
        self.endDate = endDate
        self.reason = data["reason"] as? String ?? "Bloqueo de agenda"
        self.createdBy = data["createdBy"] as? String ?? "Clínica"
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
    }

    var firestoreData: [String: Any] {
        [
            "dentistID": dentistID,
            "dentistName": dentistName,
            "startDate": Timestamp(date: startDate),
            "endDate": Timestamp(date: endDate),
            "reason": reason,
            "createdBy": createdBy,
            "createdAt": Timestamp(date: createdAt)
        ]
    }
}

private extension ClinicalRecord {
    init?(id: String, firestoreData data: [String: Any]) {
        guard
            let patientID = data["patientID"] as? String,
            let patientName = data["patientName"] as? String
        else {
            return nil
        }

        self.patientID = patientID.isEmpty ? id : patientID
        self.patientName = patientName
        self.phone = data["phone"] as? String ?? ""
        self.email = data["email"] as? String ?? ""
        self.allergies = data["allergies"] as? String ?? ""
        self.medicalHistory = data["medicalHistory"] as? String ?? ""
        self.medications = data["medications"] as? String ?? ""
        self.doctorNotes = data["doctorNotes"] as? String ?? ""
        self.attachments = (data["attachments"] as? [[String: Any]])?.compactMap { attachmentData in
            ClinicalAttachment(firestoreData: attachmentData)
        } ?? []
        self.updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue() ?? Date()
    }

    var firestoreData: [String: Any] {
        [
            "patientID": patientID,
            "patientName": patientName,
            "phone": phone,
            "email": email,
            "allergies": allergies,
            "medicalHistory": medicalHistory,
            "medications": medications,
            "doctorNotes": doctorNotes,
            "attachments": attachments.map(\.firestoreData),
            "updatedAt": Timestamp(date: updatedAt)
        ]
    }
}

private extension ClinicalAttachment {
    init?(firestoreData data: [String: Any]) {
        guard let title = data["title"] as? String else { return nil }

        self.id = data["id"] as? String ?? UUID().uuidString
        self.title = title
        self.url = data["url"] as? String ?? ""
        self.note = data["note"] as? String ?? ""
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
    }

    var firestoreData: [String: Any] {
        [
            "id": id,
            "title": title,
            "url": url,
            "note": note,
            "createdAt": Timestamp(date: createdAt)
        ]
    }
}

private extension ClinicMessage {
    init?(id: String, firestoreData data: [String: Any]) {
        guard
            let patientID = data["patientID"] as? String,
            let patientName = data["patientName"] as? String,
            let senderID = data["senderID"] as? String,
            let senderName = data["senderName"] as? String,
            let senderRoleRaw = data["senderRole"] as? String,
            let senderRole = UserRole(rawValue: senderRoleRaw),
            let body = data["body"] as? String
        else {
            return nil
        }

        self.id = id
        self.patientID = patientID
        self.patientName = patientName
        self.appointmentID = data["appointmentID"] as? String
        self.senderID = senderID
        self.senderName = senderName
        self.senderRole = senderRole
        self.body = body
        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? Date()
    }

    var firestoreData: [String: Any] {
        [
            "patientID": patientID,
            "patientName": patientName,
            "appointmentID": appointmentID.map { $0 as Any } ?? NSNull(),
            "senderID": senderID,
            "senderName": senderName,
            "senderRole": senderRole.rawValue,
            "body": body,
            "createdAt": Timestamp(date: createdAt)
        ]
    }
}
#else
private extension AppointmentStore {
    func startFirestoreListeners(for user: ClinicUser) {
        connectionLabel = "Modo local"
        loadLocalData()
        refreshVisibleData()
    }

    func writeAppointmentToFirestore(_ appointment: Appointment, scheduleNotification: Bool) {
        allAppointments.append(appointment)
        persistLocalAppointments()
        refreshVisibleData()

        if scheduleNotification {
            NotificationScheduler.scheduleReminder(for: appointment)
        }
    }

    func updateFirestoreAppointment(_ appointment: Appointment, scheduleNotification: Bool) {
        replaceLocalAppointment(appointment, replacing: appointment.id)

        if scheduleNotification {
            NotificationScheduler.scheduleReminder(for: appointment)
        }
    }

    func rescheduleFirestoreAppointment(_ appointment: Appointment, replacing oldID: String) {
        replaceLocalAppointment(appointment, replacing: oldID)
    }

    func deleteFirestoreAppointment(_ appointment: Appointment) {
        allAppointments.removeAll { $0.id == appointment.id }
        persistLocalAppointments()
        refreshVisibleData()
    }

    func writeBlockedTimeToFirestore(_ blockedTime: BlockedTime) {
        allBlockedTimes.removeAll { $0.id == blockedTime.id }
        allBlockedTimes.append(blockedTime)
        persistLocalBlockedTimes()
        refreshVisibleData()
    }

    func deleteFirestoreBlockedTime(_ blockedTime: BlockedTime) {
        allBlockedTimes.removeAll { $0.id == blockedTime.id }
        persistLocalBlockedTimes()
        refreshVisibleData()
    }

    func writeClinicalRecordToFirestore(_ record: ClinicalRecord) {
        allClinicalRecords.removeAll { $0.patientID == record.patientID }
        allClinicalRecords.append(record)
        persistLocalClinicalRecords()
        refreshVisibleData()
    }

    func writeMessageToFirestore(_ message: ClinicMessage) {
        allMessages.append(message)
        persistLocalMessages()
        refreshVisibleData()
    }
}
#endif
