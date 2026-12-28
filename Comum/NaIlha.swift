import ActivityKit
import SwiftUI

/// O que a ilha mostra. Vai inteiro em cada mudança: sem conta paga, o app e a ilha não dividem arquivos.
struct NaIlha: ActivityAttributes {
    struct Choice: Codable, Hashable, Identifiable {
        var id: String
        var label: String
        var strong = false
    }

    struct ContentState: Codable, Hashable {
        enum Scene: String, Codable { case home, reply, timer }
        var scene: Scene
        var title = ""
        var text = ""
        var start: Date?
        var end: Date?
        /// Parado, faltando isto.
        var left: TimeInterval?
        var buttons: [Choice] = []
        var creature: String
        var color: String
        /// Na ilha de sempre: vem chuva, até `end`.
        var rain: Bool?
    }

    static let otto = "otto"
    /// O id do timer, ou `otto` para a presença dele na ilha.
    var id: String
}

extension TimeInterval {
    /// 9:05, 1:02:00
    var clock: String {
        let s = Int(self.rounded(.up))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
