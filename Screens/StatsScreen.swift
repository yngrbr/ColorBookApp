import SwiftUI
import SwiftData
import Charts

enum StatsPeriod: Equatable {
    case month(Date)
    case year(Date)
    case custom(Date, Date)

    func range(calendar: Calendar = .current) -> (start: Date, end: Date) {
        switch self {
        case .month(let d):
            let start = calendar.date(from: calendar.dateComponents([.year, .month], from: d))!
            let end = calendar.date(byAdding: .month, value: 1, to: start)!
            return (start, end)
        case .year(let d):
            let start = calendar.date(from: calendar.dateComponents([.year], from: d))!
            let end = calendar.date(byAdding: .year, value: 1, to: start)!
            return (start, end)
        case .custom(let s, let e):
            let start = calendar.startOfDay(for: s)
            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: e))!
            return (start, end)
        }
    }
}

struct StatsSummary {
    var totalIncome: Decimal = 0
    var totalMaterialCost: Decimal = 0
    var netProfit: Decimal = 0
    var appointmentsCount: Int = 0
    var completedCount: Int = 0
    var cancelledCount: Int = 0
    var averageCheck: Decimal = 0
    var averageDurationMinutes: Double = 0
    var byDay: [Date: Decimal] = [:]
    var topClients: [(Client, Decimal)] = []
    var topBrands: [(String, Int)] = []
    var topWeekdays: [(String, Int)] = []
}

func computeStats(appointments: [Appointment], in period: StatsPeriod, calendar: Calendar = .current) -> StatsSummary {
    let (start, end) = period.range(calendar: calendar)
    let inRange = appointments.filter { $0.startDate >= start && $0.startDate < end }

    var s = StatsSummary()
    s.appointmentsCount = inRange.count
    s.completedCount = inRange.filter { $0.status == .completed }.count
    s.cancelledCount = inRange.filter { $0.status == .cancelled || $0.status == .noShow }.count

    let completed = inRange.filter { $0.status == .completed }
    s.totalIncome = completed.reduce(0) { $0 + $1.price }
    s.totalMaterialCost = completed.reduce(0) { $0 + $1.materialCost }
    s.netProfit = s.totalIncome - s.totalMaterialCost
    s.averageCheck = completed.isEmpty ? 0 : s.totalIncome / Decimal(completed.count)

    let totalMinutes = completed.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) / 60 }
    s.averageDurationMinutes = completed.isEmpty ? 0 : totalMinutes / Double(completed.count)

    for a in completed {
        let day = calendar.startOfDay(for: a.startDate)
        s.byDay[day, default: 0] += a.price
    }

    let byClient = Dictionary(grouping: completed) { $0.client?.persistentModelID }
    s.topClients = byClient.compactMap { _, items -> (Client, Decimal)? in
        guard let c = items.first?.client else { return nil }
        return (c, items.reduce(0) { $0 + $1.price })
    }.sorted { $0.1 > $1.1 }.prefix(5).map { $0 }

    let brands = completed.compactMap { $0.formula?.brand }.filter { !$0.isEmpty }
    s.topBrands = Dictionary(grouping: brands, by: { $0 })
        .map { ($0.key, $0.value.count) }
        .sorted { $0.1 > $1.1 }
        .prefix(5).map { $0 }
        
    let weekdays = completed.map { $0.startDate }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ru_RU")
    formatter.dateFormat = "EEEE"
    let weekdayCounts = Dictionary(grouping: weekdays) { formatter.string(from: $0).capitalized }
    s.topWeekdays = weekdayCounts.map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }

    return s
}

struct StatsScreen: View {
    @Query private var appointments: [Appointment]
    @Environment(\.dismiss) private var dismiss

    @State private var periodKind: Int = 0
    @State private var selectedDate = Date()
    
    @State private var showMonthPicker = false
    @State private var showYearPicker = false

