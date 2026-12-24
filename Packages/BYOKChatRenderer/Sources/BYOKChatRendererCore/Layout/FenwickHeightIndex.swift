import CoreGraphics
import Foundation

/// O(log N) Fenwick tree (Binary Indexed Tree) indexing block heights and y-offsets
/// for instant `UICollectionViewLayout` / `NSTableView` height lookups, incremental
/// streaming updates, and visible-range queries across 10,000+ blocks.
public struct FenwickHeightIndex: Sendable {
  private var heights: [CGFloat]
  private var tree: [CGFloat]  // 1-indexed Binary Indexed Tree of size count + 1

  public init(heights: [CGFloat] = []) {
    self.heights = []
    self.tree = [0]
    rebuild(with: heights)
  }

  public var count: Int {
    heights.count
  }

  public var isEmpty: Bool {
    heights.isEmpty
  }

  /// Total height of all indexed blocks in O(log N).
  public var totalHeight: CGFloat {
    prefixSum(count)
  }

  /// O(N) linear-time rebuild for initial load or structural batch changes.
  public mutating func rebuild(with newHeights: [CGFloat]) {
    let n = newHeights.count
    heights = newHeights.map { max(0, $0) }
    tree = Array(repeating: 0, count: n + 1)
    guard n > 0 else { return }

    for i in 1...n {
      tree[i] += heights[i - 1]
      let parent = i + (i & -i)
      if parent <= n {
        tree[parent] += tree[i]
      }
    }
  }

  /// O(1) height lookup for block at `index`.
  public func height(at index: Int) -> CGFloat {
    precondition(index >= 0 && index < heights.count, "Index out of bounds")
    return heights[index]
  }

  /// O(log N) vertical y-origin of block at `index` (sum of `heights[0..<index]`).
  public func offset(for index: Int) -> CGFloat {
    precondition(index >= 0 && index <= heights.count, "Index out of bounds")
    return prefixSum(index)
  }

  /// O(log N) single-block height update. Returns the applied height delta (`new - old`).
  @discardableResult
  public mutating func setHeight(_ newHeight: CGFloat, at index: Int) -> CGFloat {
    precondition(index >= 0 && index < heights.count, "Index out of bounds")
    let clamped = max(0, newHeight)
    let delta = clamped - heights[index]
    guard delta != 0 else { return 0 }

    heights[index] = clamped
    var i = index + 1
    let n = heights.count
    while i <= n {
      tree[i] += delta
      i += i & -i
    }
    return delta
  }

  /// O(log N) append of a new block height at the end of the index.
  public mutating func append(_ height: CGFloat) {
    let clamped = max(0, height)
    let index = heights.count
    heights.append(clamped)
    // Compute the Fenwick bucket sum for the new 1-based slot `n = index + 1`.
    let n = index + 1
    let span = n & -n
    var sum = clamped
    if span > 1 {
      // Sum the existing range `(n - span + 1)...(n - 1)` in O(log N).
      sum += prefixSum(n - 1) - prefixSum(n - span)
    }
    tree.append(sum)
  }

  /// O(log N) lookup of the block index containing vertical coordinate `y`.
  public func index(atY y: CGFloat) -> Int? {
    guard !heights.isEmpty else { return nil }
    if y <= 0 { return 0 }
    let total = totalHeight
    if y >= total { return heights.count - 1 }
    let pos = largestPrefixCount(atMost: y)
    return min(pos, heights.count - 1)
  }

  /// O(log N) query returning the contiguous index range of blocks intersecting `[minY, maxY)`.
  public func visibleRange(in minY: CGFloat, maxY: CGFloat) -> Range<Int> {
    let n = heights.count
    guard n > 0, maxY > minY, maxY > 0 else { return 0..<0 }

    let total = totalHeight
    if total <= 0 {
      return minY <= 0 ? 0..<n : 0..<0
    }

    let clampedMinY = max(0, minY)
    if clampedMinY >= total {
      return 0..<0
    }

    let start: Int
    if clampedMinY == 0 {
      start = 0
    } else {
      start = min(largestPrefixCount(atMost: clampedMinY), n - 1)
    }

    let clampedMaxY = min(maxY, total)
    let end: Int
    if clampedMaxY >= total {
      end = n
    } else {
      end = min(largestPrefixCount(strictlyLessThan: clampedMaxY) + 1, n)
    }

    guard start < end else { return 0..<0 }
    return start..<end
  }

  /// Computes the `contentOffset.y` adjustment required to keep the visible viewport
  /// anchored when a block above the viewport refines its measured height.
  public static func anchorOffsetDelta(
    updatedIndex: Int,
    heightDelta: CGFloat,
    firstVisibleIndex: Int
  ) -> CGFloat {
    guard heightDelta != 0, updatedIndex < firstVisibleIndex else { return 0 }
    return heightDelta
  }

  // MARK: - Private Fenwick Helpers

  private func prefixSum(_ count: Int) -> CGFloat {
    var sum: CGFloat = 0
    var i = count
    while i > 0 {
      sum += tree[i]
      i -= i & -i
    }
    return sum
  }

  /// Largest `pos` in `0...count` such that `prefixSum(pos) <= target`.
  private func largestPrefixCount(atMost target: CGFloat) -> Int {
    let n = heights.count
    var pos = 0
    var remaining = target
    var bit = Self.highestPowerOfTwo(atMost: n)
    while bit > 0 {
      let next = pos + bit
      if next <= n && tree[next] <= remaining {
        remaining -= tree[next]
        pos = next
      }
      bit >>= 1
    }
    return pos
  }

  /// Largest `pos` in `0...count` such that `prefixSum(pos) < target`.
  private func largestPrefixCount(strictlyLessThan target: CGFloat) -> Int {
    let n = heights.count
    var pos = 0
    var remaining = target
    var bit = Self.highestPowerOfTwo(atMost: n)
    while bit > 0 {
      let next = pos + bit
      if next <= n && tree[next] < remaining {
        remaining -= tree[next]
        pos = next
      }
      bit >>= 1
    }
    return pos
  }

  private static func highestPowerOfTwo(atMost n: Int) -> Int {
    guard n > 0 else { return 0 }
    return 1 << (Int.bitWidth - 1 - n.leadingZeroBitCount)
  }
}
