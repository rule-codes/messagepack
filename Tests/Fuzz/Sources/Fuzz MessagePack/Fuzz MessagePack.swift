import Byte
import Fuzz_Support
import Memory_Peak_Test_Support
import MessagePack

/// Reads one value, within a fixed multiple of the input's size in memory. Skipping it ends where reading it ends,
/// and what was read is written and reads back as the same value.
@c(LLVMFuzzerTestOneInput)
public func fuzz(_ data: UnsafePointer<UInt8>?, _ size: Int) -> CInt {
    let bytes = unsafe input(data, size).map(Byte.init(bitPattern:))
    let start = MessagePack.Reader(bytes)

    var skipped = start
    var isSkipped = true
    do throws(MessagePack.Error) { try skipped.skip() } catch { isSkipped = false }

    var reader = start
    let value: MessagePack.Value
    do throws(MessagePack.Value.Error) {
        value = try Memory.Peak.within(Cardinal(UInt(16_384 + bytes.count * 256))) { () throws(MessagePack.Value.Error) in
            try MessagePack.Value(reading: &reader)
        }
    } catch .read {
        require(!isSkipped, "a value that is refused is skipped")
        return 0
    } catch {
        // Skipping looks neither at the text of a string nor at the depth.
        return 0
    }
    require(isSkipped && skipped.offset == reader.offset, "skipping a value ends elsewhere than reading it")

    if case .extension(let `extension`) = value { check(`extension`) }

    do throws(MessagePack.Value.Error) {
        let written = try value.bytes
        require(written.count <= reader.offset, "a value is written longer than it was read")
        let again = try MessagePack.Value(decoding: written)
        require(again == value, "a written value reads as another value")
        let rewritten = try again.bytes
        require(rewritten == written, "a value is written in two ways")
    } catch {
        fatalError("a value that was read is not written and read again: \(error)")
    }
    return 0
}

/// A timestamp that was read is written and reads back as the same timestamp.
private func check(_ extension: MessagePack.Extension) {
    let timestamp: MessagePack.Timestamp
    do throws(MessagePack.Timestamp.Error) {
        timestamp = try MessagePack.Timestamp(`extension`)
    } catch {
        return
    }
    do throws(MessagePack.Timestamp.Error) {
        let again = try MessagePack.Timestamp(MessagePack.Extension(timestamp))
        require(again == timestamp, "a written timestamp reads as another timestamp")
    } catch {
        fatalError("a written timestamp is refused: \(error)")
    }
}
