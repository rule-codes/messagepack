extension MessagePack.Value {

    struct Frame {

        let kind: Kind

        let count: UInt64

        var elements: [MessagePack.Value]

        init(kind: Kind, count: UInt64, budget: inout Int) {
            self.kind = kind
            self.count = count
            self.elements = []
            let capacity = min(Int(clamping: count), budget)
            budget &-= capacity
            self.elements.reserveCapacity(capacity)
        }
    }
}

extension MessagePack.Value.Frame {

    var isComplete: Bool { UInt64(elements.count) == count }

    var value: MessagePack.Value {
        switch kind {
        case .array:
            return .array(elements)

        case .map:
            var pairs: [MessagePack.Pair] = []
            pairs.reserveCapacity(elements.count / 2)
            var iterator = elements.makeIterator()
            while let key = iterator.next(), let value = iterator.next() {
                pairs.append(MessagePack.Pair(key, value))
            }
            return .map(pairs)
        }
    }
}
