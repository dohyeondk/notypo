import Foundation
import SwiftUI

enum DiffSegment: Equatable {
    case unchanged(String)
    case deleted(String)
    case added(String)

    @concurrent
    static func preview(original: String, corrected: String) async -> AttributedString {
        attributedString(from: wordDiff(original: original, corrected: corrected))
    }

    static func wordDiff(original: String, corrected: String) -> [DiffSegment] {
        guard original != corrected else { return original.isEmpty ? [] : [.unchanged(original)] }

        let boundary = (/\b/).wordBoundaryKind(.default)
        let oldWords = original.split(separator: boundary)
        let newWords = corrected.split(separator: boundary)

        let limit = min(oldWords.count, newWords.count)
        var prefix = 0
        while prefix < limit && oldWords[prefix] == newWords[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < limit - prefix,
              oldWords[oldWords.count - suffix - 1] == newWords[newWords.count - suffix - 1] {
            suffix += 1
        }

        var segments: [DiffSegment] = []
        if prefix > 0 {
            segments.append(.unchanged(oldWords.prefix(prefix).joined()))
        }
        segments += changes(
            from: oldWords.dropFirst(prefix).dropLast(suffix).map(String.init),
            to: newWords.dropFirst(prefix).dropLast(suffix).map(String.init)
        )
        if suffix > 0 {
            segments.append(.unchanged(oldWords.suffix(suffix).joined()))
        }
        return segments
    }

    private static func changes(from oldWords: [String], to newWords: [String]) -> [DiffSegment] {
        let oldCount = oldWords.count
        let newCount = newWords.count
        if oldCount == 0 { return newWords.map(DiffSegment.added) }
        if newCount == 0 { return oldWords.map(DiffSegment.deleted) }

        let maxCells = 1_000_000
        guard oldCount + 1 <= maxCells / (newCount + 1) else {
            return [.deleted(oldWords.joined()), .added(newWords.joined())]
        }

        var lcs = [[Int]](repeating: [Int](repeating: 0, count: newCount + 1), count: oldCount + 1)
        for row in 1...oldCount {
            for col in 1...newCount {
                if oldWords[row - 1] == newWords[col - 1] {
                    lcs[row][col] = lcs[row - 1][col - 1] + 1
                } else {
                    lcs[row][col] = max(lcs[row - 1][col], lcs[row][col - 1])
                }
            }
        }

        var segments: [DiffSegment] = []
        var row = oldCount, col = newCount
        while row > 0 || col > 0 {
            if row > 0 && col > 0 && oldWords[row - 1] == newWords[col - 1] {
                segments.append(.unchanged(oldWords[row - 1]))
                row -= 1; col -= 1
            } else if col > 0 && (row == 0 || lcs[row][col - 1] >= lcs[row - 1][col]) {
                segments.append(.added(newWords[col - 1]))
                col -= 1
            } else {
                segments.append(.deleted(oldWords[row - 1]))
                row -= 1
            }
        }

        return segments.reversed()
    }

    static func attributedString(from segments: [DiffSegment]) -> AttributedString {
        var result = AttributedString()
        for segment in segments {
            switch segment {
            case .unchanged(let text):
                result.append(AttributedString(text))
            case .deleted(let text):
                var attr = AttributedString(text)
                attr.strikethroughStyle = .single
                attr.foregroundColor = .pink
                result.append(attr)
            case .added(let text):
                var attr = AttributedString(text)
                attr.foregroundColor = .mint
                result.append(attr)
            }
        }
        return result
    }
}
