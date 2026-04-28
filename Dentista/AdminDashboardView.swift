//
//  AdminDashboardView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct AdminDashboardView: View {
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore
    @State private var filter: AppointmentFilter = .today
    @State private var showingBlockTime = false

    private var filteredAppointments: [Appointment] {
        ClinicData.filteredAppointments(store.appointments, by: filter)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroPanel
                    statsGrid
                    blockedTimesPanel
                    availabilityPanel
                    agendaPanel
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Administración")
            .sheet(isPresented: $showingBlockTime) {
                BlockTimeView(user: user, store: store)
            }
        }
    }

    private var heroPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label(user.displayName, systemImage: "lock.shield.fill")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Spacer()

                Image(systemName: "calendar")
                    .font(.title2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Panel de la clínica")
                    .font(.largeTitle.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)

                Text("Confirma, cancela, completa o reagenda citas desde una agenda sincronizada.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(
            LinearGradient(
                colors: [.clinicNavy, .clinicTeal],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            StatTile(title: "Hoy", value: "\(store.todayCount)", icon: "calendar", color: .clinicIndigo)
            StatTile(title: "Pendientes", value: "\(store.pendingCount)", icon: "clock.fill", color: .clinicAmber)
            StatTile(title: "Confirmadas", value: "\(store.confirmedCount)", icon: "checkmark.seal.fill", color: .clinicTeal)
            StatTile(title: "Pagos por revisar", value: "\(store.pendingPaymentCount)", icon: "creditcard.fill", color: .clinicGreen)
            StatTile(title: "Cambios pedidos", value: "\(store.pendingRescheduleCount)", icon: "calendar.badge.clock", color: .clinicIndigo)
            StatTile(title: "Total visible", value: "\(store.appointments.count)", icon: "list.clipboard.fill", color: .clinicNavy)
        }
    }

    private var blockedTimesPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Bloqueos de agenda", subtitle: "Cierra horarios por almuerzo, emergencia, descanso o vacaciones")

                Button {
                    showingBlockTime = true
                } label: {
                    Label("Bloquear horario", systemImage: "calendar.badge.minus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.clinicIndigo)

                if store.blockedTimes.isEmpty {
                    InlineNotice(icon: "calendar", text: "No hay horarios bloqueados.", color: .clinicTeal)
                } else {
                    VStack(spacing: 10) {
                        ForEach(store.blockedTimes) { blockedTime in
                            HStack(alignment: .top, spacing: 12) {
                                IconBadge(icon: "calendar.badge.minus", color: .clinicCoral)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(blockedTime.dentistName)
                                        .font(.headline)
                                    Text(blockedTime.startDate.appointmentText)
                                        .font(.subheadline.weight(.semibold))
                                    Text(blockedTime.reason)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Button(role: .destructive) {
                                    store.deleteBlockedTime(blockedTime)
                                } label: {
                                    Image(systemName: "trash.fill")
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(12)
                            .background(Color.clinicBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var availabilityPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Disponibilidad por doctor", subtitle: "Horarios configurados para reservas")

            ForEach(ClinicData.dentists) { dentist in
                Panel {
                    HStack(alignment: .top, spacing: 12) {
                        IconBadge(icon: dentist.icon, color: .clinicIndigo)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(dentist.name)
                                .font(.headline)
                            Text(dentist.specialty)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(dentist.schedule)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.clinicTeal)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(dentist.slotIDs, id: \.self) { slotID in
                                        Text(ClinicData.slot(with: slotID).label)
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 6)
                                            .background(Color.clinicTeal.opacity(0.08), in: Capsule())
                                            .foregroundStyle(Color.clinicNavy)
                                    }
                                }
                            }
                        }

                        Spacer()
                    }
                }
            }
        }
    }

    private var agendaPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Agenda", subtitle: "Gestión rápida de citas")

            Picker("Filtro", selection: $filter) {
                ForEach([AppointmentFilter.today, .pending, .active, .completed, .all]) { option in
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
    }
}
