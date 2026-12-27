import File_System
import IETF_RFC_8259
import MessagePack
import Testing

@Suite
struct `msgpack-test-suite Tests` {
    @Test
    func `the suite is read whole`() throws {
        let cases = try Self.cases()
        #expect(cases.count == 85)
        #expect(cases.reduce(0) { $0 + $1.encodings.count } == 233)
        #expect(Set(Self.differences.keys).isSubset(of: cases.map(\.name)))
    }

    @Test(arguments: try `msgpack-test-suite Tests`.cases())
    func `every encoding of a case reads as its value, or is listed as differing`(_ entry: Case) throws {
        var differs = false
        for encoding in entry.encodings {
            let value = try MessagePack.Value(decoding: encoding)
            switch entry.expected {
            case .value(let expected):
                guard value != expected else { continue }
                #expect(Self.number(value) != nil && Self.number(value) == Self.number(expected))
                differs = true

            case .timestamp(let expected):
                guard case .extension(let `extension`) = value else {
                    Issue.record("not an extension: \(value)")
                    continue
                }
                #expect(try MessagePack.Timestamp(`extension`) == expected)
            }
        }
        #expect(differs == (Self.differences[entry.name] != nil))
    }

    @Test(arguments: try `msgpack-test-suite Tests`.cases())
    func `a case is written as one of its encodings`(_ entry: Case) throws {
        let value: MessagePack.Value =
            switch entry.expected {
            case .value(let expected): expected
            case .timestamp(let expected): .extension(MessagePack.Extension(expected))
            }
        #expect(entry.encodings.contains(try value.bytes))
    }
}

extension `msgpack-test-suite Tests` {
    enum Expected: Sendable {
        case value(MessagePack.Value)

        case timestamp(MessagePack.Timestamp)
    }

    struct Case: Sendable, CustomTestStringConvertible {
        let name: String

        let expected: Expected

        let encodings: [[Byte]]

        var testDescription: String { name }
    }

    struct Malformed: Swift.Error {
        let name: String
    }

    static let asFloat = "also listed as float 32 or float 64: MessagePack keeps Integer and Float apart, so these read as floats of the same number, and the integer is written in an integer format"

    static let asFloat32 = "also listed as float 32: MessagePack.Value keeps float 32 and float 64 apart, so that each is written back in its own format"

    static let differences: [String: String] = [
        "20.number-positive.yaml 0": asFloat,
        "20.number-positive.yaml 1": asFloat,
        "20.number-positive.yaml 9": asFloat,
        "20.number-positive.yaml 10": asFloat,
        "21.number-negative.yaml 0": asFloat,
        "21.number-negative.yaml 1": asFloat,
        "21.number-negative.yaml 7": asFloat,
        "22.number-float.yaml 0": asFloat32,
        "22.number-float.yaml 1": asFloat32,
        "23.number-bignum.yaml 0": asFloat,
        "23.number-bignum.yaml 1": asFloat,
        "23.number-bignum.yaml 2": asFloat,
        "23.number-bignum.yaml 3": asFloat,
    ]

    static func cases() throws -> [Case] {
        let folder = #filePath.prefix(upTo: #filePath.lastIndex { $0 == "/" || $0 == "\\" } ?? #filePath.endIndex)
        let path = try File.Path(validating: folder + "/Fixtures/msgpack-test-suite/msgpack-test-suite.json")
        let json = try IETF.RFC.`8259`.Decode.parse(try File.System.Read.Full.bytes(at: path))
        guard let groups = json.object else { throw Malformed(name: "the file") }
        var cases: [Case] = []
        for (group, entries) in zip(groups.keys, groups.values) {
            guard let entries = entries.array else { throw Malformed(name: group) }
            for (index, entry) in entries.enumerated() {
                let name = "\(group) \(index)"
                guard
                    let object = entry.object,
                    let expected = try expected(object),
                    let listed = object["msgpack"]?.array
                else { throw Malformed(name: name) }
                let encodings = listed.compactMap { $0.string.flatMap(hex) }
                guard encodings.count == listed.count else { throw Malformed(name: name) }
                cases.append(Case(name: name, expected: expected, encodings: encodings))
            }
        }
        return cases
    }

    static func expected(_ object: IETF.RFC.`8259`.Object) throws -> Expected? {
        if let timestamp = object["timestamp"]?.array.map(Array.init) {
            guard
                timestamp.count == 2,
                let seconds = timestamp[0].number.flatMap({ Int64($0.description) }),
                let nanoseconds = timestamp[1].number.flatMap({ UInt32($0.description) })
            else { return nil }
            return .timestamp(try MessagePack.Timestamp(seconds: seconds, nanoseconds: nanoseconds))
        }
        if let bignum = object["bignum"]?.string {
            return integer(bignum).map { .value(.integer($0)) }
        }
        if let binary = object["binary"]?.string {
            return hex(binary).map { .value(.binary($0)) }
        }
        if let `extension` = object["ext"]?.array.map(Array.init) {
            guard
                `extension`.count == 2,
                let type = `extension`[0].number.flatMap({ Int8($0.description) }),
                let data = `extension`[1].string.flatMap(hex)
            else { return nil }
            return .value(.extension(MessagePack.Extension(type: type, data: data)))
        }
        for key in ["nil", "bool", "number", "string", "array", "map"] {
            if let json = object[key] {
                return value(json).map { .value($0) }
            }
        }
        return nil
    }

    static func value(_ json: IETF.RFC.`8259`.Value) -> MessagePack.Value? {
        switch json {
        case .null:
            return .nil

        case .bool(let boolean):
            return .boolean(boolean)

        case .number(let number):
            if number.isFloatingPoint { return .float64(number.double) }
            return integer(number.description).map { .integer($0) }

        case .string(let string):
            return .string(string)

        case .array(let array):
            let elements = array.compactMap(value)
            return elements.count == array.count ? .array(elements) : nil

        case .object(let object):
            let pairs = zip(object.keys, object.values).compactMap { key, json in
                value(json).map { MessagePack.Pair(.string(key), $0) }
            }
            return pairs.count == object.count ? .map(pairs) : nil
        }
    }

    static func integer(_ text: String) -> MessagePack.Integer? {
        if let signed = Int64(text) { return MessagePack.Integer(signed) }
        return UInt64(text).map { MessagePack.Integer($0) }
    }

    static func hex(_ text: String) -> [Byte]? {
        let parts = text.split(separator: "-")
        let bytes = parts.compactMap { UInt8($0, radix: 16) }
        return bytes.count == parts.count ? [Byte](bitPatterns: bytes) : nil
    }

    static func number(_ value: MessagePack.Value) -> Double? {
        switch value {
        case .integer(let integer): integer.signed.map(Double.init) ?? integer.unsigned.map(Double.init)
        case .float32(let float): Double(float)
        case .float64(let double): double
        default: nil
        }
    }
}
