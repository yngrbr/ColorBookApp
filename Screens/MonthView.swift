import SwiftUI
import SwiftData

struct MonthView: View {
    @Binding var selectedDate: Date
    @Binding var scale: CalendarScale
    let allAppointments: [Appointment]
    let allDayOffs: [DayOff]
    
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)
    
    @State private var showMonthPicker = false
    
    var body: some View {
        VStack {
            // ЗАГОЛОВОК С МЕСЯЦЕМ И СТРЕЛОЧКАМИ
            HStack {
                Button {
                    changeMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.blue)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                
                Spacer()
                
                Button {
                    showMonthPicker = true
                } label: {
                    HStack(spacing: 4) {
                        // Название месяца с большой буквы
                        Text(selectedDate.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "ru_RU"))).capitalized)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button {
                    changeMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.blue)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom, 4)
            
            // Дни недели
            HStack {
                ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) { day in
                    Text(day)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal)
            
            // Сетка дней
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(0..<firstWeekdayOffset, id: \.self) { _ in
                    Color.clear.frame(height: 44)
                }
                
                ForEach(daysInMonth, id: \.self) { date in
                    DayCell(
                        date: date,
                        isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                        isToday: calendar.isDateInToday(date),
                        appointments: appointmentsForDate(date),
                        isDayOff: isDayOff(date)
                    )
                    .onTapGesture {
                        selectedDate = date
                        scale = .day
                    }
                }
            }
            .padding(.horizontal)
            
            Spacer()
        }
        // Жест свайпа для смены месяца
        .gesture(
            DragGesture()
                .onEnded { value in
                    if value.translation.width > 50 {
                        changeMonth(by: -1)
                    } else if value.translation.width < -50 {
                        changeMonth(by: 1)
                    }
                }
        )
        // Окно выбора месяца и года
        .sheet(isPresented: $showMonthPicker) {
            MonthYearPickerSheet(selectedDate: $selectedDate, isPresented: $showMonthPicker)
                .presentationDetents([.height(350)])
        }
        .environment(\.locale, Locale(identifier: "ru_RU"))
    }
    
    private var firstWeekdayOffset: Int {
        let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate))!
        let weekday = calendar.component(.weekday, from: firstOfMonth)
        return (weekday + 5) % 7
    }
    
    private var daysInMonth: [Date] {
        guard let range = calendar.range(of: .day, in: .month, for: selectedDate) else { return [] }
        let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate))!
        return range.compactMap { day -> Date? in
            calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth)
        }
    }
    
    private func appointmentsForDate(_ date: Date) -> [Appointment] {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        return allAppointments.filter { $0.startDate >= start && $0.startDate < end }
    }
    
    private func isDayOff(_ date: Date) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let str = formatter.string(from: date)
        return allDayOffs.contains { $0.dateString == str }
    }
    
    private func changeMonth(by value: Int) {
        if let newDate = calendar.date(byAdding: .month, value: value, to: selectedDate) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                selectedDate = newDate
            }
        }
    }
}

// ЯЧЕЙКА ДНЯ
struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let appointments: [Appointment]
    let isDayOff: Bool
    
    var body: some View {
        VStack(spacing: 4) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(.system(.body, design: .rounded).weight(isToday ? .bold : .regular))
                .foregroundStyle(isSelected ? .white : (isToday ? .blue : .primary))
            
            HStack(spacing: 2) {
                if appointments.count > 0 {
                    Circle().fill(isSelected ? .white : .green).frame(width: 4, height: 4)
                }
                if isDayOff {
                    Circle().fill(isSelected ? .white : .purple).frame(width: 4, height: 4)
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? Color.blue : (isToday ? Color.blue.opacity(0.1) : Color.clear))
        )
    }
}

// ВЬЮ ВЫБОРА МЕСЯЦА И ГОДА
struct MonthYearPickerSheet: View {
    @Binding var selectedDate: Date
    @Binding var isPresented: Bool
    
    @State private var selectedMonth: Int
    @State private var selectedYear: Int
    
    private let calendar = Calendar.current
    private let months = ["Январь", "Февраль", "Март", "Апрель", "Май", "Июнь", "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"]
    
    init(selectedDate: Binding<Date>, isPresented: Binding<Bool>) {
        self._selectedDate = selectedDate
        self._isPresented = isPresented
        
        let components = Calendar.current.dateComponents([.year, .month], from: selectedDate.wrappedValue)
        self._selectedMonth = State(initialValue: (components.month ?? 1) - 1)
        self._selectedYear = State(initialValue: components.year ?? 2026)
    }
    
    var body: some View {
        NavigationStack {
            HStack {
                Picker("Месяц", selection: $selectedMonth) {
                    ForEach(0..<12) { index in
                        Text(months[index]).tag(index)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                
                Picker("Год", selection: $selectedYear) {
                    ForEach(2020...2030, id: \.self) { year in
                        Text("\(year)").tag(year)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
            }
            .padding()
            .navigationTitle("Выберите месяц")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        var components = calendar.dateComponents([.year, .month], from: selectedDate)
                        components.month = selectedMonth + 1
                        components.year = selectedYear
                        
                        if let newDate = calendar.date(from: components) {
                            selectedDate = newDate
                        }
                        isPresented = false
                    }
                    .font(.headline)
                }
            }
        }
    }
}
