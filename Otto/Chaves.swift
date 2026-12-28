import Foundation
import Security

/// As chaves das IAs, no cofre do iPhone. Não saem dele num backup.
enum Chaves {
    struct Company: Identifiable { var id: String; var name: String; var page: URL }
    static let companies = [
        Company(id: "gemini", name: "Gemini", page: URL(string: "https://aistudio.google.com/apikey")!),
        Company(id: "groq", name: "Groq", page: URL(string: "https://console.groq.com/keys")!),
        Company(id: "openrouter", name: "OpenRouter", page: URL(string: "https://openrouter.ai/keys")!),
    ]

    static func all() -> [String: String] {
        companies.reduce(into: [:]) { $0[$1.id] = read($1.id) }
    }

    private static func place(_ id: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "otto-ia", kSecAttrAccount: id]
    }

    static func read(_ id: String) -> String? {
        var found: CFTypeRef?
        let ask = place(id).merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(ask as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Vazio apaga.
    @discardableResult static func save(_ id: String, _ key: String) -> Bool {
        SecItemDelete(place(id) as CFDictionary)
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return true }
        let item = place(id).merging([kSecValueData: Data(clean.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
