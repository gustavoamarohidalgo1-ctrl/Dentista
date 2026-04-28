//
//  ContentView.swift
//  Dentista
//
//  Created by Gustavo on 28/04/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var session = SessionStore()
    @StateObject private var appointmentStore = AppointmentStore()

    var body: some View {
        Group {
            if let user = session.currentUser {
                MainClinicView(user: user, session: session, store: appointmentStore)
            } else {
                LoginView(session: session)
            }
        }
        .onAppear {
            appointmentStore.bind(to: session.currentUser)
            NotificationScheduler.requestAuthorization()
        }
        .onChange(of: session.currentUser) { _, user in
            appointmentStore.bind(to: user)
        }
        .alert(item: $session.notice) { notice in
            Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
        }
        .alert(item: $appointmentStore.notice) { notice in
            Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("OK")))
        }
    }
}

enum AppTab: Hashable {
    case home
    case booking
    case appointments
    case admin
    case messages
    case clinic
}

private struct MainClinicView: View {
    let user: ClinicUser
    @ObservedObject var session: SessionStore
    @ObservedObject var store: AppointmentStore
    @State private var selectedTab: AppTab

    init(user: ClinicUser, session: SessionStore, store: AppointmentStore) {
        self.user = user
        self.session = session
        self.store = store
        _selectedTab = State(initialValue: user.role == .admin ? .admin : .home)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            if user.role == .admin {
                AdminDashboardView(user: user, store: store)
                    .tabItem { Label("Admin", systemImage: "lock.shield.fill") }
                    .tag(AppTab.admin)
            } else {
                DashboardView(user: user, store: store, selectedTab: $selectedTab)
                    .tabItem { Label("Inicio", systemImage: "house.fill") }
                    .tag(AppTab.home)
            }

            BookingView(user: user, store: store, selectedTab: $selectedTab)
                .tabItem { Label("Reservar", systemImage: "calendar.badge.plus") }
                .tag(AppTab.booking)

            AppointmentsView(user: user, store: store)
                .tabItem { Label(user.role == .admin ? "Agenda" : "Citas", systemImage: "list.clipboard.fill") }
                .tag(AppTab.appointments)

            MessagesView(user: user, store: store)
                .tabItem { Label("Mensajes", systemImage: "message.fill") }
                .tag(AppTab.messages)

            ClinicInfoView(user: user, session: session, store: store, connectionLabel: store.connectionLabel)
                .tabItem { Label("Clínica", systemImage: "cross.case.fill") }
                .tag(AppTab.clinic)
        }
        .tint(Color.clinicTeal)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
