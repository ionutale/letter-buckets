import Foundation

/// The seeded randomness behind every puzzle, mirrored from
/// `src/lib/game/puzzle.ts` so a word hides the same letters and shuffles its
/// tray identically on iOS and on the web.
enum Random {
    /// FNV-1a over the string's UTF-16 code units, matching JavaScript's
    /// `charCodeAt`-based `hashString`.
    static func fnv1a32(_ input: String) -> UInt32 {
        var hash: UInt32 = 2_166_136_261
        for unit in input.utf16 {
            hash ^= UInt32(unit)
            hash = hash &* 16_777_619
        }
        return hash
    }

    /// `mulberry32`, including its wrapping 32-bit arithmetic and logical
    /// shifts. `next()` returns exactly what the JavaScript generator returns
    /// before its division by 2³².
    struct Mulberry32 {
        private var state: UInt32

        init(seed: UInt32) {
            state = seed
        }

        mutating func next() -> UInt32 {
            state = state &+ 0x6d2b79f5
            var value = (state ^ (state >> 15)) &* (state | 1)
            value = (value &+ ((value ^ (value >> 7)) &* (61 | value))) ^ value
            return value ^ (value >> 14)
        }

        /// A number in `0..<1`, the same value the web `random()` returns.
        mutating func double() -> Double {
            Double(next()) / 4_294_967_296
        }

        /// Seeded Fisher–Yates, drawing exactly as many values as the web
        /// `shuffle` does so later draws stay in step.
        mutating func shuffle<Element>(_ items: [Element]) -> [Element] {
            var copy = items
            guard copy.count > 1 else { return copy }

            for index in stride(from: copy.count - 1, through: 1, by: -1) {
                let other = Int(double() * Double(index + 1))
                copy.swapAt(index, other)
            }
            return copy
        }
    }
}