    var body: some View {
        NavigationStack {
            ZStack {
                // Красивый фон на весь экран (как в календаре)
                MeshBackground().ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // 1. ПЕРЕКЛЮЧАТЕЛЬ
                        Picker("Период", selection: $periodKind) {
                            Text("Месяц").tag(0)
                            Text("Год").tag(1)
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)

                        // 2. ЗАГОЛОВОК
                        HStack {
                            Button { shiftPeriod(-1) } label: {
                                Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold)).foregroundStyle(.blue).padding(8).background(.ultraThinMaterial, in: Circle())
                            }
                            Spacer()
                            Button {
                                if periodKind == 0 { showMonthPicker = true } else { showYearPicker = true }
                            } label: {
                                HStack(spacing: 4) {
                                    let text = periodKind == 0
                                        ? selectedDate.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "ru_RU"))).capitalized
                                        : selectedDate.formatted(.dateTime.year().locale(Locale(identifier: "ru_RU")))
                                    
                                    Text(text).font(.system(.headline, design: .rounded)).foregroundStyle(.primary)
                                    Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
                                }
                            }.buttonStyle(.plain)
                            Spacer()
                            Button { shiftPeriod(1) } label: {
                                Image(systemName: "chevron.right").font(.system(size: 16, weight: .bold)).foregroundStyle(.blue).padding(8).background(.ultraThinMaterial, in: Circle())
                            }
                        }
                        .padding(.horizontal)

                        let currentPeriod: StatsPeriod = periodKind == 0 ? .month(selectedDate) : .year(selectedDate)
                        let stats = computeStats(appointments: appointments, in: currentPeriod)

                        // 3. ГЛАВНЫЕ ЦИФРЫ (Красивые карточки с пастельными цветами)
                        HStack(spacing: 12) {
                            StatCard(icon: "banknote.fill", title: "Доход", value: formatMoney(stats.totalIncome), color: Color(red: 0.2, green: 0.8, blue: 0.5))
                            StatCard(icon: "chart.line.uptrend.xyaxis", title: "Средний чек", value: formatMoney(stats.averageCheck), color: Color(red: 0.3, green: 0.6, blue: 1.0))
                        }
                        .padding(.horizontal)
                        
                        HStack(spacing: 12) {
                            StatCard(icon: "arrow.up.right.circle.fill", title: "Чистая прибыль", value: formatMoney(stats.netProfit), color: Color(red: 0.4, green: 0.8, blue: 0.8))
                            StatCard(icon: "cart.fill", title: "Расходники", value: formatMoney(stats.totalMaterialCost), color: Color(red: 1.0, green: 0.6, blue: 0.4))
                        }
                        .padding(.horizontal)

                        HStack(spacing: 12) {
                            StatCard(icon: "clock.fill", title: "Ср. длительность", value: "\(Int(stats.averageDurationMinutes)) мин", color: Color(red: 0.7, green: 0.5, blue: 1.0))
                            StatCard(icon: "checkmark.circle.fill", title: "Выполнено", value: "\(stats.completedCount) / \(stats.appointmentsCount)", color: Color(red: 0.2, green: 0.7, blue: 0.8))
                        }
                        .padding(.horizontal)

                        // 4. ГРАФИК
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Доход по дням").font(.system(.title3, design: .rounded).weight(.bold)).padding(.horizontal)
                            
                            IncomeChartView(data: stats.byDay, periodType: periodKind)
                                .frame(height: 220)
                                .padding(16)
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .padding(.horizontal)
                        }

                        // 5. ТОПЫ (Красивые списки с подложками)
                        if !stats.topWeekdays.isEmpty {
                            StatsListView(title: "Самые загруженные дни", items: stats.topWeekdays.map { ($0.0, "\($0.1) визитов") }, color: .blue)
                        }
                        
                        if !stats.topClients.isEmpty {
                            StatsListView(title: "Топ клиентов", items: stats.topClients.map { ($0.0.name, formatMoney($0.1)) }, color: .green)
                        }
                        
                        if !stats.topBrands.isEmpty {
                            StatsListView(title: "Топ брендов", items: stats.topBrands.map { ($0.0, "\($0.1) раз") }, color: .purple)
                        }
                    }
                    .padding(.vertical)
                }
            }
            .navigationTitle("Статистика")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .environment(\.locale, Locale(identifier: "ru_RU"))
            .sheet(isPresented: $showMonthPicker) {
                StatsMonthPicker(selectedDate: $selectedDate, isPresented: $showMonthPicker).presentationDetents([.height(300)])
            }
            .sheet(isPresented: $showYearPicker) {
                StatsYearPicker(selectedDate: $selectedDate, isPresented: $showYearPicker).presentationDetents([.height(300)])
            }
        }
    }
    
    private func shiftPeriod(_ direction: Int) {
        let calendar = Calendar.current
        let component: Calendar.Component = periodKind == 0 ? .month : .year
        if let newDate = calendar.date(byAdding: component, value: direction, to: selectedDate) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selectedDate = newDate }
        }
    }
    
    private func formatMoney(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "RUB"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSDecimalNumber(decimal: value)) ?? "0 ₽"
    }
}

