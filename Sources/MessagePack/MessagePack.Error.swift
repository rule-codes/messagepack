extension MessagePack {

    public enum Error: Swift::Error, Hashable {

        case truncated(offset: Int)

        case unused(offset: Int)
    }
}
