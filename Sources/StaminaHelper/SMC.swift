import Foundation
import IOKit
import Darwin

/// Minimal AppleSMC client (read/write byte keys, float fan keys).
/// Ported from the macfan-rs AppleSMC layer; key_info.size can be 0 for
/// write-only-ish keys like CH0B, so callers may pass an explicit size.
final class SMCClient {
    private var connection: io_connect_t = 0
    private var cache: [UInt32: (size: Int, type: String)] = [:]

    init?() {
        guard let matching = IOServiceMatching("AppleSMC") else { return nil }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else { return nil }
        var conn: io_connect_t = 0
        let kr = IOServiceOpen(service, mach_task_self_, 0, &conn)
        IOObjectRelease(service)
        guard kr == KERN_SUCCESS else { return nil }
        connection = conn
    }

    deinit {
        if connection != 0 { IOServiceClose(connection) }
    }

    // MARK: - Key helpers

    private static func keyCode(_ key: String) -> UInt32? {
        var s = key
        if s.count < 4 { s += String(repeating: " ", count: 4 - s.count) }
        guard s.count == 4 else { return nil }
        let b = Array(s.utf8)
        guard b.count == 4 else { return nil }
        return (UInt32(b[0]) << 24) | (UInt32(b[1]) << 16) | (UInt32(b[2]) << 8) | UInt32(b[3])
    }

    private static func fourChar(_ code: UInt32) -> String {
        let bytes = [UInt8((code >> 24) & 0xff), UInt8((code >> 16) & 0xff), UInt8((code >> 8) & 0xff), UInt8(code & 0xff)]
        return String(bytes: bytes, encoding: .ascii) ?? ""
    }

    private static func readUInt32(_ buffer: [UInt8], offset: Int) -> UInt32 {
        var v: UInt32 = 0
        for i in 0..<4 { v |= UInt32(buffer[offset + i]) << UInt32(8 * i) }
        return v
    }

    private static func writeUInt32(_ buffer: inout [UInt8], offset: Int, value: UInt32) {
        for i in 0..<4 { buffer[offset + i] = UInt8((value >> UInt32(8 * i)) & 0xff) }
    }

    // MARK: - SMC calls

    private func callRaw(_ input: [UInt8]) -> (output: [UInt8], result: UInt8, status: UInt8)? {
        var output = [UInt8](repeating: 0, count: 80)
        var outSize = 80
        let kr = input.withUnsafeBytes { inPtr in
            output.withUnsafeMutableBytes { outPtr in
                IOConnectCallStructMethod(connection, 2, inPtr.baseAddress, 80, outPtr.baseAddress, &outSize)
            }
        }
        guard kr == KERN_SUCCESS else { return nil }
        return (output, output[40], output[41])
    }

    private func call(_ input: [UInt8]) -> [UInt8]? {
        return callRaw(input)?.output
    }

