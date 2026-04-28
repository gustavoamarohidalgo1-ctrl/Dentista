//
//  ClinicData.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import Foundation
import SwiftUI

enum ClinicData {
    static let services: [DentalService] = [
        DentalService(
            id: "limpieza",
            name: "Limpieza dental",
            icon: "sparkles",
            duration: "45 min",
            price: "S/ 80",
            depositAmount: 25,
            summary: "Profilaxis, pulido y revisión general.",
            tint: .clinicTeal,
            doctorIDs: ["dra-valeria", "dr-martin", "dra-camila"]
        ),
        DentalService(
            id: "ortodoncia",
            name: "Ortodoncia",
            icon: "face.smiling",
            duration: "60 min",
            price: "S/ 120",
            depositAmount: 40,
            summary: "Evaluación para brackets y alineadores.",
            tint: .clinicIndigo,
            doctorIDs: ["dr-martin"]
        ),
        DentalService(
            id: "blanqueamiento",
            name: "Blanqueamiento",
            icon: "sun.max.fill",
            duration: "50 min",
            price: "S/ 180",
            depositAmount: 60,
            summary: "Tratamiento estético para aclarar tu sonrisa.",
            tint: .clinicAmber,
            doctorIDs: ["dra-valeria", "dr-martin"]
        ),
        DentalService(
            id: "emergencia",
            name: "Emergencia dental",
            icon: "bolt.fill",
            duration: "30 min",
            price: "Desde S/ 60",
            depositAmount: 20,
            summary: "Dolor, fracturas, inflamación o urgencias.",
            tint: .clinicCoral,
            doctorIDs: ["dra-valeria", "dr-martin"]
        ),
        DentalService(
            id: "ninos",
            name: "Odontopediatría",
            icon: "person.2.fill",
            duration: "40 min",
            price: "S/ 70",
            depositAmount: 20,
            summary: "Cuidado dental para niños y adolescentes.",
            tint: .clinicGreen,
            doctorIDs: ["dra-camila"]
        )
    ]

    static let dentists: [DentistProfile] = [
        DentistProfile(
            id: "dra-valeria",
            name: "Dra. Valeria Rojas",
            specialty: "Odontología integral",
            schedule: "Lun - Vie",
            icon: "person.crop.circle.badge.checkmark",
            workingWeekdays: [2, 3, 4, 5, 6],
            slotIDs: ["0900", "1000", "1100", "1200", "1500", "1600", "1700", "1800"]
        ),
        DentistProfile(
            id: "dr-martin",
            name: "Dr. Martín Salas",
            specialty: "Ortodoncia y estética",
            schedule: "Mar - Sáb",
            icon: "person.crop.circle",
            workingWeekdays: [3, 4, 5, 6, 7],
            slotIDs: ["1000", "1100", "1200", "1500", "1600", "1700", "1800"]
        ),
        DentistProfile(
            id: "dra-camila",
            name: "Dra. Camila Torres",
            specialty: "Odontopediatría",
            schedule: "Lun - Jue",
            icon: "person.crop.circle.fill",
            workingWeekdays: [2, 3, 4, 5],
            slotIDs: ["0900", "1000", "1100", "1200", "1500", "1600"]
        )
    ]

    static let slots: [TimeSlot] = [
        TimeSlot(id: "0900", label: "9:00", hour: 9, minute: 0),
        TimeSlot(id: "1000", label: "10:00", hour: 10, minute: 0),
        TimeSlot(id: "1100", label: "11:00", hour: 11, minute: 0),
        TimeSlot(id: "1200", label: "12:00", hour: 12, minute: 0),
        TimeSlot(id: "1500", label: "3:00", hour: 15, minute: 0),
        TimeSlot(id: "1600", label: "4:00", hour: 16, minute: 0),
        TimeSlot(id: "1700", label: "5:00", hour: 17, minute: 0),
        TimeSlot(id: "1800", label: "6:00", hour: 18, minute: 0)
    ]

    static let paymentURLString = "https://clinicasonrisa.com/pagos"

    static let paymentMethods = [
        "Yape",
        "Plin",
        "Tarjeta",
        "Transferencia"
    ]

    static func service(with id: String) -> DentalService {
        services.first { $0.id == id } ?? services[0]
    }

    static func dentist(with id: String) -> DentistProfile {
        dentists.first { $0.id == id } ?? dentists[0]
    }

    static func slot(with id: String) -> TimeSlot {
        slots.first { $0.id == id } ?? slots[0]
    }

    static func slot(matching date: Date) -> TimeSlot {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return slots.first { $0.hour == components.hour && $0.minute == components.minute } ?? slots[0]
    }

    static func compatibleDentists(for serviceID: String) -> [DentistProfile] {
        let service = service(with: serviceID)
        return dentists.filter { service.doctorIDs.contains($0.id) }
    }

    static func availableSlots(for dentistID: String, on date: Date) -> [TimeSlot] {
        let dentist = dentist(with: dentistID)
        let weekday = Calendar.current.component(.weekday, from: date)

        guard dentist.workingWeekdays.contains(weekday) else { return [] }

        return slots.filter { dentist.slotIDs.contains($0.id) }
    }

    static func date(on date: Date, slot: TimeSlot) -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        components.hour = slot.hour
        components.minute = slot.minute
        return Calendar.current.date(from: components) ?? date
    }

    static func filteredAppointments(_ appointments: [Appointment], by filter: AppointmentFilter) -> [Appointment] {
        let calendar = Calendar.current
        let today = Date()

        switch filter {
        case .active:
            return appointments
                .filter { $0.status == .pending || $0.status == .confirmed }
                .sorted { $0.date < $1.date }
        case .today:
            return appointments
                .filter { calendar.isDate($0.date, inSameDayAs: today) }
                .sorted { $0.date < $1.date }
        case .pending:
            return appointments
                .filter { $0.status == .pending }
                .sorted { $0.date < $1.date }
        case .completed:
            return appointments
                .filter { $0.status == .completed }
                .sorted { $0.date > $1.date }
        case .all:
            return appointments.sorted { $0.date > $1.date }
        }
    }

    static func blockID(dentistID: String, date: Date) -> String {
        "block_\(dentistID)_\(DateFormatter.slotIdentifier.string(from: date))"
    }

    static func blockEndDate(startDate: Date) -> Date {
        Calendar.current.date(byAdding: .minute, value: 59, to: startDate) ?? startDate
    }

    static func recentPatients(from appointments: [Appointment], messages: [ClinicMessage]) -> [ClinicUser] {
        var usersByID: [String: ClinicUser] = [:]

        for appointment in appointments {
            usersByID[appointment.patientID] = ClinicUser(
                id: appointment.patientID,
                displayName: appointment.patientName,
                email: appointment.email,
                phone: appointment.phone,
                role: .patient
            )
        }

        for message in messages {
            if usersByID[message.patientID] == nil {
                usersByID[message.patientID] = ClinicUser(
                    id: message.patientID,
                    displayName: message.patientName,
                    email: "",
                    phone: "",
                    role: .patient
                )
            }
        }

        return usersByID.values.sorted { $0.displayName < $1.displayName }
    }
}
