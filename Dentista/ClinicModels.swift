//
//  ClinicModels.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import Foundation
import SwiftUI

enum UserRole: String, Codable, CaseIterable, Identifiable {
    case patient
    case admin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .patient:
            return "Paciente"
        case .admin:
            return "Clínica"
        }
    }

    var icon: String {
        switch self {
        case .patient:
            return "person.fill"
        case .admin:
            return "cross.case.fill"
        }
    }
}

struct ClinicUser: Codable, Equatable, Identifiable {
    var id: String
    var displayName: String
    var email: String
    var phone: String
    var role: UserRole
}

struct DentalService: Identifiable, Equatable {
    let id: String
    let name: String
    let icon: String
    let duration: String
    let price: String
    let depositAmount: Double
    let summary: String
    let tint: Color
    let doctorIDs: [String]
}

struct DentistProfile: Identifiable, Equatable {
    let id: String
    let name: String
    let specialty: String
    let schedule: String
    let icon: String
    let workingWeekdays: [Int]
    let slotIDs: [String]
}

struct TimeSlot: Identifiable, Codable, Hashable {
    let id: String
    let label: String
    let hour: Int
    let minute: Int
}

enum AppointmentStatus: String, Codable, CaseIterable, Identifiable {
    case pending
    case confirmed
    case completed
    case cancelled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pending:
            return "Pendiente"
        case .confirmed:
            return "Confirmada"
        case .completed:
            return "Atendida"
        case .cancelled:
            return "Cancelada"
        }
    }

    var icon: String {
        switch self {
        case .pending:
            return "clock.fill"
        case .confirmed:
            return "checkmark.seal.fill"
        case .completed:
            return "checkmark.circle.fill"
        case .cancelled:
            return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .pending:
            return .clinicAmber
        case .confirmed:
            return .clinicTeal
        case .completed:
            return .clinicGreen
        case .cancelled:
            return .clinicCoral
        }
    }
}

enum PaymentStatus: String, Codable, CaseIterable, Identifiable {
    case unpaid
    case pendingReview
    case verified
    case rejected

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unpaid:
            return "Depósito pendiente"
        case .pendingReview:
            return "Depósito por revisar"
        case .verified:
            return "Depósito verificado"
        case .rejected:
            return "Depósito observado"
        }
    }

    var icon: String {
        switch self {
        case .unpaid:
            return "creditcard.fill"
        case .pendingReview:
            return "hourglass"
        case .verified:
            return "checkmark.seal.fill"
        case .rejected:
            return "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch self {
        case .unpaid:
            return .clinicAmber
        case .pendingReview:
            return .clinicIndigo
        case .verified:
            return .clinicGreen
        case .rejected:
            return .clinicCoral
        }
    }
}

struct PaymentInfo: Codable, Equatable {
    var requiredAmount: Double
    var paidAmount: Double
    var method: String
    var operationCode: String
    var note: String
    var status: PaymentStatus
    var submittedAt: Date?
    var verifiedAt: Date?
    var paymentLink: String

    static func deposit(requiredAmount: Double, paymentLink: String) -> PaymentInfo {
        PaymentInfo(
            requiredAmount: requiredAmount,
            paidAmount: 0,
            method: "",
            operationCode: "",
            note: "",
            status: .unpaid,
            submittedAt: nil,
            verifiedAt: nil,
            paymentLink: paymentLink
        )
    }
}

enum RescheduleRequestStatus: String, Codable, CaseIterable, Identifiable {
    case pending
    case approved
    case rejected

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pending:
            return "Cambio solicitado"
        case .approved:
            return "Cambio aprobado"
        case .rejected:
            return "Cambio rechazado"
        }
    }

    var icon: String {
        switch self {
        case .pending:
            return "calendar.badge.clock"
        case .approved:
            return "calendar.badge.checkmark"
        case .rejected:
            return "calendar.badge.exclamationmark"
        }
    }

    var color: Color {
        switch self {
        case .pending:
            return .clinicAmber
        case .approved:
            return .clinicGreen
        case .rejected:
            return .clinicCoral
        }
    }
}

struct RescheduleRequest: Codable, Equatable, Identifiable {
    var id: String
    var doctorID: String
    var doctorName: String
    var requestedDate: Date
    var reason: String
    var status: RescheduleRequestStatus
    var requestedAt: Date
    var reviewedAt: Date?
    var responseNote: String
}

