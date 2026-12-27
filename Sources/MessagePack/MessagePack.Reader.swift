public import Byte

extension MessagePack {

    public struct Reader: Sendable {

        public let bytes: [Byte]

        public private(set) var offset: Int

        public init(_ bytes: [Byte]) {
            self.bytes = bytes
            self.offset = 0
        }
    }
}

extension MessagePack.Reader {

    public var isAtEnd: Bool { offset == bytes.count }

    public mutating func next() throws(MessagePack.Error) -> MessagePack.Token? {
        let start = offset
        guard let lead = byte(at: start)?.bitPattern else { return nil }
        var cursor = start &+ 1
        let token: MessagePack.Token
        switch lead {
        case 0x00...0x7f:
            token = .unsigned(UInt64(lead))

        case 0x80...0x8f:
            token = .map(count: UInt32(lead & 0x0f))

        case 0x90...0x9f:
            token = .array(count: UInt32(lead & 0x0f))

        case 0xa0...0xbf:
            token = .string(try range(UInt64(lead & 0x1f), &cursor, start))

        case 0xc0:
            token = .nil

        case 0xc1:
            throw .unused(offset: start)

        case 0xc2:
            token = .boolean(false)

        case 0xc3:
            token = .boolean(true)

        case 0xc4...0xc6:
            let length = try integer(1 << (lead &- 0xc4), &cursor, start)
            token = .binary(try range(length, &cursor, start))

        case 0xc7...0xc9:
            let length = try integer(1 << (lead &- 0xc7), &cursor, start)
            let type = Int8(truncatingIfNeeded: try integer(1, &cursor, start))
            token = .extension(type: type, data: try range(length, &cursor, start))

        case 0xca:
            token = .float32(Float(bitPattern: UInt32(truncatingIfNeeded: try integer(4, &cursor, start))))

        case 0xcb:
            token = .float64(Double(bitPattern: try integer(8, &cursor, start)))

        case 0xcc...0xcf:
            token = .unsigned(try integer(1 << (lead &- 0xcc), &cursor, start))

        case 0xd0:
            token = .signed(Int64(Int8(truncatingIfNeeded: try integer(1, &cursor, start))))

        case 0xd1:
            token = .signed(Int64(Int16(truncatingIfNeeded: try integer(2, &cursor, start))))

        case 0xd2:
            token = .signed(Int64(Int32(truncatingIfNeeded: try integer(4, &cursor, start))))

        case 0xd3:
            token = .signed(Int64(bitPattern: try integer(8, &cursor, start)))

        case 0xd4...0xd8:
            let type = Int8(truncatingIfNeeded: try integer(1, &cursor, start))
            token = .extension(type: type, data: try range(1 << UInt64(lead &- 0xd4), &cursor, start))

        case 0xd9...0xdb:
            let length = try integer(1 << (lead &- 0xd9), &cursor, start)
            token = .string(try range(length, &cursor, start))

        case 0xdc, 0xdd:
            token = .array(count: UInt32(truncatingIfNeeded: try integer(lead == 0xdc ? 2 : 4, &cursor, start)))

        case 0xde, 0xdf:
            token = .map(count: UInt32(truncatingIfNeeded: try integer(lead == 0xde ? 2 : 4, &cursor, start)))

        default:
            token = .signed(Int64(Int8(bitPattern: lead)))
        }
        offset = cursor
        return token
    }

    public mutating func skip() throws(MessagePack.Error) {
        var pending: UInt64 = 1
        while pending > 0 {
            guard let token = try next() else { throw .truncated(offset: offset) }
            pending -= 1
            switch token {
            case .array(let count):
                pending = min(pending &+ UInt64(count), UInt64(bytes.count))

            case .map(let count):
                pending = min(pending &+ 2 * UInt64(count), UInt64(bytes.count))

            default:
                break
            }
        }
    }

    private func byte(at position: Int) -> Byte? {
        position < bytes.count ? bytes[position] : nil
    }

    private func integer(_ width: UInt8, _ cursor: inout Int, _ start: Int) throws(MessagePack.Error) -> UInt64 {
        var value: UInt64 = 0
        for _ in 0..<width {
            guard let byte = byte(at: cursor) else { throw .truncated(offset: start) }
            value = value << 8 | UInt64(byte.bitPattern)
            cursor &+= 1
        }
        return value
    }

    private func range(_ length: UInt64, _ cursor: inout Int, _ start: Int) throws(MessagePack.Error) -> Range<Int> {
        let lower = cursor
        let upper = lower &+ Int(clamping: length)
        guard lower <= upper, upper <= bytes.count else { throw .truncated(offset: start) }
        cursor = upper
        return lower..<upper
    }

    func slice(_ range: Range<Int>) -> ArraySlice<Byte> {
        bytes[range]
    }
}

extension MessagePack.Reader: Swift.Equatable {}
extension MessagePack.Reader: Swift.Hashable {}
