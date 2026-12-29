import SwiftData
import SwiftUI

struct CategoryManagerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Category.name) private var categories: [Category]

    @State private var showingAddSheet = false
    @State private var editingCategory: Category?

    private var expenseCategories: [Category] {
        categories.filter { $0.kind == .expense }
    }

    private var incomeCategories: [Category] {
        categories.filter { $0.kind == .income }
    }

    var body: some View {
        List {
            Section("Kategori Pengeluaran") {
                ForEach(expenseCategories) { category in
                    categoryRow(category)
                }
                .onDelete { offsets in
                    deleteCategories(offsets, from: expenseCategories)
                }
            }

            Section("Kategori Pemasukan") {
                ForEach(incomeCategories) { category in
                    categoryRow(category)
                }
                .onDelete { offsets in
                    deleteCategories(offsets, from: incomeCategories)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Kategori & Anggaran")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddSheet = true
                } label: {
                    Label("Tambah Kategori", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddSheet) {
            CategoryFormView()
        }
        .sheet(item: $editingCategory) { category in
            CategoryFormView(categoryToEdit: category)
        }
    }

    private func categoryRow(_ category: Category) -> some View {
        Button {
            editingCategory = category
        } label: {
            HStack(spacing: 12) {
                Image(systemName: category.iconName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color(hex: category.colorHex))
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.name)
                        .font(.body)
                        .foregroundStyle(.primary)
                    if let budget = category.monthlyBudget, budget > 0 {
                        Text("Anggaran: \(CurrencyFormatter.format(budget))/bln")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }

    private func deleteCategories(_ offsets: IndexSet, from list: [Category]) {
        for index in offsets {
            modelContext.delete(list[index])
        }
        try? modelContext.save()
        HapticManager.notify(.warning)
    }
}

private struct CategoryFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var categoryToEdit: Category?

    @State private var name: String = ""
    @State private var kind: CategoryKind = .expense
    @State private var iconName: String = "tag"
    @State private var colorHex: String = KepingTheme.presetHexColors[0]
    @State private var monthlyBudget: Double = 0

    private let iconOptions = [
        "fork.knife", "car", "bag", "doc.text",
        "cross.case", "film", "book", "house",
        "briefcase", "banknote", "laptopcomputer", "gift",
        "airplane", "cart", "cup.and.saucer", "tag"
    ]

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Informasi Kategori") {
                    TextField("Nama kategori", text: $name)
                    Picker("Jenis", selection: $kind) {
                        ForEach(CategoryKind.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if kind == .expense {
                    Section {
                        CurrencyTextField(title: "Anggaran Bulanan (0 = tanpa batas)", amount: $monthlyBudget)
                    } header: {
                        Text("Anggaran Bulanan")
                    }
                }

                Section("Ikon & Warna") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(iconOptions, id: \.self) { symbol in
                            Button {
                                iconName = symbol
                                HapticManager.selection()
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        iconName == symbol ? Color(hex: colorHex).opacity(0.18) : Color(.tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 10)
                                    )
                                    .foregroundStyle(iconName == symbol ? Color(hex: colorHex) : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(KepingTheme.presetHexColors, id: \.self) { hex in
                                Button {
                                    colorHex = hex
                                    HapticManager.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 32, height: 32)
                                        .overlay {
                                            if colorHex == hex {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .frame(width: 44, height: 44)
                            }
                        }
                    }
                }
            }
            .navigationTitle(categoryToEdit == nil ? "Tambah Kategori" : "Ubah Kategori")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        save()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear {
                if let cat = categoryToEdit {
                    name = cat.name
                    kind = cat.kind
                    iconName = cat.iconName
                    colorHex = cat.colorHex
                    monthlyBudget = cat.monthlyBudget ?? 0
                }
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let budgetValue: Double? = (kind == .expense && monthlyBudget > 0) ? monthlyBudget : nil

        if let cat = categoryToEdit {
            cat.name = trimmed
            cat.kind = kind
            cat.iconName = iconName
            cat.colorHex = colorHex
            cat.monthlyBudget = budgetValue
        } else {
            let newCategory = Category(
                name: trimmed,
                iconName: iconName,
                colorHex: colorHex,
                kind: kind,
                monthlyBudget: budgetValue
            )
            modelContext.insert(newCategory)
        }

        try? modelContext.save()
        HapticManager.notify(.success)
        dismiss()
    }
}
