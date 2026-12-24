import Foundation

struct Cell: Codable, Hashable {
    var row: Int
    var col: Int
}

struct Piece: Codable, Equatable {
    var cells: [Cell]
    var color: Int

    var rows: Int { (cells.map(\.row).max() ?? 0) + 1 }
    var cols: Int { (cells.map(\.col).max() ?? 0) + 1 }

    /// Builds a piece from rows of text, where "X" is a filled cell.
    init(_ pattern: [String], color: Int) {
        cells = pattern.enumerated().flatMap { r, line in
            line.enumerated().compactMap { c, ch in ch == "X" ? Cell(row: r, col: c) : nil }
        }
        self.color = color
    }

    static let all: [Piece] = [
        Piece(["X"], color: 0),
        Piece(["XX"], color: 1), Piece(["X", "X"], color: 1),
        Piece(["XXX"], color: 2), Piece(["X", "X", "X"], color: 2),
        Piece(["XXXX"], color: 3), Piece(["X", "X", "X", "X"], color: 3),
        Piece(["XXXXX"], color: 4), Piece(["X", "X", "X", "X", "X"], color: 4),
        Piece(["XX", "XX"], color: 5),
        Piece(["XXX", "XXX"], color: 5), Piece(["XX", "XX", "XX"], color: 5),
        Piece(["XXX", "XXX", "XXX"], color: 6),
        Piece(["X.", "XX"], color: 0), Piece([".X", "XX"], color: 0),
        Piece(["XX", "X."], color: 0), Piece(["XX", ".X"], color: 0),
        Piece(["X..", "X..", "XXX"], color: 1), Piece(["..X", "..X", "XXX"], color: 1),
        Piece(["XXX", "X..", "X.."], color: 1), Piece(["XXX", "..X", "..X"], color: 1),
        Piece(["X.", "X.", "XX"], color: 2), Piece([".X", ".X", "XX"], color: 2),
        Piece(["X..", "XXX"], color: 2), Piece(["..X", "XXX"], color: 2),
        Piece(["XXX", ".X."], color: 3), Piece([".X.", "XXX"], color: 3),
        Piece(["X.", "XX", "X."], color: 3), Piece([".X", "XX", ".X"], color: 3),
        Piece([".XX", "XX."], color: 4), Piece(["XX.", ".XX"], color: 4),
        Piece(["X.", "XX", ".X"], color: 6), Piece([".X", "XX", "X."], color: 6),
    ]
}

/// All the rules of the game, with no UI code.
struct Game: Codable {
    static let size = 8

    /// Colour index of each square, or nil when empty. Row by row.
    var board: [Int?] = Array(repeating: nil, count: size * size)
    /// The three pieces on offer; nil once used.
    var tray: [Piece?] = []
    var score = 0
    var combo = 0

    init() { deal() }

    var isOver: Bool {
        !tray.contains { piece in piece.map(fitsAnywhere) ?? false }
    }

    func canPlace(_ piece: Piece, row: Int, col: Int) -> Bool {
        piece.cells.allSatisfy { cell in
            let r = row + cell.row, c = col + cell.col
            return (0..<Self.size).contains(r) && (0..<Self.size).contains(c)
                && board[r * Self.size + c] == nil
        }
    }

    func fitsAnywhere(_ piece: Piece) -> Bool {
        (0..<Self.size).contains { r in
            (0..<Self.size).contains { c in canPlace(piece, row: r, col: c) }
        }
    }

    /// Places a tray piece and deals again once the tray is empty.
    /// Returns the cleared squares with their colours, or nil if the move is illegal.
    mutating func place(slot: Int, row: Int, col: Int) -> [Int: Int]? {
        let cleared = drop(slot: slot, row: row, col: col)
        if tray.allSatisfy({ $0 == nil }) { deal() }
        return cleared
    }

    private mutating func drop(slot: Int, row: Int, col: Int) -> [Int: Int]? {
        guard tray.indices.contains(slot), let piece = tray[slot],
              canPlace(piece, row: row, col: col) else { return nil }

        for cell in piece.cells {
            board[(row + cell.row) * Self.size + col + cell.col] = piece.color
        }
        tray[slot] = nil

        var cleared: [Int: Int] = [:]
        var lines = 0
        for i in 0..<Self.size {
            let rowSquares = (0..<Self.size).map { i * Self.size + $0 }
            let colSquares = (0..<Self.size).map { $0 * Self.size + i }
            for line in [rowSquares, colSquares] where line.allSatisfy({ board[$0] != nil }) {
                for square in line { cleared[square] = board[square] }
                lines += 1
            }
        }
        for square in cleared.keys { board[square] = nil }

        combo = lines > 0 ? combo + 1 : 0
        score += piece.cells.count + 5 * lines * (lines + 1) * combo

        return cleared
    }

    /// Deals three pieces, making sure at least one of them can be played.
    mutating func deal() {
        let playable = Piece.all.filter(fitsAnywhere)
        tray = [playable.randomElement(), Piece.all.randomElement(), Piece.all.randomElement()].shuffled()
    }
}

struct Move: Equatable {
    var slot: Int
    var row: Int
    var col: Int
}

/// Auto play: looks ahead through every piece in the tray, keeping only the best boards.
extension Game {
    func bestMove(beamWidth: Int = 24) -> Move? {
        var beam: [(first: Move?, game: Game, value: Double)] = [(nil, self, 0)]
        var best: Move?
        for _ in 0..<tray.count {
            var next: [(first: Move?, game: Game, value: Double)] = []
            for state in beam {
                for slot in state.game.tray.indices where state.game.tray[slot] != nil {
                    for row in 0..<Self.size {
                        for col in 0..<Self.size {
                            var game = state.game
                            guard game.drop(slot: slot, row: row, col: col) != nil else { continue }
                            let first = state.first ?? Move(slot: slot, row: row, col: col)
                            next.append((first, game, game.value(since: score)))
                        }
                    }
                }
            }
            if next.isEmpty { break }
            next.sort { $0.value > $1.value }
            beam = Array(next.prefix(beamWidth))
            best = beam[0].first
        }
        return best
    }

    /// Higher is better: open boards with smooth edges and room for the big pieces.
    private func value(since oldScore: Int) -> Double {
        var filled = 0, edges = 0
        for r in 0..<Self.size {
            for c in 0..<Self.size {
                let here = board[r * Self.size + c] != nil
                if here { filled += 1 }
                if c + 1 < Self.size, here != (board[r * Self.size + c + 1] != nil) { edges += 1 }
                if r + 1 < Self.size, here != (board[(r + 1) * Self.size + c] != nil) { edges += 1 }
            }
        }
        let bigPieces = [["XXX", "XXX", "XXX"], ["XXXXX"], ["X", "X", "X", "X", "X"]]
        let room = bigPieces.filter { fitsAnywhere(Piece($0, color: 0)) }.count
        return Double(score - oldScore) * 0.1 - Double(filled) - Double(edges) * 0.8 + Double(room) * 15
    }
}
