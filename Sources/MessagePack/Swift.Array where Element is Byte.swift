import Byte

extension Swift.Array where Element == Byte {

    @inline(never)
    mutating func append(bigEndian value: some FixedWidthInteger) {
        var rest = value.byteSwapped
        for _ in stride(from: 0, to: value.bitWidth, by: 8) {
            append(Byte(bitPattern: UInt8(truncatingIfNeeded: rest)))
            rest >>= 8
        }
    }
}
