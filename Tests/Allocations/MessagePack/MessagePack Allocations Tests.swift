#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import MessagePack
    import Testing

    extension Allocations {
        static let msgpack7: MessagePack.Value = MessagePack.Value.`nil`
        static let msgpack14: (MessagePack.Value, MessagePack.Value) = (Self.msgpack7, Self.msgpack7)

        @Test
        func `MessagePack.Value.init(dictionaryLiteral:) allocates 1`() {
            Self.record("MessagePack.Value.init(dictionaryLiteral:)", expected: 1) { Benchmark.consume(MessagePack.Value(dictionaryLiteral: Self.msgpack14)) }
        }
    }
#endif
