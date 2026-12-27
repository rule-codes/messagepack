import MessagePack
import Testing

enum `MessagePack.Timestamp Tests` {}

extension `MessagePack.Timestamp Tests` {
    static let formats: [(Int64, UInt32, [UInt8])] = [
        (0, 0, [0xd6, 0xff, 0x00, 0x00, 0x00, 0x00]),
        (4_294_967_295, 0, [0xd6, 0xff, 0xff, 0xff, 0xff, 0xff]),
        (4_294_967_296, 0, [0xd7, 0xff, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00]),
        (1, 1, [0xd7, 0xff, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x01]),
        (17_179_869_183, 999_999_999, [0xd7, 0xff, 0xee, 0x6b, 0x27, 0xfF, 0xff, 0xff, 0xff, 0xff]),
        (
            17_179_869_184, 0,
            [0xc7, 0x0c, 0xff, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x00]
        ),
        (
            -1, 500,
            [0xc7, 0x0c, 0xff, 0x00, 0x00, 0x01, 0xf4, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff]
        ),
    ]

    @Suite
    struct `Timestamp` {
        @Test(arguments: `MessagePack.Timestamp Tests`.formats)
        func `a timestamp is written as timestamp 32, 64 or 96, the smallest that holds it`(
            _ seconds: Int64,
            _ nanoseconds: UInt32,
            _ expected: [UInt8]
        ) throws {
            let timestamp = try MessagePack.Timestamp(seconds: seconds, nanoseconds: nanoseconds)
            let value = MessagePack.Value.extension(MessagePack.Extension(timestamp))
            #expect(try value.bytes.map(\.bitPattern) == expected)
            guard case .extension(let read) = try MessagePack.Value(decoding: [Byte](bitPatterns: expected)) else {
                Issue.record("not an extension")
                return
            }
            #expect(try MessagePack.Timestamp(read) == timestamp)
        }

        @Test
        func `an extension that is not a timestamp is refused`() throws {
            #expect(throws: MessagePack.Timestamp.Error.type(1)) {
                _ = try MessagePack.Timestamp(MessagePack.Extension(type: 1, data: [Byte](bitPatterns: [0, 0, 0, 0])))
            }
            #expect(throws: MessagePack.Timestamp.Error.length(5)) {
                _ = try MessagePack.Timestamp(MessagePack.Extension(type: -1, data: [Byte](bitPatterns: [0, 0, 0, 0, 0])))
            }
            #expect(throws: MessagePack.Timestamp.Error.nanoseconds(1_000_000_000)) {
                _ = try MessagePack.Timestamp(seconds: 0, nanoseconds: 1_000_000_000)
            }
            #expect(throws: MessagePack.Timestamp.Error.nanoseconds(1_073_741_823)) {
                _ = try MessagePack.Timestamp(
                    MessagePack.Extension(type: -1, data: [Byte](bitPatterns: [0xff, 0xff, 0xff, 0xfc, 0, 0, 0, 0]))
                )
            }
        }
    }
}
