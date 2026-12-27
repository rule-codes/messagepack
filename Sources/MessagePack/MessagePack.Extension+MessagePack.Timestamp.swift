import Byte

extension MessagePack.Extension {

    public init(_ timestamp: MessagePack.Timestamp) {
        var data: [Byte] = []
        if timestamp.seconds >= 0, timestamp.seconds >> 34 == 0 {
            let packed = UInt64(timestamp.nanoseconds) << 34 | UInt64(timestamp.seconds)
            if packed >> 32 == 0 {
                data.append(bigEndian: UInt32(truncatingIfNeeded: packed))
            } else {
                data.append(bigEndian: packed)
            }
        } else {
            data.append(bigEndian: timestamp.nanoseconds)
            data.append(bigEndian: timestamp.seconds)
        }
        self.init(type: MessagePack.Timestamp.type, data: data)
    }
}
