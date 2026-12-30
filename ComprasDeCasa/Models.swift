import Foundation

enum ProductCategory: String, Codable, CaseIterable, Identifiable {
    case food = "Alimentação"
    case produce = "Fruta e legumes"
    case meat = "Carne e peixe"
    case dairy = "Leite e derivados"
    case bakery = "Padaria"
    case drinks = "Bebidas"
    case hygiene = "Higiene"
    case cleaning = "Limpeza"
    case frozen = "Congelados"
    case other = "Outros"
    var id: String { rawValue }
}

enum Measure: String, Codable, CaseIterable, Identifiable {
    case item = "un", kilogram = "kg", gram = "g", litre = "L", millilitre = "ml", package = "emb"
    var id: String { rawValue }
    var base: Measure {
        switch self { case .gram: return .kilogram; case .millilitre: return .litre; default: return self }
    }
    var factor: Decimal { self == .gram || self == .millilitre ? 0.001 : 1 }
    func baseAmount(_ quantity: Decimal) -> Decimal { quantity * factor }
}

struct ShoppingItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var category: ProductCategory
    var quantity: Decimal
    var unit: Measure
    var estimate: Decimal
    var bought = false
}

struct StockItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var category: ProductCategory
    var quantity: Decimal
    var unit: Measure
    var minimum: Decimal
    var low: Bool { quantity <= minimum }
}

struct Expense: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var store: String
    var category: ProductCategory
    var amount: Decimal
    var date: Date
}

struct PriceRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var store: String
    var packageQuantity: Decimal
    var unit: Measure
    var price: Decimal
    var date: Date
    var baseQuantity: Decimal { unit.baseAmount(packageQuantity) }
    var unitPrice: Decimal { baseQuantity > 0 ? price / baseQuantity : 0 }

    func totalCost(needed: Decimal) -> Decimal {
        guard baseQuantity > 0, needed > 0 else { return 0 }
        var ratio = needed / baseQuantity
        var rounded = Decimal()
        NSDecimalRound(&rounded, &ratio, 0, .up)
        return rounded * price
    }
}

enum HouseholdError: LocalizedError {
    case emptyCheckout
    case invalidData
    var errorDescription: String? {
        switch self {
        case .emptyCheckout: return "Marca pelo menos um produto como comprado."
        case .invalidData: return "Os dados têm um formato ou valor inválido."
        }
    }
}

struct Household: Codable, Equatable {
    var schemaVersion = 1
    var shopping: [ShoppingItem] = []
    var stock: [StockItem] = []
    var expenses: [Expense] = []
    var prices: [PriceRecord] = []
    var budgets: [String: Decimal] = [:]

    var estimatedTotal: Decimal { shopping.reduce(0) { $0 + $1.quantity * $1.estimate } }
    var checked: [ShoppingItem] { shopping.filter(\.bought) }
    var pending: [ShoppingItem] { shopping.filter { !$0.bought } }
    var lowStock: [StockItem] { stock.filter(\.low) }

