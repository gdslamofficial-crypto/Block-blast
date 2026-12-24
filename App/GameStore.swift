import SwiftUI

/// One line clear, kept on screen while it animates.
struct Burst: Identifiable {
    let id = UUID()
    let squares: [Int: Int]
    let points: Int
    let combo: Int
}

/// A piece that auto play is moving to the board.
struct Flight {
    let move: Move
    var landed = false
}

@MainActor
final class GameStore: ObservableObject {
    @Published private(set) var game: Game
    @Published private(set) var best: Int
    @Published private(set) var burst: Burst?
    @Published private(set) var flight: Flight?
    @Published private(set) var autoPlay = false

    private let defaults = UserDefaults.standard
    private var autoTask: Task<Void, Never>?

    init() {
        best = defaults.integer(forKey: "best")
        if let data = defaults.data(forKey: "game"),
           let saved = try? JSONDecoder().decode(Game.self, from: data) {
            game = saved
        } else {
            game = Game()
        }
    }

    func place(_ move: Move) {
        let oldScore = game.score
        guard let cleared = game.place(slot: move.slot, row: move.row, col: move.col) else { return }
        best = max(best, game.score)
        save()

        if game.isOver {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        } else {
            UIImpactFeedbackGenerator(style: cleared.isEmpty ? .light : .heavy).impactOccurred()
        }
        if !cleared.isEmpty {
            burst = Burst(squares: cleared, points: game.score - oldScore, combo: game.combo)
        }
    }

    func restart() {
        let wasAuto = autoPlay
        setAutoPlay(false)
        game = Game()
        burst = nil
        save()
        setAutoPlay(wasAuto)
    }

    func setAutoPlay(_ on: Bool) {
        autoTask?.cancel()
        autoTask = nil
        flight = nil
        autoPlay = on
        if on { autoTask = Task { await runAutoPlay() } }
    }

    private func runAutoPlay() async {
        while !Task.isCancelled {
            let current = game
            let move = await Task.detached(priority: .userInitiated) { current.bestMove() }.value
            guard !Task.isCancelled, let move = move else { return }

            flight = Flight(move: move)
            guard await pause(0.05) else { return }
            withAnimation(.easeInOut(duration: 0.28)) { flight?.landed = true }
            guard await pause(0.32) else { return }
            flight = nil
            place(move)
            guard await pause(0.2) else { return }
        }
    }

    /// Returns false if auto play was switched off while waiting.
    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        return !Task.isCancelled
    }

    private func save() {
        defaults.set(best, forKey: "best")
        defaults.set(try? JSONEncoder().encode(game), forKey: "game")
    }
}
