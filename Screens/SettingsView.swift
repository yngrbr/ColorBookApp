import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var settings: [AppSettings]
    
    @State private var isSyncEnabled = CalendarManager.shared.isSyncEnabled
    @State private var showPermissionAlert = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Адрес салона") {
                    if let currentSettings = settings.first {
                        TextField("Адрес", text: Bindable(currentSettings).salonAddress, axis: .vertical)
                            .lineLimit(3...5)
                    } else {
                        ProgressView()
                    }
                }
                
                Section("Синхронизация с календарём") {
                    Toggle("Добавлять записи в календарь iPhone", isOn: $isSyncEnabled)
                        .onChange(of: isSyncEnabled) { _, newValue in
                            if newValue {
                                Task {
                                    let granted = await CalendarManager.shared.requestAccessIfNeeded()
                                    if granted {
                                        CalendarManager.shared.isSyncEnabled = true
                                    } else {
                                        // Если доступ не дали, выключаем тумблер обратно
                                        isSyncEnabled = false
                                        CalendarManager.shared.isSyncEnabled = false
                                        showPermissionAlert = true
                                    }
                                }
                            } else {
                                CalendarManager.shared.isSyncEnabled = false
                            }
                        }
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        try? context.save()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if settings.isEmpty {
                    let newSettings = AppSettings()
                    context.insert(newSettings)
                    try? context.save()
                }
            }
            .alert("Нет доступа к календарю", isPresented: $showPermissionAlert) {
                Button("Открыть настройки") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Отмена", role: .cancel) { }
            } message: {
                Text("Чтобы синхронизировать записи, разрешите доступ к календарю в настройках iPhone.")
            }
        }
    }
}