    /// Diagnostics: result/status + bytes for a read, without changing normal read behavior.
    func debugReadResult(_ key: String, explicitSize: Int?) -> (result: UInt8, status: UInt8, bytes: [UInt8])? {
        guard let code = SMCClient.keyCode(key) else { return nil }
        let info = keyInfo(key) ?? (size: 0, type: "")
        let size = explicitSize ?? info.size
        guard size > 0, size <= 32 else { return nil }
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 0, value: code)
        SMCClient.writeUInt32(&input, offset: 28, value: UInt32(size))
        input[42] = 5
        guard let raw = callRaw(input) else { return nil }
        return (raw.result, raw.status, Array(raw.output[48..<(48 + size)]))
    }

    /// Diagnostics: result/status for a write.
    func debugWriteResult(_ key: String, bytes: [UInt8], explicitSize: Int?) -> (result: UInt8, status: UInt8)? {
        guard let code = SMCClient.keyCode(key) else { return nil }
        let info = keyInfo(key) ?? (size: 0, type: "")
        let size = explicitSize ?? (info.size > 0 ? info.size : bytes.count)
        guard size > 0, size <= 32, bytes.count == size else { return nil }
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 0, value: code)
        SMCClient.writeUInt32(&input, offset: 28, value: UInt32(size))
        input[42] = 6
        for i in 0..<size { input[48 + i] = bytes[i] }
        guard let raw = callRaw(input) else { return nil }
        return (raw.result, raw.status)
    }

    /// Diagnostics: SMC key count (#KEY, big-endian UInt32).
    func keyCount() -> Int? {
        guard let value = debugReadResult("#KEY", explicitSize: 4), value.result == 0 else { return nil }
        var count: UInt32 = 0
        for b in value.bytes { count = (count << 8) | UInt32(b) }
        return Int(count)
    }

    /// Diagnostics: enumerate the SMC key table by index.
    func keyAtIndex(_ index: Int) -> (key: String, result: UInt8, status: UInt8)? {
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 44, value: UInt32(index))
        input[42] = 8
        guard let raw = callRaw(input) else { return nil }
        return (SMCClient.fourChar(SMCClient.readUInt32(raw.output, offset: 0)), raw.result, raw.status)
    }

    /// Diagnostics: result/status for keyInfo.
    func debugKeyInfo(_ key: String) -> (result: UInt8, status: UInt8)? {
        guard let code = SMCClient.keyCode(key) else { return nil }
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 0, value: code)
        input[42] = 9
        guard let raw = callRaw(input) else { return nil }
        return (raw.result, raw.status)
    }

    func keyInfo(_ key: String) -> (size: Int, type: String)? {
        guard let code = SMCClient.keyCode(key) else { return nil }
        if let cached = cache[code] { return cached }
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 0, value: code)
        input[42] = 9
        guard let out = call(input) else { return nil }
        let info = (Int(SMCClient.readUInt32(out, offset: 28)), SMCClient.fourChar(SMCClient.readUInt32(out, offset: 32)))
        cache[code] = info
        return info
    }

    func read(_ key: String, explicitSize: Int? = nil) -> (size: Int, type: String, bytes: [UInt8])? {
        guard let code = SMCClient.keyCode(key) else { return nil }
        let info = keyInfo(key) ?? (size: 0, type: "")
        let size = explicitSize ?? info.size
        guard size > 0, size <= 32 else { return nil }
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 0, value: code)
        SMCClient.writeUInt32(&input, offset: 28, value: UInt32(size))
        input[42] = 5
        guard let raw = callRaw(input), raw.result == 0 else { return nil }
        let bytes = Array(raw.output[48..<(48 + size)])
        return (size, info.type, bytes)
    }

    func write(_ key: String, bytes: [UInt8], explicitSize: Int? = nil) -> Bool {
        guard let code = SMCClient.keyCode(key) else { return false }
        let info = keyInfo(key) ?? (size: 0, type: "")
        let size = explicitSize ?? (info.size > 0 ? info.size : bytes.count)
        guard size > 0, size <= 32, bytes.count == size else { return false }
        var input = [UInt8](repeating: 0, count: 80)
        SMCClient.writeUInt32(&input, offset: 0, value: code)
        SMCClient.writeUInt32(&input, offset: 28, value: UInt32(size))
        input[42] = 6
        for i in 0..<size { input[48 + i] = bytes[i] }
        guard let raw = callRaw(input) else { return false }
        return raw.result == 0
    }

    /// True only when SMC key-info succeeds (SMC result 0); missing battery keys often return 132.
    func hasKey(_ key: String) -> Bool {
        return debugKeyInfo(key)?.result == 0
    }

    func readByte(_ key: String, explicitSize: Int? = nil) -> UInt8? {
        guard let value = read(key, explicitSize: explicitSize), !value.bytes.isEmpty else { return nil }
        return value.bytes[0]
    }

    func writeByte(_ key: String, value: UInt8, explicitSize: Int? = nil) -> Bool {
        write(key, bytes: [value], explicitSize: explicitSize)
    }

    func readFanNumber(_ key: String) -> Double? {
        guard let info = keyInfo(key), let value = read(key, explicitSize: info.size) else { return nil }
        let type = info.type.trimmingCharacters(in: .whitespaces)
        let b = value.bytes
        switch (type, b.count) {
        case ("flt", 4):
            let bits = UInt32(b[0]) | (UInt32(b[1]) << 8) | (UInt32(b[2]) << 16) | (UInt32(b[3]) << 24)
            return Double(Float(bitPattern: bits))
        case ("fpe2", 2):
            return Double((UInt16(b[0]) << 8) | UInt16(b[1])) / 4.0
        case ("ui16", 2):
            return Double((UInt16(b[0]) << 8) | UInt16(b[1]))
        case ("ui8", 1):
            return Double(b[0])
        default:
            return nil
        }
    }
}
