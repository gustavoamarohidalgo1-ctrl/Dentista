//
//  DashboardView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct DashboardView: View {
    let user: ClinicUser
    @ObservedObject var store: AppointmentStore
    @Binding var selectedTab: AppTab

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroPanel
                    statsGrid
                    nextAppointmentPanel
                    servicesPreview
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Inicio")
        }
    }

    private var heroPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("Hola, \(user.displayName)", systemImage: "person.fill")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Spacer()

                Image(systemName: "cross.case.fill")
                    .font(.title2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Tu sonrisa, bien cuidada")
                    .font(.largeTitle.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)

                Text("Reserva una cita, revisa tu historial y recibe recordatorios antes de cada atención.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.86))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                selectedTab = .booking
            } label: {
                Label("Reservar cita", systemImage: "calendar.badge.plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(Color.clinicNavy)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(
            LinearGradient(
                colors: [.clinicTeal, .clinicNavy],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            StatTile(title: "Pendientes", value: "\(store.pendingCount)", icon: "clock.fill", color: .clinicAmber)
            StatTile(title: "Confirmadas", value: "\(store.confirmedCount)", icon: "checkmark.seal.fill", color: .clinicTeal)
        }
    }

    @ViewBuilder
    private var nextAppointmentPanel: some View {
        if let appointment = store.upcomingAppointments.first {
            Panel {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(title: "Próxima cita", subtitle: appointment.date.appointmentText)

                    HStack(alignment: .top, spacing: 12) {
                        IconBadge(icon: appointment.status.icon, color: appointment.status.color)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(appointment.serviceName)
                                .font(.headline)
                            Text(appointment.doctorName)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(appointment.status.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(appointment.status.color)
                        }

                        Spacer()

                        StatusPill(status: appointment.status)
                    }
                }
            }
        } else {
            Panel {
                HStack(spacing: 14) {
                    IconBadge(icon: "calendar.badge.plus", color: .clinicTeal)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Aún no tienes citas")
                            .font(.headline)
                        Text("Cuando reserves, aparecerá aquí tu próxima atención.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }
            }
        }
    }

    private var servicesPreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Servicios", subtitle: "Tratamientos principales")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(ClinicData.services) { service in
                        ServicePreviewCard(service: service)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}
