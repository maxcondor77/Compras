import SwiftUI
import UniformTypeIdentifiers

private let green = Color(red: 0.08, green: 0.36, blue: 0.26)

enum AppTab: String, CaseIterable {
    case home = "Início", shopping = "Compras", stock = "Despensa", expenses = "Despesas", prices = "Preços"
    var icon: String {
        switch self {
        case .home: return "house"
        case .shopping: return "cart"
        case .stock: return "shippingbox"
        case .expenses: return "creditcard"
        case .prices: return "tag"
        }
    }
}

enum EditorRoute: Identifiable {
    case shopping(ShoppingItem?)
    case stock(StockItem?)
    case expense(Expense?)
    case price(PriceRecord?)
    case budget(Date)
    case checkout

    var id: String {
        switch self {
        case .shopping(let item): return "shopping-" + (item?.id.uuidString ?? "new")
        case .stock(let item): return "stock-" + (item?.id.uuidString ?? "new")
        case .expense(let item): return "expense-" + (item?.id.uuidString ?? "new")
        case .price(let item): return "price-" + (item?.id.uuidString ?? "new")
        case .budget(let date): return "budget-" + Household.monthKey(date)
        case .checkout: return "checkout"
        }
    }

    var title: String {
        switch self {
        case .shopping(let x): return x == nil ? "Novo produto" : "Editar produto"
        case .stock(let x): return x == nil ? "Adicionar à despensa" : "Editar stock"
        case .expense(let x): return x == nil ? "Nova despesa" : "Editar despesa"
        case .price(let x): return x == nil ? "Registar preço" : "Editar preço"
        case .budget: return "Orçamento mensal"
        case .checkout: return "Finalizar compra"
        }
    }
}

