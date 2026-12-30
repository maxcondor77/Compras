import Foundation
import SwiftUI

final class LocalStore: ObservableObject {
    @Published private(set) var data = Household()
    @Published var errorMessage: String?
    @Published private(set) var readable = true
    let file: URL

    init(file: URL? = nil) {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ComprasDeCasa", isDirectory: true)
        self.file = file ?? root.appendingPathComponent("dados.json")
        reload()
    }

    func reload() {
        do {
            if FileManager.default.fileExists(atPath: file.path) {
                let restored = try JSONDecoder().decode(Household.self, from: Data(contentsOf: file))
                try restored.validate()
                data = restored
            }
            readable = true
        } catch {
            readable = false
            errorMessage = "Não foi possível ler os dados locais. O ficheiro não foi substituído. Restaura uma cópia de segurança ou volta a tentar."
        }
    }

    @discardableResult
    func update(_ change: (inout Household) throws -> Void) -> Bool {
        guard readable else {
            errorMessage = "Os dados estão protegidos até conseguires ler ou restaurar o ficheiro."
            return false
        }
        var next = data
        do {
            try change(&next)
            try save(next)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func restore(_ next: Household) -> Bool {
        do {
            try save(next)
            readable = true
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func save(_ next: Household) throws {
        try next.validate()
        let folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var folderURL = folder
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try folderURL.setResourceValues(resources)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(next).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        data = next
    }

    func backup() throws -> Data {
        guard readable else { throw HouseholdError.invalidData }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(data)
    }
}
