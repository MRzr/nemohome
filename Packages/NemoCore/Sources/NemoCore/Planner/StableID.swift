import Foundation

/// Deterministic UUIDs. Two devices that create "the next occurrence" of the same
/// task for the same day offline produce the same ID, so sync merges instead of duplicating.
public enum StableID {
    public static func occurrence(taskID: UUID, scheduledDate: LocalDate) -> UUID {
        make(from: "occ|\(taskID.uuidString)|\(scheduledDate)")
    }

    /// FNV-1a 128-bit hash formatted as an RFC 4122 version-8 (custom) UUID.
    static func make(from string: String) -> UUID {
        // Two independent 64-bit FNV-1a passes with different offsets.
        var h1: UInt64 = 0xcbf29ce484222325
        var h2: UInt64 = 0x84222325cbf29ce4
        let prime: UInt64 = 0x100000001b3
        for byte in string.utf8 {
            h1 = (h1 ^ UInt64(byte)) &* prime
            h2 = (h2 ^ UInt64(byte)) &* prime
            h2 = (h2 << 7) | (h2 >> 57)
        }
        var bytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<8 {
            bytes[i] = UInt8(truncatingIfNeeded: h1 >> (8 * UInt64(i)))
            bytes[8 + i] = UInt8(truncatingIfNeeded: h2 >> (8 * UInt64(i)))
        }
        bytes[6] = (bytes[6] & 0x0F) | 0x80 // version 8
        bytes[8] = (bytes[8] & 0x3F) | 0x80 // RFC 4122 variant
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}
