import SwiftUI

@main
struct BlockPuzzleApp: App {
    var body: some Scene {
        WindowGroup {
            GameView().preferredColorScheme(.dark)
        }
    }
}

final class GameStore: ObservableObject {
    @Published private(set) var game: Game
    @Published private(set) var best: Int
    @Published private(set) var flash: Set<Int> = []
    @Published private(set) var flashOpacity = 0.0

    private let defaults = UserDefaults.standard

    init() {
        best = defaults.integer(forKey: "best")
        if let data = defaults.data(forKey: "game"),
           let saved = try? JSONDecoder().decode(Game.self, from: data) {
            game = saved
        } else {
            game = Game()
        }
    }

    func place(slot: Int, row: Int, col: Int) {
        guard let cleared = game.place(slot: slot, row: row, col: col) else { return }
        best = max(best, game.score)
        save()

        if game.isOver {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        } else {
            UIImpactFeedbackGenerator(style: cleared.isEmpty ? .light : .heavy).impactOccurred()
        }

        guard !cleared.isEmpty else { return }
        flash = cleared
        flashOpacity = 1
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.45)) { self.flashOpacity = 0 }
        }
    }

    func restart() {
        game = Game()
        save()
    }

    private func save() {
        defaults.set(best, forKey: "best")
        defaults.set(try? JSONEncoder().encode(game), forKey: "game")
    }
}
