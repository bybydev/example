import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

struct FenwickHeightIndexTests {
  @Test func emptyIndexEdgeCases() {
    let index = FenwickHeightIndex()
    #expect(index.isEmpty)
    #expect(index.count == 0)
    #expect(index.totalHeight == 0)
    #expect(index.index(atY: 0) == nil)
    #expect(index.visibleRange(in: 0, maxY: 500) == 0..<0)
  }

  @Test func prefixSumsAndSingleDeltaUpdates() {
    var index = FenwickHeightIndex(heights: [40, 80, 120, 60, 100])
    #expect(index.count == 5)
    #expect(index.totalHeight == 400)
    #expect(index.offset(for: 0) == 0)
    #expect(index.offset(for: 1) == 40)
    #expect(index.offset(for: 2) == 120)
    #expect(index.offset(for: 3) == 240)
    #expect(index.offset(for: 4) == 300)
    #expect(index.offset(for: 5) == 400)

    let delta = index.setHeight(180, at: 1)
    #expect(delta == 100)
    #expect(index.height(at: 1) == 180)
    #expect(index.totalHeight == 500)
    #expect(index.offset(for: 2) == 220)
    #expect(index.offset(for: 4) == 400)

    let shrinkDelta = index.setHeight(20, at: 2)
    #expect(shrinkDelta == -100)
    #expect(index.totalHeight == 400)
    #expect(index.offset(for: 3) == 240)
  }

  @Test func zeroHeightAndAppendEdgeCases() {
    var index = FenwickHeightIndex(heights: [0, 50, 0, 50])
    #expect(index.totalHeight == 100)
    #expect(index.offset(for: 2) == 50)
    #expect(index.offset(for: 3) == 50)
    #expect(index.visibleRange(in: 0, maxY: 50) == 0..<2)

    index.append(75)
    #expect(index.count == 5)
    #expect(index.height(at: 4) == 75)
    #expect(index.offset(for: 4) == 100)
    #expect(index.totalHeight == 175)
  }

  @Test func visibleRangeBinarySearchAcrossTenThousandBlocks() {
    let count = 10_000
    let heights: [CGFloat] = (0..<count).map { CGFloat(30 + ($0 % 7) * 15) }
    var index = FenwickHeightIndex(heights: heights)

    // Verify prefix sums match naive accumulation at sampled points.
    var expectedOffset: CGFloat = 0
    for i in 0..<count {
      if i % 500 == 0 || i == count - 1 {
        #expect(abs(index.offset(for: i) - expectedOffset) < 0.001)
      }
      expectedOffset += heights[i]
    }
    #expect(abs(index.totalHeight - expectedOffset) < 0.001)

    // Verify visibleRange intersects the exact expected slice.
    let targetStart = 4_321
    let minY = index.offset(for: targetStart) + 1
    let maxY = index.offset(for: targetStart + 18) + 1
    let range = index.visibleRange(in: minY, maxY: maxY)
    #expect(range.lowerBound == targetStart)
    #expect(range.upperBound == targetStart + 19)

    // Verify incremental update shifts subsequent offsets and anchor adjustment math.
    let oldOffsetAfter = index.offset(for: targetStart + 10)
    let delta = index.setHeight(heights[targetStart - 5] + 42.5, at: targetStart - 5)
    #expect(abs(delta - 42.5) < 0.001)
    #expect(abs(index.offset(for: targetStart + 10) - (oldOffsetAfter + 42.5)) < 0.001)

    #expect(
      FenwickHeightIndex.anchorOffsetDelta(
        updatedIndex: targetStart - 5,
        heightDelta: delta,
        firstVisibleIndex: targetStart
      ) == delta
    )
    #expect(
      FenwickHeightIndex.anchorOffsetDelta(
        updatedIndex: targetStart + 2,
        heightDelta: delta,
        firstVisibleIndex: targetStart
      ) == 0
    )
  }
}
