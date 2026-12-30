import SwiftUI

@main
struct ComprasDeCasaApp: App {
    @StateObject private var store = LocalStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .tint(Color(red: 0.08, green: 0.36, blue: 0.26))
                .environment(\.locale, Locale(identifier: "pt_PT"))
        }
    }
}
