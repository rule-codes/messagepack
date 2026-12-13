extension MessagePack.Value {

    public enum Error: Swift::Error, Sendable, Hashable {

        case read(MessagePack.Error)

        case utf8(offset: Int)

        case depth(offset: Int)

        case trailing(offset: Int)
    }
}
