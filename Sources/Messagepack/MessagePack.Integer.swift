extension MessagePack {

    public struct Integer: Sendable, Hashable {

        let magnitude: UInt64

        let negative: Bool
    }
}

extension MessagePack.Integer {

    public init(_ value: Int64) {
        self.magnitude = value.magnitude
        self.negative = value < 0
    }

    public init(_ value: UInt64) {
        self.magnitude = value
        self.negative = false
    }

    public var signed: Int64? {
        negative ? Int64(bitPattern: 0 &- magnitude) : Int64(exactly: magnitude)
    }

    public var unsigned: UInt64? {
        negative ? nil : magnitude
    }
}

extension MessagePack.Integer: ExpressibleByIntegerLiteral {

    public init(integerLiteral value: Int64) {
        self.init(value)
    }
}

extension MessagePack.Integer: CustomStringConvertible {

    public var description: String {
        negative ? "-\(magnitude)" : "\(magnitude)"
    }
}
