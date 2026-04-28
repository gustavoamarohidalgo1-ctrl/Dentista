//
//  NotificationScheduler.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import Foundation
import UserNotifications

enum NotificationScheduler {
    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
    }

    static func scheduleReminder(for appointment: Appointment) {
        guard appointment.status == .pending || appointment.status == .confirmed else { return }

        let center = UNUserNotificationCenter.current()
        let identifier = reminderIdentifier(for: appointment.id)

        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard let reminderDate = reminderDate(for: appointment.date) else { return }

        let content = UNMutableNotificationContent()
        content.title = "Recordatorio de cita dental"
        content.body = "\(appointment.patientName), tu cita de \(appointment.serviceName) es \(appointment.date.appointmentText)."
        content.sound = .default
        content.badge = 1

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminderDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.add(request)
    }

    static func cancelReminder(for appointmentID: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [reminderIdentifier(for: appointmentID)])
    }

    private static func reminderIdentifier(for appointmentID: String) -> String {
        "appointment-reminder-\(appointmentID)"
    }

    private static func reminderDate(for appointmentDate: Date) -> Date? {
        let now = Date()
        guard appointmentDate > now else { return nil }

        if let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: appointmentDate), dayBefore > now {
            return dayBefore
        }

        if let hourBefore = Calendar.current.date(byAdding: .hour, value: -1, to: appointmentDate), hourBefore > now {
            return hourBefore
        }

        return Calendar.current.date(byAdding: .minute, value: 1, to: now)
    }
}
