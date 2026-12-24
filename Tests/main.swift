// Rule checks. Run with: swiftc App/Game.swift Tests/main.swift -o /tmp/rules && /tmp/rules
import Foundation

func check(_ ok: Bool, _ name: String) {
    print(ok ? "ok   \(name)" : "FAIL \(name)")
    if !ok { exit(1) }
}

let dot = Piece(["X"], color: 0)

var g = Game()
check(g.tray.count == 3 && !g.isOver, "new game has three pieces")
g.tray = [dot, dot, dot]
check(g.place(slot: 0, row: 8, col: 0) == nil, "cannot place off the board")
check(g.place(slot: 0, row: 0, col: 0) == [:], "placing without a line clears nothing")
check(g.score == 1, "one point per square")
check(g.place(slot: 1, row: 0, col: 0) == nil, "cannot place on a filled square")
check(g.place(slot: 0, row: 1, col: 1) == nil, "cannot reuse a spent piece")

// Fill row 0 and column 0 except the corner, then complete both at once.
g = Game()
for i in 1..<8 { g.board[i] = 1; g.board[i * 8] = 1 }
g.tray = [dot, dot, dot]
check(g.place(slot: 0, row: 0, col: 0)?.count == 15, "row and column clear together")
check(g.board.allSatisfy { $0 == nil }, "cleared squares are empty")
check(g.score == 31 && g.combo == 1, "double line score")

g = Game()
g.tray = [nil, nil, dot]
_ = g.place(slot: 2, row: 0, col: 0)
check(g.tray.allSatisfy { $0 != nil }, "new pieces dealt when tray is empty")

g = Game()
for i in 0..<64 where (i / 8 + i % 8) % 2 == 0 { g.board[i] = 1 }
g.tray = [Piece(["XX"], color: 0), nil, nil]
check(g.isOver, "game ends when nothing fits")

for _ in 0..<200 {
    var p = Game()
    var moves = 0
    while !p.isOver && moves < 500 {
        search: for s in 0..<3 {
            for r in 0..<8 { for c in 0..<8 where p.place(slot: s, row: r, col: c) != nil { break search } }
        }
        moves += 1
        if p.tray.allSatisfy({ $0 == nil }) { check(false, "tray never left empty") }
    }
}
check(true, "200 random games play through")

var scores: [Int] = []
for _ in 0..<5 {
    var a = Game()
    var moves = 0
    while moves < 300, !a.isOver, let m = a.bestMove() {
        if a.place(slot: m.slot, row: m.row, col: m.col) == nil { check(false, "auto play makes legal moves") }
        moves += 1
    }
    print("     auto play: \(moves) moves, score \(a.score)")
    scores.append(a.score)
}
check(scores.sorted()[2] > 1000, "auto play gets a high score")
