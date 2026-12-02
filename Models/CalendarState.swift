import Foundation
import Observation

enum CalendarScale: String, CaseIterable, Identifiable {
    case year = "Год"
    case month = "Месяц"
    case day = "День"
    var id: String { rawValue }
}

@Observable
final class CalendarState {
    var scale: CalendarScale = .day
    var selectedDate: Date = .now
    let cal = Calendar.current
}