    static func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_PT"))
            .lowercased()
    }

    static func monthKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    func expenses(in month: Date) -> [Expense] {
        expenses.filter { Self.monthKey($0.date) == Self.monthKey(month) }
            .sorted { $0.date > $1.date }
    }
    func spending(in month: Date) -> Decimal { expenses(in: month).reduce(0) { $0 + $1.amount } }
    func budget(in month: Date) -> Decimal? { budgets[Self.monthKey(month)] }

    mutating func completePurchase(store: String, total: Decimal, date: Date, category: ProductCategory) throws {
        guard !checked.isEmpty else { throw HouseholdError.emptyCheckout }
        guard total > 0, !Self.normalize(store).isEmpty else { throw HouseholdError.invalidData }
        let items = checked
        for item in items {
            if let index = stock.firstIndex(where: { Self.normalize($0.name) == Self.normalize(item.name) && $0.unit.base == item.unit.base }) {
                stock[index].quantity += item.unit.baseAmount(item.quantity) / stock[index].unit.factor
            } else {
                stock.append(StockItem(name: item.name, category: item.category, quantity: item.quantity, unit: item.unit, minimum: item.unit == .gram || item.unit == .millilitre ? 100 : 1))
            }
        }
        expenses.append(Expense(name: "Compras de supermercado", store: store, category: category, amount: total, date: date))
        shopping.removeAll(where: \.bought)
    }

    mutating func restock(_ item: StockItem) {
        guard !shopping.contains(where: { !$0.bought && Self.normalize($0.name) == Self.normalize(item.name) && $0.unit.base == item.unit.base }) else { return }
        let step: Decimal = item.unit == .gram || item.unit == .millilitre ? 100 : 1
        shopping.append(ShoppingItem(name: item.name, category: item.category, quantity: max(step, item.minimum + step - item.quantity), unit: item.unit, estimate: 0))
    }

    func needed(for record: PriceRecord) -> Decimal {
        pending.filter { Self.normalize($0.name) == Self.normalize(record.name) && $0.unit.base == record.unit.base }
            .reduce(0) { $0 + $1.unit.baseAmount($1.quantity) }
    }

    func newestPrices(_ records: [PriceRecord]) -> [PriceRecord] {
        var used = Set<String>()
        return records.reversed().sorted { $0.date > $1.date }.filter { used.insert(Self.normalize($0.store)).inserted }
            .sorted { $0.unitPrice < $1.unitPrice }
    }

    func validate() throws {
        func validName(_ s: String) -> Bool { !Self.normalize(s).isEmpty && s.count <= 200 }
        func unique<T: Identifiable>(_ items: [T]) -> Bool where T.ID: Hashable { Set(items.map(\.id)).count == items.count }
        guard schemaVersion == 1, unique(shopping), unique(stock), unique(expenses), unique(prices),
              shopping.allSatisfy({ validName($0.name) && $0.quantity > 0 && $0.estimate >= 0 }),
              stock.allSatisfy({ validName($0.name) && $0.quantity >= 0 && $0.minimum >= 0 }),
              expenses.allSatisfy({ validName($0.name) && $0.amount > 0 && $0.store.count <= 200 }),
              prices.allSatisfy({ validName($0.name) && validName($0.store) && $0.packageQuantity > 0 && $0.price >= 0 }),
              budgets.allSatisfy({ $0.key.range(of: #"^\d{4}-(0[1-9]|1[0-2])$"#, options: .regularExpression) != nil && $0.value >= 0 })
        else { throw HouseholdError.invalidData }
    }

    func csv(in month: Date) -> String {
        func quoted(_ value: String) -> String {
            var v = value
            if let first = v.first, "=+-@".contains(first) { v = "'" + v }
            return "\"" + v.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_PT")
        formatter.dateFormat = "dd/MM/yyyy"
        let header = "Data;Descrição;Loja;Categoria;Valor (€)\r\n"
        let records = expenses(in: month).map { expense in
            [formatter.string(from: expense.date), expense.name, expense.store, expense.category.rawValue,
             NSDecimalNumber(decimal: expense.amount).stringValue.replacingOccurrences(of: ".", with: ",")]
                .map(quoted).joined(separator: ";")
        }
        return "\u{FEFF}" + header + records.joined(separator: "\r\n")
    }

    var shareList: String {
        "Lista de compras\n" + pending.map { "• \($0.name) — \(Display.quantity($0.quantity)) \($0.unit.rawValue)" }.joined(separator: "\n")
    }
}

enum Display {
    static func quantity(_ value: Decimal, digits: Int = 3) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_PT")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = digits
        return f.string(from: NSDecimalNumber(decimal: value)) ?? NSDecimalNumber(decimal: value).stringValue
    }

    static func money(_ value: Decimal) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_PT")
        f.numberStyle = .currency
        f.currencyCode = "EUR"
        return f.string(from: NSDecimalNumber(decimal: value)) ?? "\(quantity(value, digits: 2)) €"
    }

    static func parse(_ text: String) -> Decimal? {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.range(of: #"^[0-9]+([.,][0-9]{1,3})?$"#, options: .regularExpression) != nil else { return nil }
        return Decimal(string: raw.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX"))
    }
}