struct Appointment: Identifiable, Codable, Equatable {
    var id: String
    var patientID: String
    var patientName: String
    var phone: String
    var email: String
    var serviceID: String
    var serviceName: String
    var doctorID: String
    var doctorName: String
    var date: Date
    var notes: String
    var isFirstVisit: Bool
    var status: AppointmentStatus
    var payment: PaymentInfo
    var rescheduleRequest: RescheduleRequest?
    var createdAt: Date
    var updatedAt: Date

    static func slotID(doctorID: String, date: Date) -> String {
        "\(doctorID)_\(DateFormatter.slotIdentifier.string(from: date))"
    }
}

struct BlockedTime: Identifiable, Codable, Equatable {
    var id: String
    var dentistID: String
    var dentistName: String
    var startDate: Date
    var endDate: Date
    var reason: String
    var createdBy: String
    var createdAt: Date

    func contains(_ date: Date) -> Bool {
        date >= startDate && date < endDate
    }
}

struct ClinicalAttachment: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var url: String
    var note: String
    var createdAt: Date
}

struct ClinicalRecord: Identifiable, Codable, Equatable {
    var id: String { patientID }
    var patientID: String
    var patientName: String
    var phone: String
    var email: String
    var allergies: String
    var medicalHistory: String
    var medications: String
    var doctorNotes: String
    var attachments: [ClinicalAttachment]
    var updatedAt: Date

    static func empty(for appointment: Appointment) -> ClinicalRecord {
        ClinicalRecord(
            patientID: appointment.patientID,
            patientName: appointment.patientName,
            phone: appointment.phone,
            email: appointment.email,
            allergies: "",
            medicalHistory: "",
            medications: "",
            doctorNotes: "",
            attachments: [],
            updatedAt: Date()
        )
    }

    static func empty(for user: ClinicUser) -> ClinicalRecord {
        ClinicalRecord(
            patientID: user.id,
            patientName: user.displayName,
            phone: user.phone,
            email: user.email,
            allergies: "",
            medicalHistory: "",
            medications: "",
            doctorNotes: "",
            attachments: [],
            updatedAt: Date()
        )
    }
}

struct ClinicMessage: Identifiable, Codable, Equatable {
    var id: String
    var patientID: String
    var patientName: String
    var appointmentID: String?
    var senderID: String
    var senderName: String
    var senderRole: UserRole
    var body: String
    var createdAt: Date
}

enum AppointmentFilter: String, CaseIterable, Identifiable {
    case active
    case today
    case pending
    case completed
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active:
            return "Activas"
        case .today:
            return "Hoy"
        case .pending:
            return "Pendientes"
        case .completed:
            return "Atendidas"
        case .all:
            return "Todas"
        }
    }
}

struct AppNotice: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedEmail: String {
        trimmed.lowercased()
    }

    var phoneDigits: String {
        filter(\.isNumber)
    }
}

extension Date {
    var appointmentText: String {
        DateFormatter.appointmentFormatter.string(from: self)
    }

    var shortDayText: String {
        DateFormatter.shortDayFormatter.string(from: self)
    }

    var shortTimeText: String {
        DateFormatter.shortTimeFormatter.string(from: self)
    }
}

extension Double {
    var solText: String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "es_PE")
        formatter.numberStyle = .currency
        formatter.currencyCode = "PEN"
        formatter.maximumFractionDigits = truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
        return formatter.string(from: NSNumber(value: self)) ?? "S/ \(self)"
    }
}

extension DateFormatter {
    static let appointmentFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_PE")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    static let shortDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_PE")
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()

    static let shortTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_PE")
        formatter.timeStyle = .short
        return formatter
    }()

    static let slotIdentifier: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMddHHmm"
        return formatter
    }()
}

extension Color {
    static let clinicBackground = Color(red: 0.95, green: 0.98, blue: 0.98)
    static let clinicLine = Color(red: 0.84, green: 0.89, blue: 0.90)
    static let clinicTeal = Color(red: 0.00, green: 0.48, blue: 0.52)
    static let clinicNavy = Color(red: 0.09, green: 0.18, blue: 0.28)
    static let clinicIndigo = Color(red: 0.28, green: 0.32, blue: 0.68)
    static let clinicGreen = Color(red: 0.13, green: 0.55, blue: 0.33)
    static let clinicAmber = Color(red: 0.85, green: 0.51, blue: 0.08)
    static let clinicCoral = Color(red: 0.82, green: 0.25, blue: 0.24)
}
