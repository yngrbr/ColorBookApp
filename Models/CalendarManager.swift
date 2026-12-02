import Foundation
import EventKit
import SwiftUI

@Observable
final class CalendarManager {
    static let shared = CalendarManager()
    
    private let eventStore = EKEventStore()
    
    // Проверяем, включена ли синхронизация в настройках приложения
    var isSyncEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: "calendarSyncEnabled") }
        set { UserDefaults.standard.set(newValue, forKey: "calendarSyncEnabled") }
    }
    
    // Запрос ТОЛЬКО НА ЗАПИСЬ (writeOnly)
    func requestAccessIfNeeded() async -> Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        
        switch status {
        case .fullAccess, .writeOnly: // Убрали устаревший .authorized
            return true
        case .notDetermined:
            do {
                if #available(iOS 17.0, *) {
                    return try await eventStore.requestWriteOnlyAccessToEvents()
                } else {
                    return try await withCheckedThrowingContinuation { continuation in
                        eventStore.requestAccess(to: .event) { granted, error in
                            if let error = error {
                                continuation.resume(throwing: error)
                            } else {
                                continuation.resume(returning: granted)
                            }
                        }
                    }
                }
            } catch {
                print("❌ Ошибка запроса доступа к календарю: \(error)")
                return false
            }
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }
    
    // Создание события
    func createEvent(from appointment: Appointment, clientName: String) {
        guard isSyncEnabled else { return }
        
        let status = EKEventStore.authorizationStatus(for: .event)
        // Убрали устаревший .authorized
        guard status == .fullAccess || status == .writeOnly else {
            print("⚠️ Нет доступа к календарю для создания события.")
            return
        }
        
        let event = EKEvent(eventStore: eventStore)
        
        // Название: "Имя" + "Окрашивание"
        event.title = "\(clientName) — Окрашивание"
        
        // Время
        event.startDate = appointment.startDate
        event.endDate = appointment.endDate
        
        // Заметки: все остальные данные
        var notes = ""
        if let formula = appointment.formula {
            notes += "Бренд: \(formula.brand)\n"
            notes += "Состав: \(formula.composition)\n"
        }
        if appointment.price > 0 {
            notes += "Цена: \(NSDecimalNumber(decimal: appointment.price).intValue) ₽\n"
        }
        if appointment.materialCost > 0 {
            notes += "Расходники: \(NSDecimalNumber(decimal: appointment.materialCost).intValue) ₽\n"
        }
        if !appointment.note.isEmpty {
            notes += "Заметка: \(appointment.note)\n"
        }
        if let phone = appointment.client?.phone, !phone.isEmpty {
            notes += "Телефон: \(phone)\n"
        }
        event.notes = notes
        
        event.calendar = eventStore.defaultCalendarForNewEvents
        
        do {
            try eventStore.save(event, span: .thisEvent)
            print("✅ Событие создано в календаре: \(event.title ?? "")")
        } catch {
            print("❌ Ошибка создания события: \(error)")
        }
    }
}
