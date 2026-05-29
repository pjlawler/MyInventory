import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Bindable private var prefs = NotificationPreferences.shared
    @Bindable private var lock = AppLockManager.shared
    @State private var authState: WarrantyNotifier.AuthorizationState = .notDetermined
    @State private var isRescheduling = false

    @Query private var items: [Item]

    var body: some View {
        Form {
            Section("Tags") {
                NavigationLink {
                    TagManagementView()
                } label: {
                    Label("Manage Tags", systemImage: "tag")
                }
            }

            Section {
                Toggle(
                    "Require \(lock.biometryLabel) to open",
                    isOn: Binding(get: { lock.isEnabled }, set: { lock.setEnabled($0) })
                )
                .disabled(!lock.canAuthenticate)
            } header: {
                Text("Security")
            } footer: {
                if lock.canAuthenticate {
                    Text("MyInventory will ask for \(lock.biometryLabel) when you open the app or return to it.")
                } else {
                    Text("Set up Face ID, Touch ID, or a device passcode in the system Settings app to use this.")
                }
            }

            Section("Warranty Reminders") {
                Toggle("Enable warranty reminders", isOn: $prefs.warrantyRemindersEnabled)

                if prefs.warrantyRemindersEnabled {
                    ForEach(NotificationPreferences.availableOffsets, id: \.self) { days in
                        Toggle(
                            offsetLabel(days),
                            isOn: Binding(
                                get: { prefs.warrantyOffsetDays.contains(days) },
                                set: { isOn in
                                    if isOn { prefs.warrantyOffsetDays.insert(days) }
                                    else { prefs.warrantyOffsetDays.remove(days) }
                                }
                            )
                        )
                    }
                }
            }

            Section("Notification Permission") {
                HStack {
                    Image(systemName: permissionIcon)
                        .foregroundStyle(permissionColor)
                    Text(permissionDescription)
                    Spacer()
                }
                if authState == .notDetermined {
                    Button("Request Permission") {
                        Task {
                            _ = await WarrantyNotifier.requestAuthorizationIfNeeded()
                            authState = await WarrantyNotifier.authorizationState()
                        }
                    }
                }
                if authState == .denied {
                    Text("Open the system Settings app to allow notifications for MyInventory.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button {
                    Task {
                        isRescheduling = true
                        await WarrantyNotifier.rescheduleAll(items: items)
                        isRescheduling = false
                    }
                } label: {
                    HStack {
                        Text("Re-sync warranty reminders")
                        Spacer()
                        if isRescheduling { ProgressView() }
                    }
                }
                .disabled(isRescheduling)
            } footer: {
                Text("Re-applies your current reminder settings to every item with a warranty date.")
            }
        }
        .navigationTitle("Settings")
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task {
            authState = await WarrantyNotifier.authorizationState()
        }
        .onChange(of: prefs.warrantyRemindersEnabled) { _, _ in
            triggerRescheduleAll()
        }
        .onChange(of: prefs.warrantyOffsetDays) { _, _ in
            triggerRescheduleAll()
        }
    }

    private func offsetLabel(_ days: Int) -> String {
        days == 1 ? "1 day before" : "\(days) days before"
    }

    private var permissionIcon: String {
        switch authState {
        case .authorized: return "bell.badge.fill"
        case .denied: return "bell.slash.fill"
        case .notDetermined: return "questionmark.circle.fill"
        }
    }

    private var permissionColor: Color {
        switch authState {
        case .authorized: return .green
        case .denied: return .red
        case .notDetermined: return .orange
        }
    }

    private var permissionDescription: String {
        switch authState {
        case .authorized: return "Notifications allowed"
        case .denied: return "Notifications denied"
        case .notDetermined: return "Permission not yet requested"
        }
    }

    private func triggerRescheduleAll() {
        Task {
            await WarrantyNotifier.rescheduleAll(items: items)
        }
    }
}
