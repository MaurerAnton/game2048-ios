// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Reads JSON objects from a streaming sequence of text chunks, supporting concatenated JSON
/// objects without delimiters, newline-separated objects, blank lines, and pushback (`unRead`).
public final class SequenceLineReader {
    private let chunks: [String]
    private var chunkIndex: Int = 0
    private var buffered: String = ""
    private var previousRead: String?
    public private(set) var posFromInput: Int = 0

    public init(sequence: [String]) {
        self.chunks = sequence
    }

    public init(text: String) {
        self.chunks = [text]
    }

    public var isEmpty: Bool {
        !hasMore
    }

    public var hasMore: Bool {
        if !buffered.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        while chunkIndex < chunks.count {
            let next = chunks[chunkIndex]
            if !next.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
            chunkIndex += 1
        }
        return false
    }

    public func readLine() -> String? {
        let line = nextLine()
        previousRead = line
        return line
    }

    /// Reads the next raw JSON object (possibly part of a concatenated stream) and returns
    /// the parsed JSON object (`[String: Any]` or `[Any]`), or `nil` if none remain.
    public func readNextJsonObject() -> Any? {
        guard let token = nextLine() else { return nil }
        guard let (jsonObj, consumedUTF16) = Self.extractLeadingJSON(from: token) else {
            return nil
        }
        let utf16 = token as NSString
        let consumed = min(consumedUTF16, utf16.length)
        let consumedString = utf16.substring(to: consumed)
        previousRead = consumedString

        if consumed < utf16.length {
            let remainder = utf16.substring(from: consumed)
            if !remainder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                buffered = remainder + "\n" + buffered
            }
        }
        return jsonObj
    }

    public func unRead() {
        if let prev = previousRead {
            buffered = prev + "\n" + buffered
            previousRead = nil
        }
    }

    private func nextLine() -> String? {
        var line = buffered
        buffered = ""

        if let (idx, sepLen) = Self.findLineBreak(in: line) {
            let ns = line as NSString
            buffered = ns.substring(from: idx + sepLen)
            let candidate = ns.substring(to: idx)
            if !candidate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            line = ""
        }

        while hasMore {
            let str: String
            if !buffered.isEmpty {
                str = buffered
                buffered = ""
            } else if chunkIndex < chunks.count {
                str = chunks[chunkIndex]
                chunkIndex += 1
                posFromInput += str.count
            } else {
                str = ""
            }

            if let (idx, sepLen) = Self.findLineBreak(in: str) {
                let ns = str as NSString
                buffered = ns.substring(from: idx + sepLen)
                line += ns.substring(to: idx)
                if !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return line.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                line = ""
            } else {
                line += str
            }
        }

        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && buffered.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return nil
        }
        return trimmed
    }

    private static func findLineBreak(in text: String) -> (Int, Int)? {
        let ns = text as NSString
        let len = ns.length
        var i = 0
        while i < len {
            let ch = ns.character(at: i)
            if ch == 13 { // \r
                if i + 1 < len && ns.character(at: i + 1) == 10 { // \r\n
                    return (i, 2)
                }
                return (i, 1)
            }
            if ch == 10 { // \n
                return (i, 1)
            }
            i += 1
        }
        return nil
    }

    /// Scans a `{...}` or `[...]` balanced JSON token from the start of `text` (after skipping leading whitespace)
    /// and parses it via JSONSerialization.
    internal static func extractLeadingJSON(from text: String) -> (Any, Int)? {
        let ns = text as NSString
        let len = ns.length
        var start = 0
        while start < len {
            let ch = ns.character(at: start)
            if ch != 32 && ch != 9 && ch != 10 && ch != 13 { break }
            start += 1
        }
        guard start < len else { return nil }
        let open = ns.character(at: start)
        guard open == 123 || open == 91 else { return nil } // '{' or '['

        var depth = 0
        var inString = false
        var escape = false
        var i = start
        var end = -1

        while i < len {
            let ch = ns.character(at: i)
            if inString {
                if escape {
                    escape = false
                } else if ch == 92 { // '\\'
                    escape = true
                } else if ch == 34 { // '"'
                    inString = false
                }
            } else {
                if ch == 34 {
                    inString = true
                } else if ch == 123 || ch == 91 { // '{' or '['
                    depth += 1
                } else if ch == 125 || ch == 93 { // '}' or ']'
                    depth -= 1
                    if depth == 0 {
                        end = i + 1
                        break
                    }
                }
            }
            i += 1
        }

        guard end > start else { return nil }
        let slice = ns.substring(with: NSRange(location: start, length: end - start))
        guard let data = slice.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        return (obj, end)
    }
}
