import Foundation
import Testing
@testable import MorseTree

@Suite("Morse Tree & Engine Tests")
struct MorseCodeTests {
    @Test("All 26 letters A-Z are present in the 4-level tree")
    func allLettersPresent() {
        let nodes = MorseTreeData.nodes(maxDepth: 4)
        let letters = Set(nodes.compactMap(\.character))
        let alphabet = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        #expect(letters == alphabet)
    }

    @Test("All 26 letters and 10 digits are present in the 5-level tree")
    func allLettersAndDigitsPresent() {
        let nodes = MorseTreeData.nodes(maxDepth: 5)
        let chars = Set(nodes.compactMap(\.character))
        let expected = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        #expect(chars == expected)
    }

    @Test("Classic ITU Morse codes decode accurately")
    func classicITUCodes() {
        #expect(MorseTreeData.character(for: [.dit]) == "E")
        #expect(MorseTreeData.character(for: [.dah]) == "T")
        #expect(MorseTreeData.character(for: [.dit, .dit, .dit]) == "S")
        #expect(MorseTreeData.character(for: [.dah, .dah, .dah]) == "O")
        #expect(MorseTreeData.character(for: [.dah, .dah, .dit, .dah]) == "Q")
        #expect(MorseTreeData.character(for: [.dit, .dah, .dah, .dah]) == "J")
        #expect(MorseTreeData.character(for: [.dit, .dit, .dit, .dit, .dit]) == "5")
        #expect(MorseTreeData.character(for: [.dah, .dah, .dah, .dah, .dah]) == "0")
    }

    @Test("Reachability narrows down the binary tree like Huffman coding")
    func treeNarrowing() {
        let nodes = MorseTreeData.nodes(maxDepth: 4)
        let fromRoot = nodes.filter { $0.character != nil && MorseTreeData.isReachable($0.path, from: []) }
        let afterDit = nodes.filter { $0.character != nil && MorseTreeData.isReachable($0.path, from: [.dit]) }
        let afterDitDah = nodes.filter { $0.character != nil && MorseTreeData.isReachable($0.path, from: [.dit, .dah]) }

        #expect(fromRoot.count == 26)
        #expect(afterDit.count == 13)
        // From A (.-): A, R (.-.), W (.--), L (.-..), P (.--.), J (.---) = 6 letters
        #expect(afterDitDah.count == 6)
        #expect(Set(afterDitDah.compactMap(\.character)) == Set("ARWLPJ"))
    }

    @Test("Short backspace steps up tree, then deletes phrase; reset clears all")
    @MainActor
    func backspaceAndResetBehavior() {
        let engine = MorseEngine()
        engine.isMuted = true

        // Tap E (.) and commit
        engine.emitTimedSymbol(.dit)
        #expect(engine.currentCharacter == "E")
        engine.commitCurrentLetterNow()
        #expect(engine.phraseString == "E")

        // Tap A (.-), then short backspace -> should step back to E (.) without touching phrase
        engine.emitTimedSymbol(.dit)
        engine.emitTimedSymbol(.dah)
        #expect(engine.currentCharacter == "A")

        engine.performShortBackspace()
        #expect(engine.currentCharacter == "E")
        #expect(engine.phraseString == "E")

        // Backspace back to root
        engine.performShortBackspace()
        #expect(engine.currentPath.isEmpty)
        #expect(engine.phraseString == "E")

        // Backspace at root deletes committed letter
        engine.performShortBackspace()
        #expect(engine.phraseString.isEmpty)

        // Commit two letters and reset
        engine.emitTimedSymbol(.dah)
        engine.commitCurrentLetterNow()
        engine.emitTimedSymbol(.dit)
        engine.commitCurrentLetterNow()
        #expect(engine.phraseString == "TE")

        engine.resetPhrase()
        #expect(engine.phraseString.isEmpty)
        #expect(engine.currentPath.isEmpty)
    }
}
