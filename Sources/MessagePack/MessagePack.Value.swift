public import Byte

extension MessagePack {

    public enum Value: Sendable {

        case `nil`

        case boolean(Bool)

        case integer(MessagePack.Integer)

        case float32(Float)

        case float64(Double)

        case string(String)

        case binary([Byte])

        case array([MessagePack.Value])

        case map([MessagePack.Pair])

        case `extension`(MessagePack.Extension)
    }
}

extension MessagePack.Value {

    static let depth = 512

    public init(decoding bytes: [Byte]) throws(Error) {
        var reader = MessagePack.Reader(bytes)
        try self.init(reading: &reader)
        guard reader.isAtEnd else { throw .trailing(offset: reader.offset) }
    }

    public init(reading reader: inout MessagePack.Reader) throws(Error) {
        var frames: [Frame] = []
        var budget = reader.bytes.count
        while true {
            let start = reader.offset
            let token: MessagePack.Token
            do throws(MessagePack.Error) {
                guard let next = try reader.next() else {
                    throw .truncated(offset: start)
                }
                token = next
            } catch {
                throw .read(error)
            }
            var value: Self
            switch token {
            case .nil:
                value = .nil

            case .boolean(let boolean):
                value = .boolean(boolean)

            case .signed(let signed):
                value = .integer(MessagePack.Integer(signed))

            case .unsigned(let unsigned):
                value = .integer(MessagePack.Integer(unsigned))

            case .float32(let float):
                value = .float32(float)

            case .float64(let double):
                value = .float64(double)

            case .string(let range):
                guard let string = String(validating: reader.slice(range).lazy.map(\.bitPattern), as: UTF8.self) else {
                    throw .utf8(offset: start)
                }
                value = .string(string)

            case .binary(let range):
                value = .binary(Array(reader.slice(range)))

            case .extension(let type, let range):
                value = .extension(MessagePack.Extension(type: type, data: Array(reader.slice(range))))

            case .array(let count):
                guard count > 0 else {
                    value = .array([])
                    break
                }
                guard frames.count < Self.depth else { throw .depth(offset: start) }
                frames.append(Frame(kind: .array, count: UInt64(count), budget: &budget))
                continue

            case .map(let count):
                guard count > 0 else {
                    value = .map([])
                    break
                }
                guard frames.count < Self.depth else { throw .depth(offset: start) }
                frames.append(Frame(kind: .map, count: 2 * UInt64(count), budget: &budget))
                continue
            }
            while var frame = frames.popLast() {
                frame.elements.append(value)
                guard frame.isComplete else {
                    frames.append(frame)
                    break
                }
                value = frame.value
            }
            if frames.isEmpty {
                self = value
                return
            }
        }
    }
}

extension MessagePack.Value {

    public var bytes: [Byte] {
        get throws(Error) {
            var bytes: [Byte] = []
            try write(into: &bytes)
            return bytes
        }
    }

    public func encode(into bytes: inout [Byte]) throws(Error) {
        let start = bytes.count
        do throws(Error) {
            try write(into: &bytes)
        } catch {
            bytes = Array(bytes.prefix(start))
            throw error
        }
    }

    private func write(into bytes: inout [Byte]) throws(Error) {
        switch self {
        case .nil:
            bytes.append(Byte(bitPattern: 0xc0))

        case .boolean(let boolean):
            bytes.append(Byte(bitPattern: boolean ? 0xc3 : 0xc2))

        case .integer(let integer):
            Self.write(integer, into: &bytes)

        case .float32(let float):
            Self.header(0xca, float.bitPattern, to: &bytes)

        case .float64(let double):
            Self.header(0xcb, double.bitPattern, to: &bytes)

        case .string(let string):
            try Self.write(string, into: &bytes)

        case .binary(let binary):
            try Self.write(binary, into: &bytes)

        case .array(let elements):
            try Self.write(elements, into: &bytes)

        case .map(let pairs):
            try Self.write(pairs, into: &bytes)

        case .extension(let `extension`):
            try Self.write(`extension`, into: &bytes)
        }
    }

    @inline(never)
    private static func write(_ string: String, into bytes: inout [Byte]) throws(Error) {
        let length = try length(string.utf8.count)
        switch length {
        case ...31:
            bytes.append(Byte(bitPattern: 0xa0 | UInt8(truncatingIfNeeded: length)))

        case ...0xff:
            header(0xd9, UInt8(truncatingIfNeeded: length), to: &bytes)

        case ...0xffff:
            header(0xda, UInt16(truncatingIfNeeded: length), to: &bytes)

        default:
            header(0xdb, length, to: &bytes)
        }
        bytes.append(contentsOf: string.utf8.lazy.map(Byte.init(bitPattern:)))
    }

    @inline(never)
    private static func write(_ binary: [Byte], into bytes: inout [Byte]) throws(Error) {
        sized(0xc4, 0xc5, 0xc6, try length(binary.count), to: &bytes)
        bytes.append(contentsOf: binary)
    }

    @inline(never)
    private static func write(_ elements: [Self], into bytes: inout [Byte]) throws(Error) {
        counted(0x90, 0xdc, 0xdd, try length(elements.count), to: &bytes)
        for element in elements {
            try element.write(into: &bytes)
        }
    }

    @inline(never)
    private static func write(_ pairs: [MessagePack.Pair], into bytes: inout [Byte]) throws(Error) {
        counted(0x80, 0xde, 0xdf, try length(pairs.count), to: &bytes)
        for pair in pairs {
            try pair.key.write(into: &bytes)
            try pair.value.write(into: &bytes)
        }
    }

