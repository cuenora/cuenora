import SwiftUI

struct AppShell: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.colorScheme) private var colorScheme
    let accounts: AccountsModel
    let recording: RecordingModel
    let history: TransactionHistoryModel
    let recurrence: RecurrenceModel
    let savings: SavingsModel
    @State private var recordingRoute: RecordingRoute?
    let signOut: () -> Void
    let renewing: Bool
    let firstAccount: (() -> Void)?

    var body: some View {
        Group {
            if textSize.isAccessibilitySize {
                destinationList
            } else {
                tabs
            }
        }
        .tint(CuenoraTheme(colorScheme).accent)
        .sheet(item: $recordingRoute) { route in
            RecordingSheet(model: recording, route: route)
        }
    }

    private var tabs: some View {
        TabView {
            ForEach(Destination.allCases) { destination in
                NativeNavigation {
                    screen(for: destination)
                        .toolbar { sessionActions }
                }
                .tabItem {
                    Label(destination.title, systemImage: destination.icon)
                }
            }
        }
    }

    private var destinationList: some View {
        NativeNavigation {
            List(Destination.allCases) { destination in
                NavigationLink {
                    screen(for: destination)
                } label: {
                    Label(destination.title, systemImage: destination.icon)
                        .padding(.vertical, 8)
                }
                .accessibilityIdentifier("navigation.\(destination.id)")
            }
            .navigationTitle("Cuenora")
            .toolbar { sessionActions }
        }
    }

    @ViewBuilder
    private func screen(for destination: Destination) -> some View {
        if destination == .accounts {
            AccountsScreen(model: accounts, savings: savings, firstAccount: firstAccount, record: openRecording)
        } else if destination == .transactions {
            TransactionHistoryScreen(model: history, record: openRecording)
        } else {
            DestinationScreen(
                destination: destination,
                firstAccount: destination == .home ? firstAccount : nil,
                record: destination == .home ? openRecording : nil,
                recurrence: destination == .home ? recurrence : nil,
                savings: destination == .home ? SavingsOverview(accounts: accounts, model: savings) : nil
            )
                .navigationTitle("Cuenora")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func openRecording(_ route: RecordingRoute) {
        if recording.reserve(route.id) { recordingRoute = route }
    }

    private var sessionActions: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            Button("Sign out", action: signOut)
                .accessibilityIdentifier("auth.signOut")
                .disabled(renewing)
        }
    }
}

struct NativeNavigation<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 16, *) {
            NavigationStack { content }
        } else {
            NavigationView { content }
                .navigationViewStyle(.stack)
        }
    }
}

private enum Destination: String, CaseIterable, Identifiable {
    case home, accounts, transactions, insights

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .home: "Home"
        case .accounts: "Accounts"
        case .transactions: "Transactions"
        case .insights: "Insights"
        }
    }

    var icon: String {
        switch self {
        case .home: "house"
        case .accounts: "wallet.pass"
        case .transactions: "list.bullet"
        case .insights: "chart.bar"
        }
    }

    var summary: LocalizedStringKey {
        switch self {
        case .home: "Your recorded balances will appear here."
        case .accounts: "Your accounts and their balances will appear here."
        case .transactions: "Your recorded activity will appear here."
        case .insights: "Your income and spending reports will appear here."
        }
    }
}

private struct DestinationScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    let destination: Destination
    let firstAccount: (() -> Void)?
    let record: ((RecordingRoute) -> Void)?
    let recurrence: RecurrenceModel?
    let savings: SavingsOverview?

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(destination.title)
                    .font(CuenoraType.heading)
                    .foregroundStyle(theme.text)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("destination.\(destination.id)")

                if let recurrence {
                    NavigationLink {
                        RecurrenceScreen(model: recurrence)
                    } label: {
                        Label("Upcoming payments", systemImage: "calendar")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("recurrence.open")
                }

                if let savings {
                    NavigationLink {
                        savings
                    } label: {
                        Label("Savings", systemImage: "banknote")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("savings.fromHome")
                }

                if let record { RecordingActions(open: record) }

                if let firstAccount {
                    CuenoraNotice(title: "No accounts yet", message: "Add an account when you’re ready.")
                    Button("Add account", action: firstAccount)
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("onboarding.resume")
                } else {
                    CuenoraNotice(title: record == nil ? "Not connected yet" : "Coming later", message: destination.summary)
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background(theme.canvas.ignoresSafeArea())
    }
}
