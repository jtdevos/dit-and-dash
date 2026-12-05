import Foundation

/// A single Morse code signal: left branch (.dit) or right branch (.dah).
public enum MorseSymbol: String, Codable, Sendable, Hashable, CaseIterable {
    case dit = "."
    case dah = "-"

    public var displayGlyph: String {
        switch self {
        case .dit: return "·"
        case .dah: return "—"
        }
    }

    public var spokenName: String {
        switch self {
        case .dit: return "dit"
        case .dah: return "dah"
        }
    }

    /// Standard Morse timing units (dit = 1, dah = 3).
    public var units: Double {
        switch self {
        case .dit: return 1.0
        case .dah: return 3.0
        }
    }
}

/// A node in the ITU Morse code binary tree.
/// Left child = dit (.), Right child = dah (-).
public struct MorseNode: Identifiable, Hashable, Sendable {
    public let path: [MorseSymbol]
    public let character: Character?
    /// Normalized horizontal position in [0, 1] for clean tree layout.
    public let normalizedX: Double
    /// Depth in the tree (0 = root, 1..4 = letters, 5 = digits).
    public let depth: Int

    public var id: String {
        path.isEmpty ? "ROOT" : path.map(\.rawValue).joined()
    }

    public var codeString: String {
        path.map(\.displayGlyph).joined(separator: " ")
    }

    public var rawCode: String {
        path.map(\.rawValue).joined()
    }

    public var parentID: String? {
        guard !path.isEmpty else { return nil }
        let parentPath = Array(path.dropLast())
        return parentPath.isEmpty ? "ROOT" : parentPath.map(\.rawValue).joined()
    }

    public var lastSymbol: MorseSymbol? {
        path.last
    }

    public var isDigit: Bool {
        character?.isNumber == true
    }
}

/// A committed token in the user's phrase tape.
public struct PhraseToken: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let character: Character
    public let code: [MorseSymbol]

    public init(id: UUID = UUID(), character: Character, code: [MorseSymbol]) {
        self.id = id
        self.character = character
        self.code = code
    }

    public var isSpace: Bool {
        character == " "
    }

    public var codeGlyphs: String {
        code.map(\.displayGlyph).joined()
    }
}

/// Static ITU Morse Code binary tree and lookup utilities.
public enum MorseTreeData {
    /// Complete ITU Morse table for A-Z and 0-9.
    public static let codeToChar: [String: Character] = [
        // Level 1
        ".": "E",
        "-": "T",
        // Level 2
        "..": "I",
        ".-": "A",
        "-.": "N",
        "--": "M",
        // Level 3
        "...": "S",
        "..-": "U",
        ".-.": "R",
        ".--": "W",
        "-..": "D",
        "-.-": "K",
        "--.": "G",
        "---": "O",
        // Level 4
        "....": "H",
        "...-": "V",
        "..-.": "F",
        ".-..": "L",
        ".--.": "P",
        ".---": "J",
        "-...": "B",
        "-..-": "X",
        "-.-.": "C",
        "-.--": "Y",
        "--..": "Z",
        "--.-": "Q",
        // Level 5 (Digits)
        ".....": "5",
        "....-": "4",
        "...--": "3",
        "..---": "2",
        ".----": "1",
        "-....": "6",
        "--...": "7",
        "---..": "8",
        "----.": "9",
        "-----": "0"
    ]

    public static let charToCode: [Character: [MorseSymbol]] = {
        var result: [Character: [MorseSymbol]] = [:]
        for (raw, ch) in codeToChar {
            result[ch] = raw.compactMap { $0 == "." ? .dit : ($0 == "-" ? .dah : nil) }
        }
        return result
    }()

    /// Builds all nodes up to `maxDepth` (4 for A-Z, 5 for A-Z + 0-9).
    /// Only includes nodes that are either valid characters or ancestors of valid characters.
    public static func nodes(maxDepth: Int) -> [MorseNode] {
        // Compute valid prefixes so we keep structural nodes needed to reach digits (e.g. "..--", "---.", "----")
        // while skipping truly dead leaves at depth 4 when digits are off.
        var validPrefixes = Set<String>([""])
        for raw in codeToChar.keys where raw.count <= maxDepth {
            for len in 1...raw.count {
                validPrefixes.insert(String(raw.prefix(len)))
            }
        }

        var result: [MorseNode] = []

        func build(path: [MorseSymbol], minX: Double, maxX: Double) {
            let raw = path.map(\.rawValue).joined()
            guard validPrefixes.contains(raw) else { return }

            let midX = (minX + maxX) / 2.0
            let node = MorseNode(
                path: path,
                character: codeToChar[raw],
                normalizedX: midX,
                depth: path.count
            )
            result.append(node)

            guard path.count < maxDepth else { return }
            build(path: path + [.dit], minX: minX, maxX: midX)
            build(path: path + [.dah], minX: midX, maxX: maxX)
        }

        build(path: [], minX: 0.0, maxX: 1.0)
        return result
    }

    public static func character(for path: [MorseSymbol]) -> Character? {
        guard !path.isEmpty else { return nil }
        return codeToChar[path.map(\.rawValue).joined()]
    }

    public static func path(for character: Character) -> [MorseSymbol]? {
        charToCode[Character(character.uppercased())]
    }

    /// Returns whether `candidate` is in the subtree rooted at `prefix` (inclusive).
    public static func isReachable(_ candidate: [MorseSymbol], from prefix: [MorseSymbol]) -> Bool {
        guard candidate.count >= prefix.count else { return false }
        for i in 0..<prefix.count {
            if candidate[i] != prefix[i] { return false }
        }
        return true
    }

    /// Returns whether `candidate` lies on the exact active path from root to `current`.
    public static func isOnActivePath(_ candidate: [MorseSymbol], current: [MorseSymbol]) -> Bool {
        guard candidate.count <= current.count else { return false }
        for i in 0..<candidate.count {
            if candidate[i] != current[i] { return false }
        }
        return true
    }

    /// Playful practice words for optional warm-up mode.
    public static let practiceWords: [String] = [
        "SOS", "HI", "OWL", "CAT", "BEE", "ZAP", "MORSE",
        "SPARK", "HELLO", "JAZZ", "TACO", "ECHO", "BOOP",
        "RADIO", "PIZZA", "FOX", "WAVE", "KITE", "PLUM", "SYNC"
    ]

    /// Little dry-humored easter-egg whispers when specific phrases are tapped.
    public static func whisper(for phrase: String) -> String? {
        let trimmed = phrase.trimmingCharacters(in: .whitespaces).uppercased()
        switch trimmed {
        case "SOS":
            return "Distress signal received. Sending virtual lifeboat."
        case "HI", "HELLO", "HEY":
            return "Hello from the other end of the wire!"
        case "CQ":
            return "Calling any station — ham radio pro detected."
        case "MORSE":
            return "Samuel would be proud."
        case "BEEP", "BOOP":
            return "Boop right back at you."
        case "CAT", "MEOW":
            return "A telegraph cat walks across the key."
        case "OWL":
            return "Hoo-dit-dah!"
        case "COFFEE", "TEA":
            return "Fuel for the telegraph operator."
        case "42":
            return "Answer to life, the universe, and dots & dashes."
        default:
            return nil
        }
    }
}