struct DataDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var raw: Data
    init(raw: Data) { self.raw = raw }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        raw = bytes
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: raw)
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: LocalStore
    @State private var tab: AppTab = .home
    @State private var editor: EditorRoute?
    @State private var month = Date()
    @State private var shopSearch = ""
    @State private var stockSearch = ""
    @State private var priceSearch = ""
    @State private var exportDocument: DataDocument?
    @State private var exportType: UTType = .json
    @State private var exportName = "compras-de-casa"
    @State private var exporting = false
    @State private var importing = false
    @State private var candidateBackup: Household?
    @State private var confirmRestore = false

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { homeView }
                .tabItem { Label(AppTab.home.rawValue, systemImage: AppTab.home.icon) }.tag(AppTab.home)
            NavigationStack { shoppingView }
                .tabItem { Label(AppTab.shopping.rawValue, systemImage: AppTab.shopping.icon) }.tag(AppTab.shopping)
            NavigationStack { stockView }
                .tabItem { Label(AppTab.stock.rawValue, systemImage: AppTab.stock.icon) }.tag(AppTab.stock)
            NavigationStack { expensesView }
                .tabItem { Label(AppTab.expenses.rawValue, systemImage: AppTab.expenses.icon) }.tag(AppTab.expenses)
            NavigationStack { pricesView }
                .tabItem { Label(AppTab.prices.rawValue, systemImage: AppTab.prices.icon) }.tag(AppTab.prices)
        }
        .sheet(item: $editor) { route in
            EditorView(route: route, data: store.data).environmentObject(store)
        }
        .alert("Compras de Casa", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: exportType, defaultFilename: exportName) { result in
            if case .failure(let error) = result { store.errorMessage = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let bytes = try Data(contentsOf: url)
                guard bytes.count <= 10_000_000 else { throw HouseholdError.invalidData }
                let backup = try JSONDecoder().decode(Household.self, from: bytes)
                try backup.validate()
                candidateBackup = backup
                confirmRestore = true
            } catch { store.errorMessage = "Não foi possível importar: " + error.localizedDescription }
        }
        .confirmationDialog("Substituir todos os dados atuais pela cópia selecionada?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("Restaurar cópia", role: .destructive) {
                if let backup = candidateBackup { store.restore(backup) }
                candidateBackup = nil
            }
            Button("Cancelar", role: .cancel) { candidateBackup = nil }
        }
    }

    private func exportBackup() {
        do {
            exportDocument = DataDocument(raw: try store.backup())
            exportType = .json
            exportName = "compras-de-casa-" + Household.monthKey(Date()) + "-backup"
            exporting = true
        } catch { store.errorMessage = error.localizedDescription }
    }

    private func exportCSV() {
        exportDocument = DataDocument(raw: Data(store.data.csv(in: month).utf8))
        exportType = .commaSeparatedText
        exportName = "despesas-" + Household.monthKey(month)
        exporting = true
    }

    private var homeView: some View {
        let data = store.data
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("100% offline", systemImage: "lock.shield.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(green)
                    Text("Olá, Rui!").font(.largeTitle.bold())
                    Text("Organiza as compras e controla os gastos da casa.")
                        .foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 10) {
                    metric("Gasto este mês", Display.money(data.spending(in: Date())), "eurosign.circle.fill", highlight: true)
                    HStack(spacing: 10) {
                        metric("Por comprar", String(data.pending.count), "cart")
                        metric("Stock baixo", String(data.lowStock.count), "shippingbox")
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Orçamento mensal").font(.headline)
                        Spacer()
                        Button(data.budget(in: Date()) == nil ? "Definir" : "Alterar") { editor = .budget(Date()) }
                    }
                    BudgetMeter(spent: data.spending(in: Date()), limit: data.budget(in: Date()))
                }.houseCard()
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Reposição necessária").font(.headline)
                        Spacer()
                        Button("Despensa") { tab = .stock }
                    }
                    if data.lowStock.isEmpty {
                        Text("Sem produtos com stock baixo.").foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(data.lowStock.prefix(6))) { item in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.name).fontWeight(.medium)
                                    Text(Display.quantity(item.quantity) + " " + item.unit.rawValue + " disponíveis").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button { store.update { $0.restock(item) } } label: { Label("Lista", systemImage: "plus") }
                                    .buttonStyle(.bordered)
                            }
                        }
                    }
                }.houseCard()
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Próximas compras").font(.headline)
                        Spacer()
                        Button("Ver lista") { tab = .shopping }
                    }
                    if data.pending.isEmpty {
                        Text("A lista está vazia.").foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(data.pending.prefix(5))) { item in
                            HStack {
                                Text(item.name)
                                Spacer()
                                Text(Display.quantity(item.quantity) + " " + item.unit.rawValue).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button {
                        editor = .shopping(nil)
                    } label: {
                        Label("Adicionar produto", systemImage: "plus").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent)
                }.houseCard()
                if !store.readable {
                    Button("Voltar a ler dados locais") { store.reload() }.buttonStyle(.bordered)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Label("Cópia de segurança", systemImage: "externaldrive").font(.headline)
                    Text("Os dados ficam neste iPhone. Guarda uma cópia JSON nos Ficheiros para poder recuperá-los, mesmo após desinstalar.").font(.footnote).foregroundStyle(.secondary)
                    Button { exportBackup() } label: { Label("Exportar cópia", systemImage: "square.and.arrow.up") }.disabled(!store.readable)
                    Button { importing = true } label: { Label("Restaurar cópia", systemImage: "square.and.arrow.down") }
                }.houseCard()
            }.padding()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Compras de Casa")
    }

    private func metric(_ title: String, _ amount: String, _ icon: String, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: icon).font(.title3)
            Text(amount).font(.title2.bold()).minimumScaleFactor(0.65).lineLimit(1)
            Text(title).font(.subheadline)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(highlight ? green : Color(uiColor: .secondarySystemGroupedBackground))
            .foregroundColor(highlight ? .white : .primary)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var filteredShopping: [ShoppingItem] {
        store.data.shopping.filter { shopSearch.isEmpty || Household.normalize($0.name + " " + $0.category.rawValue).contains(Household.normalize(shopSearch)) }
    }

    private var shoppingView: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Total estimado").font(.caption).foregroundStyle(.secondary)
                        Text(Display.money(store.data.estimatedTotal)).font(.title2.bold())
                    }
                    Spacer()
                    Text("\(store.data.checked.count) / \(store.data.shopping.count) comprados").font(.subheadline)
                }
                if !store.data.pending.isEmpty {
                    ShareLink(item: store.data.shareList) {
                        Label("Partilhar lista", systemImage: "square.and.arrow.up")
                    }
                }
                Button {
                    editor = .checkout
                } label: { Label("Finalizar compra", systemImage: "checkmark.circle.fill").fontWeight(.semibold) }
                    .disabled(store.data.checked.isEmpty || !store.readable)
            }
            if filteredShopping.isEmpty {
                EmptyRow(icon: "cart", text: "Adiciona os produtos de que precisas.")
            }
            ForEach(ProductCategory.allCases) { category in
                let items = filteredShopping.filter { $0.category == category }
                if !items.isEmpty {
                    Section(category.rawValue) {
                        ForEach(items) { item in
                            HStack(spacing: 12) {
                                Button {
                                    store.update { data in
                                        if let i = data.shopping.firstIndex(where: { $0.id == item.id }) { data.shopping[i].bought.toggle() }
                                    }
                                } label: {
                                    Image(systemName: item.bought ? "checkmark.circle.fill" : "circle")
                                        .font(.title2).foregroundColor(item.bought ? green : .secondary)
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(item.bought ? "Desmarcar \(item.name)" : "Marcar \(item.name)")
                                Button {
                                    editor = .shopping(item)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.name).strikethrough(item.bought).foregroundColor(item.bought ? .secondary : .primary)
                                            Text(Display.quantity(item.quantity) + " " + item.unit.rawValue).font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(Display.money(item.quantity * item.estimate)).foregroundStyle(.secondary)
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                    }
                                }.buttonStyle(.plain)
                            }
                            .accessibilityElement(children: .contain)
                        }
                    }
                }
            }
        }
        .navigationTitle("Compras")
        .searchable(text: $shopSearch, prompt: "Pesquisar produtos")
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { addButton { editor = .shopping(nil) } } }
    }

    private var filteredStock: [StockItem] {
        store.data.stock.filter { stockSearch.isEmpty || Household.normalize($0.name + " " + $0.category.rawValue).contains(Household.normalize(stockSearch)) }
    }

    private var stockView: some View {
        List {
            Section {
                HStack {
                    Label("\(store.data.stock.count) produtos", systemImage: "shippingbox")
                    Spacer()
                    Label("\(store.data.lowStock.count) a repor", systemImage: "exclamationmark.circle")
                        .foregroundColor(store.data.lowStock.isEmpty ? .secondary : .orange)
                }.font(.subheadline)
            }
            if filteredStock.isEmpty {
                EmptyRow(icon: "shippingbox", text: "Adiciona produtos e define um stock mínimo.")
            }
            ForEach(ProductCategory.allCases) { category in
                let items = filteredStock.filter { $0.category == category }
                if !items.isEmpty {
                    Section(category.rawValue) {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 10) {
                                Button { editor = .stock(item) } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.name).fontWeight(.medium).foregroundStyle(.primary)
                                            Text("Mínimo: " + Display.quantity(item.minimum) + " " + item.unit.rawValue)
                                                .font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if item.low {
                                            Text("Repor").font(.caption.weight(.semibold)).foregroundColor(.orange)
                                        }
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                    }
                                }.buttonStyle(.plain)
                                HStack {
                                    Button { adjustStock(item, direction: -1) } label: { Image(systemName: "minus.circle").font(.title2) }
                                        .buttonStyle(.borderless).accessibilityLabel("Diminuir \(item.name)")
                                    Text(Display.quantity(item.quantity) + " " + item.unit.rawValue).font(.headline).monospacedDigit()
                                    Button { adjustStock(item, direction: 1) } label: { Image(systemName: "plus.circle").font(.title2) }
                                        .buttonStyle(.borderless).accessibilityLabel("Aumentar \(item.name)")
                                    Spacer()
                                    if item.low {
                                        Button { store.update { $0.restock(item) } } label: { Label("Lista", systemImage: "plus") }
                                            .buttonStyle(.borderless)
                                    }
                                }
                            }.padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .navigationTitle("Despensa")
        .searchable(text: $stockSearch, prompt: "Pesquisar na despensa")
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { addButton { editor = .stock(nil) } } }
    }

    private func adjustStock(_ item: StockItem, direction: Int) {
        store.update { data in
            if let i = data.stock.firstIndex(where: { $0.id == item.id }) {
                let step: Decimal = item.unit == .gram || item.unit == .millilitre ? 100 : 1
                data.stock[i].quantity = max(0, data.stock[i].quantity + step * Decimal(direction))
            }
        }
    }

    private var expensesView: some View {
        let rows = store.data.expenses(in: month)
        let spent = store.data.spending(in: month)
        return List {
            Section {
                HStack {
                    Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }.buttonStyle(.borderless).accessibilityLabel("Mês anterior")
                    Spacer()
                    Text(month.formatted(.dateTime.month(.wide).year())).font(.headline)
                    Spacer()
                    Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }.buttonStyle(.borderless).accessibilityLabel("Mês seguinte")
                }
                BudgetMeter(spent: spent, limit: store.data.budget(in: month))
                Button("Definir orçamento") { editor = .budget(month) }
                Button { exportCSV() } label: { Label("Exportar despesas (CSV)", systemImage: "square.and.arrow.up") }
            }
            if !rows.isEmpty {
                Section("Por categoria") {
                    ForEach(ProductCategory.allCases) { category in
                        let total = rows.filter { $0.category == category }.reduce(Decimal(0)) { $0 + $1.amount }
                        if total > 0 {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack { Text(category.rawValue); Spacer(); Text(Display.money(total)).bold() }
                                ProgressView(value: spent > 0 ? min(1, NSDecimalNumber(decimal: total / spent).doubleValue) : 0)
                            }
                        }
                    }
                }
            }
            Section("Histórico") {
                if rows.isEmpty { EmptyRow(icon: "creditcard", text: "Sem despesas neste mês.") }
                ForEach(rows) { item in
                    Button { editor = .expense(item) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name).foregroundStyle(.primary)
                                Text(item.date.formatted(date: .numeric, time: .omitted) + (item.store.isEmpty ? "" : " · " + item.store))
                                    .foregroundStyle(.secondary).font(.caption)
                            }
                            Spacer()
                            Text(Display.money(item.amount)).foregroundStyle(.primary).bold()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("Despesas")
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { addButton { editor = .expense(nil) } } }
    }

    private func changeMonth(_ offset: Int) {
        if let date = Calendar.current.date(byAdding: .month, value: offset, to: month) { month = date }
    }

    private struct PriceGroup: Identifiable {
        let id: String
        let rows: [PriceRecord]
    }

    private var priceGroups: [PriceGroup] {
        let filtered = store.data.prices.filter { priceSearch.isEmpty || Household.normalize($0.name + " " + $0.store).contains(Household.normalize(priceSearch)) }
        let groups = Dictionary(grouping: filtered) { Household.normalize($0.name) + "|" + $0.unit.base.rawValue }
        return groups.keys.sorted().map { key in PriceGroup(id: key, rows: groups[key] ?? []) }
    }

    private var pricesView: some View {
        List {
            Section {
                Text("Regista os preços das lojas. Compara o preço por kg, litro ou unidade e o custo efetivo de embalagens inteiras. Não consulta preços online.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if priceGroups.isEmpty {
                EmptyRow(icon: "tag", text: "Regista preços nas lojas onde costumas comprar.")
            }
            ForEach(priceGroups) { group in
                if let first = group.rows.first {
                    priceSection(group: group, first: first)
                }
            }
            if !store.data.prices.isEmpty {
                Section("Histórico de preços") {
                    ForEach(store.data.prices.sorted { $0.date > $1.date }) { row in
                        Button { editor = .price(row) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(row.name).foregroundStyle(.primary)
                                    Text(row.store + " · " + row.date.formatted(date: .numeric, time: .omitted))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(Display.money(row.price)).foregroundStyle(.primary)
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Preços")
        .searchable(text: $priceSearch, prompt: "Produto ou loja")
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { addButton { editor = .price(nil) } } }
    }

    @ViewBuilder private func priceSection(group: PriceGroup, first: PriceRecord) -> some View {
        let latest = store.data.newestPrices(group.rows)
        let needed = store.data.needed(for: first)
        let bestUnit = latest.first?.unitPrice
        let bestTotal = latest.map { $0.totalCost(needed: needed) }.min()
        Section(first.name + " · por " + first.unit.base.rawValue) {
            if needed > 0 {
                Text("Na lista: " + Display.quantity(needed) + " " + first.unit.base.rawValue).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(latest) { row in
                Button { editor = .price(row) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(row.store).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Text(Display.money(row.unitPrice) + "/" + row.unit.base.rawValue).fontWeight(.semibold).foregroundStyle(.primary)
                        }
                        Text(Display.money(row.price) + " / " + Display.quantity(row.packageQuantity) + " " + row.unit.rawValue + " · " + row.date.formatted(date: .numeric, time: .omitted))
                            .font(.caption).foregroundStyle(.secondary)
                        if latest.count > 1, let bestUnit = bestUnit, row.unitPrice == bestUnit {
                            Label("Menor preço unitário", systemImage: "checkmark.seal.fill").font(.caption.weight(.semibold)).foregroundColor(green)
                        }
                        if needed > 0 {
                            Text("Custo para a lista: " + Display.money(row.totalCost(needed: needed))).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                            if latest.count > 1, let bestTotal = bestTotal, row.totalCost(needed: needed) == bestTotal {
                                Label("Mais barato para a lista", systemImage: "checkmark.seal.fill").font(.caption.weight(.semibold)).foregroundColor(green)
                            }
                        }
                    }.padding(.vertical, 5)
                }.buttonStyle(.plain)
            }
        }
    }

    private func addButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: "plus").fontWeight(.semibold) }
            .accessibilityLabel("Adicionar")
            .disabled(!store.readable)
    }
}

private struct BudgetMeter: View {
    var spent: Decimal
    var limit: Decimal?
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(Display.money(spent) + " gastos").font(.title2.bold())
            if let limit = limit, limit > 0 {
                ProgressView(value: min(1, NSDecimalNumber(decimal: spent / limit).doubleValue))
                    .tint(spent > limit ? .red : green)
                HStack {
                    Text("Limite " + Display.money(limit))
                    Spacer()
                    Text(Display.money(limit - spent) + " disponíveis")
                        .foregroundColor(spent > limit ? .red : .secondary)
                }.font(.caption)
            } else {
                Text("Define um limite para as despesas do mês.").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

private struct EmptyRow: View {
    var icon: String
    var text: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.largeTitle).foregroundStyle(.secondary)
            Text(text).font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 24)
    }
}

private extension View {
    func houseCard() -> some View {
        self.padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
