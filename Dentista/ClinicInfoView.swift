//
//  ClinicInfoView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct ClinicInfoView: View {
    let user: ClinicUser
    @ObservedObject var session: SessionStore
    @ObservedObject var store: AppointmentStore
    let connectionLabel: String
    @State private var showingClinicalRecord = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    accountPanel
                    contactPanel
                    hoursPanel
                    teamPanel
                    emergencyPanel
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(Color.clinicBackground.ignoresSafeArea())
            .navigationTitle("Clínica")
            .sheet(isPresented: $showingClinicalRecord) {
                ClinicalRecordView(store: store, user: user, appointment: nil)
            }
        }
    }

    private var accountPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Cuenta", subtitle: "\(user.role.title) · \(connectionLabel)")

                InfoRow(icon: user.role.icon, title: "Nombre", value: user.displayName)
                InfoRow(icon: "envelope.fill", title: "Correo", value: user.email)

                if !user.phone.isEmpty {
                    InfoRow(icon: "phone.fill", title: "Teléfono", value: user.phone)
                }

                if user.role == .patient {
                    Button {
                        showingClinicalRecord = true
                    } label: {
                        Label("Ver ficha clínica", systemImage: "doc.text.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.clinicIndigo)
                }

                Button(role: .destructive) {
                    session.signOut()
                } label: {
                    Label("Cerrar sesión", systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var contactPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "Clínica Sonrisa", subtitle: "Atención dental familiar")

                InfoRow(icon: "mappin.and.ellipse", title: "Dirección", value: "Av. Principal 123, Consultorio 204")
                InfoRow(icon: "phone.fill", title: "Teléfono", value: "+51 999 999 999")
                InfoRow(icon: "envelope.fill", title: "Correo", value: "reservas@clinicasonrisa.com")

                HStack(spacing: 10) {
                    Link(destination: URL(string: "tel://+51999999999")!) {
                        Label("Llamar", systemImage: "phone.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.clinicTeal)

                    Link(destination: URL(string: "https://wa.me/51999999999")!) {
                        Label("WhatsApp", systemImage: "message.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color.clinicGreen)
                }
            }
        }
    }

    private var hoursPanel: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: "Horarios", subtitle: "Agenda semanal")

                InfoRow(icon: "calendar", title: "Lunes a viernes", value: "9:00 a.m. - 7:00 p.m.")
                InfoRow(icon: "calendar", title: "Sábados", value: "9:00 a.m. - 2:00 p.m.")
                InfoRow(icon: "moon.fill", title: "Domingos", value: "Cerrado")
            }
        }
    }

    private var teamPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Especialistas", subtitle: "Equipo disponible")

            ForEach(ClinicData.dentists) { dentist in
                Panel {
                    HStack(spacing: 12) {
                        IconBadge(icon: dentist.icon, color: .clinicIndigo)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(dentist.name)
                                .font(.headline)
                            Text(dentist.specialty)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(dentist.schedule)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.clinicTeal)
                        }

                        Spacer()
                    }
                }
            }
        }
    }

    private var emergencyPanel: some View {
        Panel {
            HStack(alignment: .top, spacing: 12) {
                IconBadge(icon: "bolt.fill", color: .clinicCoral)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Emergencias dentales")
                        .font(.headline)
                    Text("Para dolor intenso, sangrado o fractura dental, llama directamente a la clínica.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
