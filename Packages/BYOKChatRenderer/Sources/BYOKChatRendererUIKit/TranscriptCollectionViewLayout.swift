#if canImport(UIKit)
import BYOKChatRendererCore
import UIKit

/// Custom `UICollectionViewLayout` backed directly by `FenwickHeightIndex`.
///
/// - `shouldInvalidateLayout(forBoundsChange:)` returns `false` during vertical scroll.
/// - `layoutAttributesForElements(in:)` resolves the exact visible slice in O(log N)
///   with zero Auto Layout or self-sizing passes on the main thread.
@MainActor
public final class TranscriptCollectionViewLayout: UICollectionViewLayout {
  public var heightIndex = FenwickHeightIndex()
  public var contentTopPadding: CGFloat = 8
  public var contentBottomPadding: CGFloat = 12
  private var lastLayoutWidth: CGFloat = 0

  public override func prepare() {
    super.prepare()
    if let collectionView {
      lastLayoutWidth = collectionView.bounds.width
    }
  }

  public override var collectionViewContentSize: CGSize {
    let width = collectionView?.bounds.width ?? lastLayoutWidth
    let height = heightIndex.isEmpty
      ? 0
      : contentTopPadding + heightIndex.totalHeight + contentBottomPadding
    return CGSize(width: max(width, 0), height: max(height, 0))
  }

  public override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
    abs(newBounds.width - lastLayoutWidth) > 0.5
  }

  public override func layoutAttributesForElements(
    in rect: CGRect
  ) -> [UICollectionViewLayoutAttributes]? {
    guard !heightIndex.isEmpty else { return [] }
    let width = collectionView?.bounds.width ?? lastLayoutWidth
    guard width > 0 else { return [] }

    let minY = rect.minY - contentTopPadding
    let maxY = rect.maxY - contentTopPadding
    let range = heightIndex.visibleRange(in: minY, maxY: maxY)
    guard !range.isEmpty else { return [] }

    var attributes: [UICollectionViewLayoutAttributes] = []
    attributes.reserveCapacity(range.count)

    var yCursor = contentTopPadding + heightIndex.offset(for: range.lowerBound)
    for item in range {
      let itemHeight = heightIndex.height(at: item)
      let attr = UICollectionViewLayoutAttributes(
        forCellWith: IndexPath(item: item, section: 0)
      )
      attr.frame = CGRect(x: 0, y: yCursor, width: width, height: itemHeight)
      attributes.append(attr)
      yCursor += itemHeight
    }

    return attributes
  }

  public override func layoutAttributesForItem(
    at indexPath: IndexPath
  ) -> UICollectionViewLayoutAttributes? {
    guard indexPath.section == 0,
      indexPath.item >= 0,
      indexPath.item < heightIndex.count
    else {
      return nil
    }
    let width = collectionView?.bounds.width ?? lastLayoutWidth
    let attr = UICollectionViewLayoutAttributes(forCellWith: indexPath)
    attr.frame = CGRect(
      x: 0,
      y: contentTopPadding + heightIndex.offset(for: indexPath.item),
      width: width,
      height: heightIndex.height(at: indexPath.item)
    )
    return attr
  }
}
#endif
