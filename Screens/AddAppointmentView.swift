import SwiftUI
import SwiftData
import PhotosUI

struct AddAppointmentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var initialDate: Date = Date.now
    
    var prefilledClient: Client? = nil
    var prefilledPrice: Decimal? = nil
    var prefilledBrand: String? = nil
    var prefilledComposition: String? = nil
    var prefilledNote: String? = nil
    var prefilledStartDate: Date? = nil
    var prefilledEndDate: Date? = nil

    @State private var clientName = ""
    @State private var clientPhone = ""
    @State private var clientSocial = ""
    @State private var isSuggestionHidden = false
    
    @Query private var allClients: [Client]
    @Query private var allAppointments: [Appointment]
    @State private var showClientPicker = false
    
    @State private var startDate = Date()
    @State private var endDate = Date()
    
    @State private var priceString = ""
    @State private var materialCostString = ""
    @State private var isPriceConfirmed = false
    @State private var status: AppointmentStatus = .planned
    
    @State private var brand = ""
    @State private var composition = ""
    @State private var note = ""

    @State private var selectedPhotoBefore: PhotosPickerItem?
    @State private var selectedPhotoAfter: PhotosPickerItem?
    @State private var photoBeforeData: Data?
    @State private var photoAfterData: Data?
    
    @State private var showOverlapAlert = false
    @State private var overlappingAppointment: Appointment? = nil

    // ПРОВЕРКА, ЧТО ТЕЛЕФОН ВВЕДЕН ПОЛНОСТЬЮ
    private var isPhoneValid: Bool {
        if clientPhone.isEmpty { return true } // Если поле пустое, то это ок
        let digits = clientPhone.filter { $0.isNumber }
        return digits.count == 11 // Должно быть 11 цифр (7 + 10)
    }

    init(initialDate: Date = Date.now,
         prefilledClient: Client? = nil,
         prefilledPrice: Decimal? = nil,
         prefilledBrand: String? = nil,
         prefilledComposition: String? = nil,
         prefilledNote: String? = nil,
         prefilledStartDate: Date? = nil,
         prefilledEndDate: Date? = nil) {
        
        self.initialDate = initialDate
        self.prefilledClient = prefilledClient
        self.prefilledPrice = prefilledPrice
        self.prefilledBrand = prefilledBrand
        self.prefilledComposition = prefilledComposition
        self.prefilledNote = prefilledNote
        self.prefilledStartDate = prefilledStartDate
        self.prefilledEndDate = prefilledEndDate
        
        let savedDate = UserDefaults.standard.object(forKey: "rescheduleDate") as? Date
        
        let finalStart = prefilledStartDate ?? savedDate ?? {
            var comp = Calendar.current.dateComponents([.year, .month, .day], from: initialDate)
            comp.hour = 9
            comp.minute = 0
            return Calendar.current.date(from: comp) ?? initialDate
        }()
        
        let finalEnd = prefilledEndDate ?? savedDate ?? {
            var comp = Calendar.current.dateComponents([.year, .month, .day], from: initialDate)
            comp.hour = 19
            comp.minute = 0
            return Calendar.current.date(from: comp) ?? initialDate
        }()
        
        _startDate = State(initialValue: finalStart)
        _endDate = State(initialValue: finalEnd)
    }

    var suggestedClient: Client? {
        let cleanPhone = normalizePhone(clientPhone)
        guard !cleanPhone.isEmpty, cleanPhone != "7" else { return nil }
        return allClients.first { normalizePhone($0.phone) == cleanPhone }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                MeshBackground()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // СЕКЦИЯ: КЛИЕНТ
                        GlassSection(title: "Клиент") {
                            Button {
                                showClientPicker = true
                            } label: {
                                HStack {
                                    Image(systemName: "person.2.fill").foregroundStyle(.blue)
                                    Text("Выбрать из базы клиентов").font(.system(.body, design: .rounded).weight(.medium)).foregroundStyle(.blue)
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                }
                            }.padding(.vertical, 8)
                            
                            Divider().background(Color.white.opacity(0.2))
                            
                            HStack(spacing: 12) {
                                Image(systemName: "person.fill").foregroundStyle(.blue).frame(width: 24)
                                TextField("Имя", text: $clientName).font(.system(.body, design: .rounded))
                            }.padding(.vertical, 8)
                            
                            Divider().background(Color.white.opacity(0.2))
                            
                            HStack(spacing: 12) {
                                Image(systemName: "phone.fill").foregroundStyle(.green).frame(width: 24)
                                TextField("+7 999 999 99 99", text: $clientPhone).font(.system(.body, design: .rounded)).keyboardType(.phonePad)
                                    .onChange(of: clientPhone) { _, newValue in
                                        clientPhone = formatPhoneNumber(newValue)
                                        isSuggestionHidden = false
                                    }
                            }.padding(.vertical, 8)
                            
                            // ПРЕДУПРЕЖДЕНИЕ О НЕВЕРНОМ НОМЕРЕ
                            if !isPhoneValid && !clientPhone.isEmpty {
                                Text("Пожалуйста, введите номер полностью")
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                            
                            if let suggested = suggestedClient, !isSuggestionHidden {
                                HStack(spacing: 8) {
                                    Button {
                                        withAnimation(.snappy) {
                                            clientName = suggested.name
                                            clientSocial = suggested.socialLink
                                            isSuggestionHidden = true
                                        }
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: "sparkles").foregroundStyle(.orange)
                                            Text("Найден: \(suggested.name). Заполнить?").font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(.primary)
                                        }.padding(.vertical, 10).padding(.leading, 12)
                                    }.buttonStyle(.plain)
                                    
                                    Spacer()
                                    
                                    Button {
                                        withAnimation(.snappy) { isSuggestionHidden = true }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary.opacity(0.7)).padding(10)
                                    }.buttonStyle(.plain)
                                }
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.3), lineWidth: 1))
                                .padding(.vertical, 4)
                            }
                            
                            Divider().background(Color.white.opacity(0.2))
                            
                            HStack(spacing: 12) {
                                Image(systemName: "link").foregroundStyle(.purple).frame(width: 24)
                                TextField("Соцсеть (ссылка)", text: $clientSocial).font(.system(.body, design: .rounded)).keyboardType(.URL).textInputAutocapitalization(.never)
                            }.padding(.vertical, 8)
                        }
                        
                        // СЕКЦИЯ: ВРЕМЯ И СТАТУС
                        GlassSection(title: "Время и Статус") {
                            DatePicker("Начало", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                                .font(.system(.body, design: .rounded)).padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            DatePicker("Конец", selection: $endDate, displayedComponents: [.hourAndMinute])
                                .font(.system(.body, design: .rounded)).padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            Picker("Статус", selection: $status) {
                                ForEach(AppointmentStatus.allCases, id: \.self) { s in Text(s.rawValue).tag(s) }
                            }.font(.system(.body, design: .rounded)).padding(.vertical, 8)
                        }
                        
                        // СЕКЦИЯ: ФИНАНСЫ
                        GlassSection(title: "Финансы") {
                            HStack(spacing: 12) {
                                Image(systemName: "banknote.fill").foregroundStyle(.green).frame(width: 24)
                                TextField("Цена для клиента (₽)", text: $priceString).font(.system(.body, design: .rounded)).keyboardType(.numberPad)
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            HStack(spacing: 12) {
                                Image(systemName: "cart.fill").foregroundStyle(.orange).frame(width: 24)
                                TextField("Расход на материалы (₽)", text: $materialCostString).font(.system(.body, design: .rounded)).keyboardType(.numberPad)
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            Toggle("Цена окончательная", isOn: $isPriceConfirmed).font(.system(.body, design: .rounded)).tint(.green).padding(.vertical, 8)
                        }
                        
                        // СЕКЦИЯ: ФОРМУЛА
                        GlassSection(title: "Формула окрашивания") {
                            HStack(spacing: 12) {
                                Image(systemName: "paintpalette.fill").foregroundStyle(.pink).frame(width: 24)
                                TextField("Бренд (напр. Wella)", text: $brand).font(.system(.body, design: .rounded))
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            HStack(spacing: 12) {
                                Image(systemName: "eyedropper").foregroundStyle(.cyan).frame(width: 24)
                                TextField("Состав (напр. 7.1 + 6%)", text: $composition).font(.system(.body, design: .rounded))
                            }.padding(.vertical, 8)
                        }
                        
                        // СЕКЦИЯ: ФОТО
                        GlassSection(title: "Фото до / после") {
                            HStack(spacing: 20) {
                                PhotosPicker(selection: $selectedPhotoBefore, matching: .images) {
                                    VStack {
                                        if let data = photoBeforeData, let uiImage = UIImage(data: data) {
                                            Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 100, height: 100).clipShape(RoundedRectangle(cornerRadius: 12))
                                        } else {
                                            VStack(spacing: 8) {
                                                Image(systemName: "camera").font(.largeTitle).foregroundStyle(.secondary)
                                                Text("До").font(.caption).foregroundStyle(.secondary)
                                            }.frame(width: 100, height: 100).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                                        }
                                    }
                                }
                                
                                PhotosPicker(selection: $selectedPhotoAfter, matching: .images) {
                                    VStack {
                                        if let data = photoAfterData, let uiImage = UIImage(data: data) {
                                            Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 100, height: 100).clipShape(RoundedRectangle(cornerRadius: 12))
                                        } else {
                                            VStack(spacing: 8) {
                                                Image(systemName: "camera").font(.largeTitle).foregroundStyle(.secondary)
                                                Text("После").font(.caption).foregroundStyle(.secondary)
                                            }.frame(width: 100, height: 100).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                            .onChange(of: selectedPhotoBefore) { _, newItem in
                                Task {
                                    if let data = try? await newItem?.loadTransferable(type: Data.self) { photoBeforeData = data }
                                }
                            }
                            .onChange(of: selectedPhotoAfter) { _, newItem in
                                Task {
                                    if let data = try? await newItem?.loadTransferable(type: Data.self) { photoAfterData = data }
                                }
                            }
                        }
                        
                        // СЕКЦИЯ: ЗАМЕТКА
                        GlassSection(title: "Заметка") {
                            TextField("Комментарий к записи...", text: $note, axis: .vertical).font(.system(.body, design: .rounded)).lineLimit(3...6).padding(.vertical, 8)
                        }
                    }
                    .padding(.horizontal).padding(.top, 16).padding(.bottom, 40)
                }
                // СКРЫТИЕ КЛАВИАТУРЫ ПО ТАПУ НА ПУСТОЕ МЕСТО
                .onTapGesture {
                    hideKeyboard()
                }
            }
            .navigationTitle("Новая запись")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }.foregroundStyle(.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { checkOverlap() }
                        .font(.system(.body, design: .rounded).weight(.bold))
                        .disabled(clientName.isEmpty || !isPhoneValid) // БЛОКИРУЕМ, ЕСЛИ ТЕЛЕФОН НЕВЕРНЫЙ
                }
            }
            .onAppear {
                if let client = prefilledClient {
                    clientName = client.name
                    clientPhone = client.phone
                    clientSocial = client.socialLink
                }
                if let price = prefilledPrice { priceString = NSDecimalNumber(decimal: price).stringValue }
                if let brand = prefilledBrand { self.brand = brand }
                if let composition = prefilledComposition { self.composition = composition }
                if let note = prefilledNote { self.note = note }
            }
            .environment(\.locale, Locale(identifier: "ru_RU"))
            .sheet(isPresented: $showClientPicker) {
                ClientPickerView(selectedName: $clientName, selectedPhone: $clientPhone, selectedSocial: $clientSocial)
            }
            .alert("Накладка в расписании", isPresented: $showOverlapAlert) {
                Button("Все равно сохранить", role: .destructive) { save() }
                Button("Отмена", role: .cancel) { }
            } message: {
                if let overlapping = overlappingAppointment {
                    let name = overlapping.client?.name ?? "Без имени"
                    let time = "\(overlapping.startDate.formatted(date: .omitted, time: .shortened)) – \(overlapping.endDate.formatted(date: .omitted, time: .shortened))"
                    Text("В это время уже есть запись: \(name) (\(time)).\n\nВы уверены, что хотите создать ещё одну запись на это же время?")
                } else {
                    Text("В это время уже есть другая запись.")
                }
            }
        }
    }

    private func normalizePhone(_ phone: String) -> String {
        return phone.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
    }

    private func formatPhoneNumber(_ text: String) -> String {
        var digits = text.filter { $0.isNumber }
        if digits.hasPrefix("9") { digits = "7" + digits }
        if digits.isEmpty { return "" }
        let maxDigits = String(digits.prefix(11))
        var formatted = ""
        for (index, char) in maxDigits.enumerated() {
            if index == 0 { formatted += "+7" }
            else if index == 1 || index == 4 || index == 7 || index == 9 { formatted += " \(char)" }
            else { formatted += String(char) }
        }
        return formatted
    }

    private func checkOverlap() {
        let newStart = startDate
        let newEnd = endDate
        let overlap = allAppointments.first { existing in
            return (newStart < existing.endDate) && (newEnd > existing.startDate)
        }
        if let overlap = overlap {
            overlappingAppointment = overlap
            showOverlapAlert = true
        } else {
            save()
        }
    }

    private func save() {
        do {
            let finalPhone = clientPhone.trimmingCharacters(in: .whitespaces) == "+7" ? "" : clientPhone
            
            let existingClient = allClients.first { normalizePhone($0.phone) == normalizePhone(finalPhone) && !finalPhone.isEmpty }
            
            let clientToUse: Client
            if let existing = existingClient {
                existing.name = clientName
                if !clientSocial.isEmpty { existing.socialLink = clientSocial }
                clientToUse = existing
            } else {
                let newClient = Client(name: clientName, phone: finalPhone, socialLink: clientSocial)
                context.insert(newClient)
                clientToUse = newClient
            }

            let appointment = Appointment(
                startDate: startDate,
                endDate: endDate,
                price: Decimal(string: priceString) ?? 0,
                materialCost: Decimal(string: materialCostString) ?? 0,
                isPriceConfirmed: isPriceConfirmed,
                status: status,
                note: note
            )
            appointment.client = clientToUse
            appointment.photoBefore = photoBeforeData
            appointment.photoAfter = photoAfterData
            context.insert(appointment)

            if !brand.isEmpty || !composition.isEmpty {
                let formula = ColorFormula(brand: brand, composition: composition, processingTime: 30)
                formula.appointment = appointment
                context.insert(formula)
            }

            try context.save()
            NotificationManager.shared.scheduleAppointmentReminder(for: appointment)
            CalendarManager.shared.createEvent(from: appointment, clientName: clientName)
            dismiss()
        } catch {
            print("❌ ОШИБКА СОХРАНЕНИЯ: \(error)")
        }
    }
}

struct ClientPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Client.name) private var clients: [Client]
    
    @Binding var selectedName: String
    @Binding var selectedPhone: String
    @Binding var selectedSocial: String
    
    @State private var searchText = ""
    
    var filteredClients: [Client] {
        if searchText.isEmpty { return clients }
        return clients.filter { $0.name.localizedCaseInsensitiveContains(searchText) || $0.phone.contains(searchText) }
    }
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(filteredClients) { client in
                    Button {
                        selectedName = client.name
                        selectedPhone = client.phone
                        selectedSocial = client.socialLink
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(client.name).font(.headline)
                                if !client.phone.isEmpty {
                                    Text(client.phone).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if client.phone == selectedPhone {
                                Image(systemName: "checkmark").foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Выбрать клиента")
            .searchable(text: $searchText, prompt: "Поиск")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
        }
    }
}
