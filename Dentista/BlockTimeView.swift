//
//  BlockTimeView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct BlockTimeView: View {
    @Environment(\.dismiss) private var dismiss
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore

    @State private var selectedDentistID = ClinicData.dentists[0].id
    @State private var selectedDate = Date()
    @State private var selectedSlotID = ClinicData.dentists[0].slotIDs[0]
    @State private var reason = ""

    private var selectedDentist: DentistProfile {
        ClinicData.dentist(with: selectedDentistID)
    }

    private var availableSlots: [TimeSlot] {
        ClinicData.availableSlots(for: selectedDentist.id, on: selectedDate)
    }

    private var selectedSlot: TimeSlot? {
        availableSlots.first { $0.id == selectedSlotID }
    }

    private var selectedDateTime: Date? {
        guard let selectedSlot else { return nil }
        return ClinicData.date(on: selectedDate, slot: selectedSlot)
    }

    private var bookingRange: ClosedRange<Date> {
        let now = Date()
        let endDate = Calendar.current.date(byAdding: .year, value: 1, to: now) ?? now
        return now...endDate
    }

    private var canSave: Bool {
        guard let selectedDateTime else { return false }
        return selectedDateTime > Date() &&
            !store.isSlotTaken(doctorID: selectedDentist.id, date: selectedDateTime) &&
            !store.isSlotBlocked(doctorID: selectedDentist.id, date: selectedDateTime)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Panel {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(title: "Bloquear horario", subtitle: "Ese espacio quedará cerrado para nuevas reservas")

                            ForEach(ClinicData.dentists) { dentist in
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
                            SectionTitle(title: "Fecha y hora", subtitle: selectedDateTime?.appointmentText ?? "Sin horario")

                            DatePicker("Fecha", selection: $selectedDate, in: bookingRange, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                                .onChange(of: selectedDate) { _, _ in normalizeSlot() }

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
                        }
                    }

                    Panel {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "Motivo", subtitle: "Visible para la clínica")

                            TextField("Ej. Almuerzo, reunión, emergencia, vacaciones", text: $reason, axis: .vertical)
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
                        save()
                    } label: {
                        Label("Guardar bloqueo", systemImage: "calendar.badge.minus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicIndigo)
                    .disabled(!canSave)
                }
                .padding(18)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Bloqueo")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                }
            }
            .onAppear(perform: normalizeSlot)
        }
    }

    private func normalizeSlot() {
        if !availableSlots.contains(where: { $0.id == selectedSlotID }) {
            selectedSlotID = availableSlots.first?.id ?? ClinicData.slots[0].id
        }
    }

    private func save() {
        guard let selectedSlot else { return }

        if store.addBlockedTime(dentist: selectedDentist, slot: selectedSlot, on: selectedDate, reason: reason, createdBy: user) {
            dismiss()
        }
    }
}
