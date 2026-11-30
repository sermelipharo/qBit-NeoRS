import Foundation

/// A bencoded value read from an untrusted file. Parsing is bounded: the
/// nesting depth and the number of values are capped, so a crafted file can't
/// exhaust the stack or memory of the preview extension.
indirect enum Bencode: Sendable {
    case integer(Int64)
    case bytes(Data)
    case list([Self])
    /// Keys decoded as UTF-8 (lossily); `span` is the dictionary's own bytes,
    /// which the info hash is taken over.
    case dictionary([String: Self], span: Range<Int>)

    enum Failure: Error {
        case malformed
        case tooComplex
    }

    static let maxDepth = 64
    static let maxValues = 4_000_000

    static func parse(_ data: Data) throws(Failure) -> Self {
        var reader = Reader(bytes: [UInt8](data))
        let value = try reader.value(depth: 0)
        guard reader.index == reader.bytes.count else { throw .malformed }
        return value
    }

    subscript(key: String) -> Self? {
        if case .dictionary(let entries, _) = self { entries[key] } else { nil }
    }

    var integer: Int64? {
        if case .integer(let value) = self { value } else { nil }
    }

    var data: Data? {
        if case .bytes(let value) = self { value } else { nil }
    }

    /// The string as UTF-8, with invalid bytes replaced.
    var string: String? {
        // Lossy on purpose: a preview shows what it can.
        // swiftlint:disable:next optional_data_string_conversion
        data.map { String(decoding: $0, as: UTF8.self) }
    }

    var list: [Self]? {
        if case .list(let values) = self { values } else { nil }
    }

    var entries: [String: Self]? {
        if case .dictionary(let entries, _) = self { entries } else { nil }
    }

    var span: Range<Int>? {
        if case .dictionary(_, let span) = self { span } else { nil }
    }

    private struct Reader {
        let bytes: [UInt8]
        var index = 0
        var values = 0

        mutating func value(depth: Int) throws(Failure) -> Bencode {
            guard depth < Bencode.maxDepth else { throw .tooComplex }
            values += 1
            guard values <= Bencode.maxValues else { throw .tooComplex }
            guard let byte = peek() else { throw .malformed }
            switch byte {
            case UInt8(ascii: "i"):
                index += 1
                return .integer(try number(until: UInt8(ascii: "e")))
            case UInt8(ascii: "l"):
                index += 1
                var items: [Bencode] = []
                while peek() != UInt8(ascii: "e") {
                    items.append(try value(depth: depth + 1))
                }
                index += 1
                return .list(items)
            case UInt8(ascii: "d"):
                let start = index
                index += 1
                var entries: [String: Bencode] = [:]
                while peek() != UInt8(ascii: "e") {
                    // swiftlint:disable:next optional_data_string_conversion
                    let key = String(decoding: try string(), as: UTF8.self)
                    entries[key] = try value(depth: depth + 1)
                }
                index += 1
                return .dictionary(entries, span: start..<index)
            case UInt8(ascii: "0")...UInt8(ascii: "9"):
                return .bytes(Data(try string()))
            default:
                throw .malformed
            }
        }

        private func peek() -> UInt8? {
            index < bytes.count ? bytes[index] : nil
        }

        private mutating func string() throws(Failure) -> ArraySlice<UInt8> {
            let length = try number(until: UInt8(ascii: ":"))
            guard length >= 0, length <= bytes.count - index else { throw .malformed }
            let start = index
            index += Int(length)
            return bytes[start..<index]
        }

        /// Digits (with an optional minus sign) up to `terminator`, which is
        /// consumed.
        private mutating func number(until terminator: UInt8) throws(Failure) -> Int64 {
            var negative = false
            if peek() == UInt8(ascii: "-") {
                negative = true
                index += 1
            }
            var result: Int64 = 0
            var digits = 0
            while let byte = peek(), byte != terminator {
                guard (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) else { throw .malformed }
                let (shifted, overflowA) = result.multipliedReportingOverflow(by: 10)
                let (sum, overflowB) = shifted.addingReportingOverflow(Int64(byte - UInt8(ascii: "0")))
                guard !overflowA, !overflowB else { throw .malformed }
                result = sum
                digits += 1
                index += 1
            }
            guard digits > 0, peek() == terminator else { throw .malformed }
            index += 1
            return negative ? -result : result
        }
    }
}