    @inline(never)
    private static func write(_ extension: MessagePack.Extension, into bytes: inout [Byte]) throws(Error) {
        let length = try length(`extension`.data.count)
        switch length {
        case 1:
            bytes.append(Byte(bitPattern: 0xd4))

        case 2:
            bytes.append(Byte(bitPattern: 0xd5))

        case 4:
            bytes.append(Byte(bitPattern: 0xd6))

        case 8:
            bytes.append(Byte(bitPattern: 0xd7))

        case 16:
            bytes.append(Byte(bitPattern: 0xd8))

        default:
            sized(0xc7, 0xc8, 0xc9, length, to: &bytes)
        }
        bytes.append(Byte(bitPattern: UInt8(bitPattern: `extension`.type)))
        bytes.append(contentsOf: `extension`.data)
    }

    private static func write(_ integer: MessagePack.Integer, into bytes: inout [Byte]) {
        let magnitude = integer.magnitude
        if !integer.negative {
            switch magnitude {
            case ...0x7f:
                bytes.append(Byte(bitPattern: UInt8(truncatingIfNeeded: magnitude)))

            case ...0xff:
                header(0xcc, UInt8(truncatingIfNeeded: magnitude), to: &bytes)

            case ...0xffff:
                header(0xcd, UInt16(truncatingIfNeeded: magnitude), to: &bytes)

            case ...0xffff_ffff:
                header(0xce, UInt32(truncatingIfNeeded: magnitude), to: &bytes)

            default:
                header(0xcf, magnitude, to: &bytes)
            }
            return
        }
        let pattern = 0 &- magnitude
        switch magnitude {
        case ...32:
            bytes.append(Byte(bitPattern: UInt8(truncatingIfNeeded: pattern)))

        case ...0x80:
            header(0xd0, UInt8(truncatingIfNeeded: pattern), to: &bytes)

        case ...0x8000:
            header(0xd1, UInt16(truncatingIfNeeded: pattern), to: &bytes)

        case ...0x8000_0000:
            header(0xd2, UInt32(truncatingIfNeeded: pattern), to: &bytes)

        default:
            header(0xd3, pattern, to: &bytes)
        }
    }

    private static func length(_ count: Int) throws(Error) -> UInt32 {
        guard let length = UInt32(exactly: count) else { throw .length(count) }
        return length
    }

    private static func sized(
        _ small: UInt8,
        _ medium: UInt8,
        _ large: UInt8,
        _ length: UInt32,
        to bytes: inout [Byte]
    ) {
        if length <= 0xff {
            header(small, UInt8(truncatingIfNeeded: length), to: &bytes)
        } else {
            wide(medium, large, length, to: &bytes)
        }
    }

    private static func counted(
        _ fixed: UInt8,
        _ medium: UInt8,
        _ large: UInt8,
        _ count: UInt32,
        to bytes: inout [Byte]
    ) {
        if count <= 15 {
            bytes.append(Byte(bitPattern: fixed | UInt8(truncatingIfNeeded: count)))
        } else {
            wide(medium, large, count, to: &bytes)
        }
    }

    private static func wide(_ medium: UInt8, _ large: UInt8, _ length: UInt32, to bytes: inout [Byte]) {
        if length <= 0xffff {
            header(medium, UInt16(truncatingIfNeeded: length), to: &bytes)
        } else {
            header(large, length, to: &bytes)
        }
    }

    private static func header(_ format: UInt8, _ value: some FixedWidthInteger, to bytes: inout [Byte]) {
        bytes.append(Byte(bitPattern: format))
        bytes.append(bigEndian: value)
    }
}

extension MessagePack.Value: Equatable {

    public static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (.nil, .nil):
            true

        case (.boolean(let left), .boolean(let right)):
            left == right

        case (.integer(let left), .integer(let right)):
            left == right

        case (.float32(let left), .float32(let right)):
            left.bitPattern == right.bitPattern

        case (.float64(let left), .float64(let right)):
            left.bitPattern == right.bitPattern

        case (.string(let left), .string(let right)):
            left.utf8.elementsEqual(right.utf8)

        case (.binary(let left), .binary(let right)):
            left == right

        case (.array(let left), .array(let right)):
            left == right

        case (.map(let left), .map(let right)):
            left == right

        case (.extension(let left), .extension(let right)):
            left == right

        default:
            false
        }
    }
}

extension MessagePack.Value: ExpressibleByNilLiteral {

    public init(nilLiteral: ()) {
        self = .nil
    }
}

extension MessagePack.Value: ExpressibleByIntegerLiteral {

    public init(integerLiteral value: Int64) {
        self = .integer(MessagePack.Integer(value))
    }
}

extension MessagePack.Value: ExpressibleByFloatLiteral {

    public init(floatLiteral value: Double) {
        self = .float64(value)
    }
}

extension MessagePack.Value: ExpressibleByStringLiteral {

    public init(stringLiteral value: String) {
        self = .string(value)
    }
}

extension MessagePack.Value: ExpressibleByArrayLiteral {

    public init(arrayLiteral elements: MessagePack.Value...) {
        self = .array(elements)
    }
}

extension MessagePack.Value: ExpressibleByDictionaryLiteral {

    public init(dictionaryLiteral elements: (MessagePack.Value, MessagePack.Value)...) {
        self = .map(elements.map { MessagePack.Pair($0.0, $0.1) })
    }
}

extension MessagePack.Value: Swift.Hashable {}
