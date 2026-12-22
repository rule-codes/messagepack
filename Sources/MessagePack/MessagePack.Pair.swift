extension MessagePack {

    public struct Pair: Sendable, Equatable {

        public var key: MessagePack.Value

        public var value: MessagePack.Value

        public init(_ key: MessagePack.Value, _ value: MessagePack.Value) {
            self.key = key
            self.value = value
        }
    }
}

extension MessagePack.Pair: Swift.Hashable {}
