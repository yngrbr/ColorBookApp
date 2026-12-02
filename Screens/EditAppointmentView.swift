import SwiftUI
import SwiftData
import PhotosUI

struct EditAppointmentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var appointment: Appointment
    
    @State private var clientName = ""
    @State private var clientPhone = ""
    @State private var clientSocial = ""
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

    @State private var newRescheduleDate = Date()
    @State private var showNewRescheduledAppointment = false
    
    @State private var showRescheduleAlert = false
    @State private var showDeleteAlert = false

    private var isPhoneValid: Bool {
        if clientPhone.isEmpty { return true }
        let digits = clientPhone.filter { $0.isNumber }
        return digits.count == 11
    }

    var body: some View {
        NavigationStack {
            ZStack {
                MeshBackground()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // СЕКЦИЯ: КЛИЕНТ
                        GlassSection(title: "Клиент") {
                            HStack(spacing: 12) {
                                Image(systemName: "person.fill").foregroundStyle(.blue).frame(width: 24)
                                TextField("Имя", text: $clientName).font(.system(.body, design: .rounded))
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            HStack(spacing: 12) {
                                Image(systemName: "phone.fill").foregroundStyle(.green).frame(width: 24)
                                TextField("Телефон", text: $clientPhone).font(.system(.body, design: .rounded)).keyboardType(.phonePad)
                                    .onChange(of: clientPhone) { _, newValue in
                                        clientPhone = formatPhoneNumber(newValue)
                                    }
                            }.padding(.vertical, 8)
                            if !isPhoneValid && !clientPhone.isEmpty {
                                Text("Пожалуйста, введите номер полностью").font(.caption).foregroundStyle(.red)
                            }
                            Divider().background(Color.white.opacity(0.2))
                            HStack(spacing: 12) {
                                Image(systemName: "link").foregroundStyle(.purple).frame(width: 24)
                                TextField("Соцсеть (ссылка)", text: $clientSocial)
                                    .font(.system(.body, design: .rounded)).keyboardType(.URL).textInputAutocapitalization(.never)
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
                            }
                            .font(.system(.body, design: .rounded)).padding(.vertical, 8)
                            .onChange(of: status) { oldValue, newValue in
                                if newValue == .rescheduled && oldValue != .rescheduled {
                                    showRescheduleAlert = true
                                }
                            }
                        }
                        
                        // СЕКЦИЯ: ФИНАНСЫ
                        GlassSection(title: "Финансы") {
                            HStack(spacing: 12) {
                                Image(systemName: "banknote.fill").foregroundStyle(.green).frame(width: 24)
                                TextField("Цена для клиента (₽)", text: $priceString)
                                    .font(.system(.body, design: .rounded)).keyboardType(.numberPad)
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            HStack(spacing: 12) {
                                Image(systemName: "cart.fill").foregroundStyle(.orange).frame(width: 24)
                                TextField("Расход на материалы (₽)", text: $materialCostString)
                                    .font(.system(.body, design: .rounded)).keyboardType(.numberPad)
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            Toggle("Цена окончательная", isOn: $isPriceConfirmed)
                                .font(.system(.body, design: .rounded)).tint(.green).padding(.vertical, 8)
                        }
                        
                        // СЕКЦИЯ: ФОРМУЛА
                        GlassSection(title: "Формула") {
                            HStack(spacing: 12) {
                                Image(systemName: "paintpalette.fill").foregroundStyle(.pink).frame(width: 24)
                                TextField("Бренд", text: $brand).font(.system(.body, design: .rounded))
                            }.padding(.vertical, 8)
                            Divider().background(Color.white.opacity(0.2))
                            HStack(spacing: 12) {
                                Image(systemName: "eyedropper").foregroundStyle(.cyan).frame(width: 24)
                                TextField("Состав", text: $composition).font(.system(.body, design: .rounded))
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
                            TextField("Комментарий...", text: $note, axis: .vertical)
                                .font(.system(.body, design: .rounded)).lineLimit(3...6).padding(.vertical, 8)
                        }
                        
                        // НОВАЯ КНОПКА УДАЛЕНИЯ ВНИЗУ
                        Button(role: .destructive) {
                            showDeleteAlert = true
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                Text("Удалить запись")
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                            }
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.red.opacity(0.3), lineWidth: 1))
                        }
                        .padding(.top, 10)
                        
                    }
                    .padding(.horizontal).padding(.top, 16).padding(.bottom, 40)
                }
                .onTapGesture {
                    hideKeyboard()
                }
            }
            .navigationTitle("Редактирование")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }.foregroundStyle(.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { saveChanges() }
                        .font(.system(.body, design: .rounded).weight(.bold))
                        .disabled(clientName.isEmpty || !isPhoneValid)
                }
            }
            .onAppear { loadData() }
            .environment(\.locale, Locale(identifier: "ru_RU"))
            
            .alert("Создать новую запись?", isPresented: $showRescheduleAlert) {
                Button("Да, создать") {
                    status = .rescheduled
                    appointment.status = .rescheduled
                    try? context.save()
                    newRescheduleDate = Calendar.current.date(byAdding: .day, value: 2, to: startDate) ?? startDate
                    showNewRescheduledAppointment = true
                }
                Button("Нет, просто изменить статус", role: .cancel) {
                    status = .rescheduled
                    appointment.status = .rescheduled
                    try? context.save()
                }
            } message: {
                Text("Вы хотите создать новую запись с теми же данными на другую дату?")
            }
            
            .alert("Удалить запись?", isPresented: $showDeleteAlert) {
                Button("Удалить", role: .destructive) {
                    NotificationManager.shared.cancelReminder(for: appointment)
                    context.delete(appointment)
                    try? context.save()
                    dismiss()
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Вы уверены, что хотите удалить эту запись? Это действие нельзя отменить.")
            }
            
            .sheet(isPresented: $showNewRescheduledAppointment) {
                let duration = endDate.timeIntervalSince(startDate)
                let newEndDate = newRescheduleDate.addingTimeInterval(duration)
                
                AddAppointmentView(
                    initialDate: newRescheduleDate,
                    prefilledClient: appointment.client,
                    prefilledPrice: appointment.price,
                    prefilledBrand: appointment.formula?.brand,
                    prefilledComposition: appointment.formula?.composition,
                    prefilledNote: appointment.note,
                    prefilledStartDate: newRescheduleDate,
                    prefilledEndDate: newEndDate
                )
                .id(newRescheduleDate)
                .onDisappear {
                    dismiss()
                }
            }
        }
    }

    private func loadData() {
        clientName = appointment.client?.name ?? ""
        clientPhone = appointment.client?.phone ?? ""
        clientSocial = appointment.client?.socialLink ?? ""
        startDate = appointment.startDate
        endDate = appointment.endDate
        priceString = NSDecimalNumber(decimal: appointment.price).stringValue
        materialCostString = NSDecimalNumber(decimal: appointment.materialCost).stringValue
        isPriceConfirmed = appointment.isPriceConfirmed
        status = appointment.status
        brand = appointment.formula?.brand ?? ""
        composition = appointment.formula?.composition ?? ""
        note = appointment.note
        photoBeforeData = appointment.photoBefore
        photoAfterData = appointment.photoAfter
    }

    private func saveChanges() {
        appointment.startDate = startDate
        appointment.endDate = endDate
        appointment.price = Decimal(string: priceString) ?? 0
        appointment.materialCost = Decimal(string: materialCostString) ?? 0
        appointment.isPriceConfirmed = isPriceConfirmed
        appointment.status = status
        appointment.note = note
        appointment.photoBefore = photoBeforeData
        appointment.photoAfter = photoAfterData
        
        if let client = appointment.client {
            client.name = clientName
            client.phone = clientPhone
            client.socialLink = clientSocial
        }
        
        if !brand.isEmpty || !composition.isEmpty {
            if let formula = appointment.formula {
                formula.brand = brand
                formula.composition = composition
            } else {
                let newFormula = ColorFormula(brand: brand, composition: composition, processingTime: 30)
                newFormula.appointment = appointment
                context.insert(newFormula)
            }
        }
        
        try? context.save()
        dismiss()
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
}
