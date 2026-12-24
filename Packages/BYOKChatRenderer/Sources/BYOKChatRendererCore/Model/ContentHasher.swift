import Foundation

/// Deterministic 64-bit FNV-1a hasher for stable layout cache keys and content hashes.
public struct ContentHasher: Sendable {
  private static let offsetBasis: UInt64 = 0xcbf2_9ce4_8422_2325
  private static let prime: UInt64 = 0x0000_0100_0000_01b3

  private var state: UInt64 = ContentHasher.offsetBasis

  public init() {}

  public mutating func combine(_ byte: UInt8) {
    state ^= UInt64(byte)
    state &*= Self.prime
  }

  public mutating func combine(_ bool: Bool) {
    combine(bool ? UInt8(1) : UInt8(0))
  }

  public mutating func combine(_ value: Int) {
    var v = UInt64(bitPattern: Int64(value))
    for _ in 0..<8 {
      combine(UInt8(truncatingIfNeeded: v))
      v >>= 8
    }
  }

  public mutating func combine(_ value: UInt64) {
    var v = value
    for _ in 0..<8 {
      combine(UInt8(truncatingIfNeeded: v))
      v >>= 8
    }
  }

  public mutating func combine(_ string: String) {
    combine(UInt8(0xFF))
    for byte in string.utf8 {
      combine(byte)
    }
    combine(UInt8(0x00))
  }

  public func finalize() -> UInt64 {
    state
  }
}
