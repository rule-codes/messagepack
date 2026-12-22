extension MessagePack.Timestamp {

    public enum Error: Swift::Error, Hashable {

        case type(Int8)

        case length(Int)

        case nanoseconds(UInt32)
    }
}