// --- КРАСИВАЯ КАРТОЧКА (ЗАМЕНА SummaryTile) ---
struct StatCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: color.opacity(0.15), radius: 10, x: 0, y: 5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(color.opacity(0.3), lineWidth: 1)
        )
    }
}

// --- КРАСИВЫЙ СПИСОК (ЗАМЕНА TopListView) ---
struct StatsListView: View {
    let title: String
    let items: [(String, String)]
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .padding(.horizontal)
            
            VStack(spacing: 8) {
                ForEach(items, id: \.0) { name, value in
                    HStack {
                        Text(name)
                            .font(.system(.body, design: .rounded).weight(.medium))
                        Spacer()
                        Text(value)
                            .font(.system(.body, design: .rounded).weight(.bold))
                            .foregroundStyle(color)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .padding(.horizontal)
        }
    }
}

// ПИКЕРЫ И ГРАФИК
struct StatsMonthPicker: View {
    @Binding var selectedDate: Date
    @Binding var isPresented: Bool
    @State private var month: Int
    @State private var year: Int
    private let months = ["Январь", "Февраль", "Март", "Апрель", "Май", "Июнь", "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"]
    
    init(selectedDate: Binding<Date>, isPresented: Binding<Bool>) {
        self._selectedDate = selectedDate
        self._isPresented = isPresented
        let comp = Calendar.current.dateComponents([.year, .month], from: selectedDate.wrappedValue)
        self._month = State(initialValue: (comp.month ?? 1) - 1)
        self._year = State(initialValue: comp.year ?? 2026)
    }
    
    var body: some View {
        NavigationStack {
            HStack {
                Picker("Месяц", selection: $month) {
                    ForEach(0..<12) { i in Text(months[i]).tag(i) }
                }.pickerStyle(.wheel)
                Picker("Год", selection: $year) {
                    ForEach(2020...2030, id: \.self) { y in Text("\(y)").tag(y) }
                }.pickerStyle(.wheel)
            }
            .navigationTitle("Выберите месяц")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        var comp = Calendar.current.dateComponents([.year, .month], from: selectedDate)
                        comp.month = month + 1
                        comp.year = year
                        if let d = Calendar.current.date(from: comp) { selectedDate = d }
                        isPresented = false
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { isPresented = false } }
            }
        }
    }
}

struct StatsYearPicker: View {
    @Binding var selectedDate: Date
    @Binding var isPresented: Bool
    @State private var year: Int
    init(selectedDate: Binding<Date>, isPresented: Binding<Bool>) {
        self._selectedDate = selectedDate
        self._isPresented = isPresented
        self._year = State(initialValue: Calendar.current.component(.year, from: selectedDate.wrappedValue))
    }
    var body: some View {
        NavigationStack {
            Picker("Год", selection: $year) {
                ForEach(2020...2030, id: \.self) { y in Text("\(y)").tag(y) }
            }.pickerStyle(.wheel)
            .navigationTitle("Выберите год").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        var comp = Calendar.current.dateComponents([.year, .month], from: selectedDate)
                        comp.year = year
                        if let d = Calendar.current.date(from: comp) { selectedDate = d }
                        isPresented = false
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { isPresented = false } }
            }
        }
    }
}

struct IncomeChartView: View {
    let data: [Date: Decimal]
    let periodType: Int
    
    var body: some View {
        Chart {
            ForEach(data.sorted(by: { $0.key < $1.key }), id: \.0) { day, amount in
                BarMark(
                    x: .value("День", day, unit: periodType == 0 ? .day : .month),
                    y: .value("Доход", NSDecimalNumber(decimal: amount).doubleValue)
                )
                .foregroundStyle(
                    LinearGradient(colors: [.green, .mint], startPoint: .bottom, endPoint: .top)
                )
                .cornerRadius(6)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: periodType == 0 ? 5 : 12)) { _ in
                AxisValueLabel(format: periodType == 0 ? .dateTime.day() : .dateTime.month(.abbreviated))
                    .foregroundStyle(.secondary)
            }
        }
        .chartYAxis(.hidden) // Скрываем вертикальную ось для минимализма (цифры видны в карточках)
    }
}
