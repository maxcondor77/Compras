import SwiftUI

struct EditorView: View {
    @EnvironmentObject private var store: LocalStore
    @Environment(\.dismiss) private var dismiss
    let route: EditorRoute

    @State private var name = ""
    @State private var shop = ""
    @State private var category = ProductCategory.food
    @State private var unit = Measure.item
    @State private var quantity = "1"
    @State private var value = ""
    @State private var minimum = "1"
    @State private var date = Date()
    @State private var validation: String?
    @State private var confirmDelete = false
    @State private var committing = false

    init(route: EditorRoute, data: Household) {
        self.route = route
        switch route {
        case .shopping(let item):
            if let item = item {
                _name = State(initialValue: item.name)
                _category = State(initialValue: item.category)
                _unit = State(initialValue: item.unit)
                _quantity = State(initialValue: Display.quantity(item.quantity))
                _value = State(initialValue: Display.quantity(item.estimate))
            }
        case .stock(let item):
            if let item = item {
                _name = State(initialValue: item.name)
                _category = State(initialValue: item.category)
                _unit = State(initialValue: item.unit)
                _quantity = State(initialValue: Display.quantity(item.quantity))
                _minimum = State(initialValue: Display.quantity(item.minimum))
            }
        case .expense(let item):
            if let item = item {
                _name = State(initialValue: item.name)
                _shop = State(initialValue: item.store)
                _category = State(initialValue: item.category)
                _value = State(initialValue: Display.quantity(item.amount))
                _date = State(initialValue: item.date)
            }
        case .price(let item):
            if let item = item {
                _name = State(initialValue: item.name)
                _shop = State(initialValue: item.store)
                _unit = State(initialValue: item.unit)
                _quantity = State(initialValue: Display.quantity(item.packageQuantity))
                _value = State(initialValue: Display.quantity(item.price))
                _date = State(initialValue: item.date)
            }
        case .budget(let month):
            _value = State(initialValue: data.budget(in: month).map { Display.quantity($0) } ?? "")
        case .checkout:
            let estimate = data.checked.reduce(Decimal(0)) { $0 + $1.estimate * $1.quantity }
            _value = State(initialValue: estimate > 0 ? Display.quantity(estimate) : "")
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                fields
                if let validation = validation {
                    Section {
                        Label(validation, systemImage: "exclamationmark.circle").foregroundColor(.red)
                    }
                }
                if deletable {
                    Section {
                        Button("Eliminar registo", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(route.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(route.id == "checkout" ? "Finalizar" : "Guardar") { save() }
                        .fontWeight(.semibold)
                        .disabled(committing)
                }
            }
            .confirmationDialog("Eliminar este registo?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Eliminar", role: .destructive) { delete() }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }

    @ViewBuilder private var fields: some View {
        switch route {
        case .shopping:
            Section("Produto") {
                productField
                categoryPicker
                numberField("Quantidade", $quantity)
                unitPicker
            }
            Section("Estimativa") {
                numberField("Preço por unidade (€)", $value)
                Text("Opcional. A despesa real é registada ao finalizar a compra.").font(.caption).foregroundStyle(.secondary)
            }
        case .stock:
            Section("Produto") {
                productField
                categoryPicker
                unitPicker
            }
            Section("Quantidade") {
                numberField("Stock atual", $quantity)
                numberField("Stock mínimo", $minimum)
                Text("Aparece um aviso quando o stock é igual ou inferior ao mínimo.").font(.caption).foregroundStyle(.secondary)
            }
        case .expense:
            Section("Despesa") {
                TextField("Descrição", text: $name)
                TextField("Loja (opcional)", text: $shop)
                numberField("Valor total (€)", $value)
                categoryPicker
                DatePicker("Data", selection: $date, displayedComponents: .date)
            }
        case .price:
            Section("Produto e loja") {
                productField
                TextField("Loja", text: $shop)
                DatePicker("Data do preço", selection: $date, displayedComponents: .date)
            }
            Section("Embalagem") {
                numberField("Preço da embalagem (€)", $value)
                numberField("Quantidade na embalagem", $quantity)
                unitPicker
                Text("Exemplo: 750 g de arroz por 1,80 €. A app calcula automaticamente o preço por kg.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        case .budget(let month):
            Section(month.formatted(.dateTime.month(.wide).year())) {
                numberField("Limite mensal (€)", $value)
                Text("Coloca 0 para remover o limite.").font(.caption).foregroundStyle(.secondary)
            }
        case .checkout:
            Section("Compra") {
                TextField("Loja", text: $shop)
                numberField("Total real do talão (€)", $value)
                categoryPicker
                DatePicker("Data", selection: $date, displayedComponents: .date)
            }
            Section("\(store.data.checked.count) produtos comprados") {
                ForEach(store.data.checked) { item in
                    HStack { Text(item.name); Spacer(); Text(Display.quantity(item.quantity) + " " + item.unit.rawValue).foregroundStyle(.secondary) }
                }
                Text("A compra é registada uma única vez. Os produtos marcados passam para a despensa; os restantes continuam na lista.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var productField: some View { TextField("Nome do produto", text: $name) }

    private var categoryPicker: some View {
        Picker("Categoria", selection: $category) {
            ForEach(ProductCategory.allCases) { item in Text(item.rawValue).tag(item) }
        }
    }

    private var unitPicker: some View {
        Picker("Unidade", selection: $unit) {
            ForEach(Measure.allCases) { item in Text(item.rawValue).tag(item) }
        }
    }

    private func numberField(_ label: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .accessibilityLabel(label)
        }
    }

    private func cleaned(_ x: String) -> String { x.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func parseMoney(_ raw: String, optional: Bool = false) -> Decimal? {
        if raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, optional { return 0 }
        guard let number = Display.parse(raw) else { return nil }
        var original = number
        var rounded = Decimal()
        NSDecimalRound(&rounded, &original, 2, .plain)
        return original == rounded ? rounded : nil
    }

    private func fail(_ message: String) { validation = message; committing = false }

    private var deletable: Bool {
        switch route {
        case .shopping(let x): return x != nil
        case .stock(let x): return x != nil
        case .expense(let x): return x != nil
        case .price(let x): return x != nil
        default: return false
        }
    }

    private func save() {
        guard !committing else { return }
        committing = true
        validation = nil
        let n = cleaned(name), s = cleaned(shop)
        var success = false
        switch route {
        case .shopping(let original):
            guard !n.isEmpty, n.count <= 200, let q = Display.parse(quantity), q > 0, let p = parseMoney(value, optional: true) else {
                fail("Indica um nome, quantidade superior a zero e preço válido (até 2 casas decimais)."); return
            }
            let item = ShoppingItem(id: original?.id ?? UUID(), name: n, category: category, quantity: q, unit: unit, estimate: p, bought: original?.bought ?? false)
            success = store.update { data in
                if let index = data.shopping.firstIndex(where: { $0.id == item.id }) { data.shopping[index] = item }
                else { data.shopping.append(item) }
            }
        case .stock(let original):
            guard !n.isEmpty, n.count <= 200, let q = Display.parse(quantity), let m = Display.parse(minimum) else {
                fail("Indica o nome, o stock atual e o mínimo (valores não negativos)."); return
            }
            let item = StockItem(id: original?.id ?? UUID(), name: n, category: category, quantity: q, unit: unit, minimum: m)
            success = store.update { data in
                if let index = data.stock.firstIndex(where: { $0.id == item.id }) { data.stock[index] = item }
                else { data.stock.append(item) }
            }
        case .expense(let original):
            guard !n.isEmpty, n.count <= 200, s.count <= 200, let p = parseMoney(value), p > 0 else {
                fail("Indica uma descrição e um valor superior a zero."); return
            }
            let item = Expense(id: original?.id ?? UUID(), name: n, store: s, category: category, amount: p, date: date)
            success = store.update { data in
                if let index = data.expenses.firstIndex(where: { $0.id == item.id }) { data.expenses[index] = item }
                else { data.expenses.append(item) }
            }
        case .price(let original):
            guard !n.isEmpty, !s.isEmpty, n.count <= 200, s.count <= 200,
                  let q = Display.parse(quantity), q > 0, let p = parseMoney(value) else {
                fail("Indica o produto, a loja, quantidade positiva e preço válido."); return
            }
            let item = PriceRecord(id: original?.id ?? UUID(), name: n, store: s, packageQuantity: q, unit: unit, price: p, date: date)
            success = store.update { data in
                if let index = data.prices.firstIndex(where: { $0.id == item.id }) { data.prices[index] = item }
                else { data.prices.append(item) }
            }
        case .budget(let month):
            guard let p = parseMoney(value) else { fail("Indica um limite válido (até duas casas decimais)."); return }
            success = store.update { data in data.budgets[Household.monthKey(month)] = p > 0 ? p : nil }
        case .checkout:
            guard !s.isEmpty, s.count <= 200, let p = parseMoney(value), p > 0 else {
                fail("Indica uma loja e o total real do talão, superior a zero."); return
            }
            success = store.update { data in
                try data.completePurchase(store: s, total: p, date: date, category: category)
            }
        }
        if success { dismiss() }
        else { fail(store.errorMessage ?? "Não foi possível guardar."); store.errorMessage = nil }
    }

    private func delete() {
        let success = store.update { data in
            switch route {
            case .shopping(let item): data.shopping.removeAll { $0.id == item?.id }
            case .stock(let item): data.stock.removeAll { $0.id == item?.id }
            case .expense(let item): data.expenses.removeAll { $0.id == item?.id }
            case .price(let item): data.prices.removeAll { $0.id == item?.id }
            default: break
            }
        }
        if success { dismiss() }
        else { validation = store.errorMessage; store.errorMessage = nil }
    }
}
