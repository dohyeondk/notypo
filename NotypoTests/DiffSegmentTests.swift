import Foundation
import Testing
@testable import Notypo

struct DiffSegmentTests {

    @Test func identicalStrings() {
        let segments = DiffSegment.wordDiff(original: "hello world", corrected: "hello world")
        #expect(segments == [.unchanged("hello world")])
    }

    @Test func singleEditInLongSelection() {
        let words = Array(repeating: "same", count: 2_000)
        let context = words.joined(separator: " ")
        let segments = DiffSegment.wordDiff(
            original: "\(context) teh \(context)",
            corrected: "\(context) the \(context)"
        )
        #expect(segments == [.unchanged(context + " "), .deleted("teh"), .added("the"), .unchanged(" " + context)])
    }

    @Test func oversizedReplacementKeepsSharedEnds() {
        let before = Array(repeating: "old", count: 2_000).joined(separator: " ")
        let after = Array(repeating: "new", count: 2_000).joined(separator: " ")
        let segments = DiffSegment.wordDiff(original: "a \(before) b", corrected: "a \(after) b")
        #expect(segments == [.unchanged("a "), .deleted(before), .added(after), .unchanged(" b")])
    }

    @Test func singleTypoFix() {
        let segments = DiffSegment.wordDiff(original: "teh quick fox", corrected: "the quick fox")
        #expect(segments == [.deleted("teh"), .added("the"), .unchanged(" quick fox")])
    }

    @Test func deletedWord() {
        let segments = DiffSegment.wordDiff(original: "the very quick fox", corrected: "the quick fox")
        #expect(segments == [.unchanged("the "), .deleted("very"), .deleted(" "), .unchanged("quick fox")])
    }

    @Test func addedWord() {
        let segments = DiffSegment.wordDiff(original: "the fox", corrected: "the quick fox")
        #expect(segments == [.unchanged("the "), .added("quick"), .added(" "), .unchanged("fox")])
    }

    @Test func completelyDifferent() {
        let segments = DiffSegment.wordDiff(original: "hello", corrected: "goodbye")
        #expect(segments == [.deleted("hello"), .added("goodbye")])
    }

    @Test func emptyOriginal() {
        let segments = DiffSegment.wordDiff(original: "", corrected: "hello")
        #expect(segments == [.added("hello")])
    }

    @Test func emptyCorrected() {
        let segments = DiffSegment.wordDiff(original: "hello", corrected: "")
        #expect(segments == [.deleted("hello")])
    }

    @Test func bothEmpty() {
        let segments = DiffSegment.wordDiff(original: "", corrected: "")
        #expect(segments.isEmpty)
    }

    @Test func multipleTypos() {
        let segments = DiffSegment.wordDiff(
            original: "I hav a gret idea",
            corrected: "I have a great idea"
        )
        #expect(segments == [
            .unchanged("I "),
            .deleted("hav"),
            .added("have"),
            .unchanged(" "),
            .unchanged("a"),
            .unchanged(" "),
            .deleted("gret"),
            .added("great"),
            .unchanged(" idea")
        ])
    }

    @Test func punctuationChangePreservesLayout() {
        let segments = DiffSegment.wordDiff(original: "\tHi,  there!\r\n", corrected: "\tHi,  there?\r\n")
        #expect(segments == [.unchanged("\tHi,  there"), .deleted("!"), .added("?"), .unchanged("\r\n")])
        let preview = DiffSegment.attributedString(from: segments)
        #expect(String(preview.characters) == "\tHi,  there!?\r\n")
    }

    @Test func changedWhitespace() {
        let segments = DiffSegment.wordDiff(original: "one\ttwo", corrected: "one\ntwo")
        #expect(segments == [.unchanged("one"), .deleted("\t"), .added("\n"), .unchanged("two")])
    }

    @Test(arguments: [
        ("我喜欢", "猫", "狗", "。"),
        ("今日は", "雨", "雪", "です。"),
        ("ฉัน", "รั", "ทั", "กเธอ"),
        ("Hi ", "👩🏽‍🚀", "👩🏽‍🔬", "!")
    ])
    func localizedEdits(prefix: String, before: String, after: String, suffix: String) {
        let segments = DiffSegment.wordDiff(original: prefix + before + suffix, corrected: prefix + after + suffix)
        #expect(segments == [.unchanged(prefix), .deleted(before), .added(after), .unchanged(suffix)])
    }
}
