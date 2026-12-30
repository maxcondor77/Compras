import Foundation

func check(_ condition: @autoclosure () -> Bool, _ label: String) {
    guard condition() else {
        print("FALHOU: \(label)")
        exit(1)
    }
    print("OK: \(label)")
}
let date = Date()
var data = Household()
data.budgets[Household.monthKey(date)] = 50
data.shopping = [
    ShoppingItem(name: "Arroz", category: .food, quantity: 1500, unit: .gram, estimate: 0, bought: true),
    ShoppingItem(name: "Leite", category: .dairy, quantity: 2, unit: .litre, estimate: 1)
]
data.stock = [StockItem(name: "Arroz", category: .food, quantity: 0, unit: .gram, minimum: 500)]
do {
    try data.completePurchase(store: "Loja A", total: 3.60, date: date, category: .food)
    check(data.stock[0].quantity == 1500, "Stock atualizado")
    check(data.shopping.count == 1 && data.shopping[0].name == "Leite", "Produto não comprado permanece")
    check(data.expenses.count == 1, "Despesa criada uma vez")
    check(data.budget(in: date)! - data.spending(in: date) == 46.40, "Orçamento remanescente 46,40 €")
    do {
        try data.completePurchase(store: "Loja A", total: 3.60, date: date, category: .food)
        check(false, "Compra duplicada impedida")
    } catch { check(data.expenses.count == 1, "Compra duplicada impedida") }

    let a = PriceRecord(name: "Arroz", store: "Loja A", packageQuantity: 750, unit: .gram, price: 1.80, date: date)
    let b = PriceRecord(name: "Arroz", store: "Loja B", packageQuantity: 1, unit: .kilogram, price: 2.20, date: date)
    check(a.unitPrice == 2.40 && b.unitPrice == 2.20, "Normalização €/kg")
    check(a.totalCost(needed: 1.5) == 3.60 && b.totalCost(needed: 1.5) == 4.40, "Comparação por embalagens inteiras")

    data.stock.append(StockItem(name: "Batatas", category: .produce, quantity: 0, unit: .kilogram, minimum: 2))
    let low = data.stock.last!
    data.restock(low)
    data.restock(low)
    check(data.shopping.filter { $0.name == "Batatas" }.count == 1, "Reposição sem duplicação")
    check(data.stock.filter(\.low).contains(where: { $0.name == "Batatas" }), "Aviso de stock mínimo")

    data.shopping.append(ShoppingItem(name: "Arroz", category: .food, quantity: 1, unit: .kilogram, estimate: 2.2, bought: true))
    try data.completePurchase(store: "Loja B", total: 2.2, date: date, category: .food)
    check(data.stock[0].quantity == 2500, "Conversão kg para g no mesmo artigo")

    try data.validate()
    let encoded = try JSONEncoder().encode(data)
    let decoded = try JSONDecoder().decode(Household.self, from: encoded)
    check(decoded == data, "Cópia de segurança JSON")
    check(Display.parse("2,50") == 2.5 && Display.parse("2.50") == 2.5, "Valores decimais em português")
    check(Display.parse("-1") == nil && Display.parse("2,3,4") == nil, "Valores inválidos rejeitados")
    check(data.csv(in: date).contains("Compras de supermercado"), "Exportação CSV")
    check(data.shareList.contains("Leite"), "Partilha de lista")
    print("Todos os testes do modelo passaram.")
} catch {
    print("FALHOU: \(error)")
    exit(1)
}
