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

    /// Places a tray piece. Returns the squares that were cleared, or nil if the move is illegal.
    mutating func place(slot: Int, row: Int, col: Int) -> Set<Int>? {
        guard tray.indices.contains(slot), let piece = tray[slot],
              canPlace(piece, row: row, col: col) else { return nil }

        for cell in piece.cells {
            board[(row + cell.row) * Self.size + col + cell.col] = piece.color
        }
        tray[slot] = nil

        var cleared = Set<Int>()
        var lines = 0
        for i in 0..<Self.size {
            let rowSquares = (0..<Self.size).map { i * Self.size + $0 }
            let colSquares = (0..<Self.size).map { $0 * Self.size + i }
            for line in [rowSquares, colSquares] where line.allSatisfy({ board[$0] != nil }) {
                cleared.formUnion(line)
                lines += 1
            }
        }
        for square in cleared { board[square] = nil }

        combo = lines > 0 ? combo + 1 : 0
        score += piece.cells.count + 5 * lines * (lines + 1) * combo

        if tray.allSatisfy({ $0 == nil }) { deal() }
        return cleared
    }

    /// Deals three pieces, making sure at least one of them can be played.
    mutating func deal() {
        let playable = Piece.all.filter(fitsAnywhere)
        tray = [playable.randomElement(), Piece.all.randomElement(), Piece.all.randomElement()].shuffled()
    }
}
