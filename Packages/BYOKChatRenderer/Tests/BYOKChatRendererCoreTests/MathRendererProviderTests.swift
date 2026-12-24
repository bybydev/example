import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

struct MathRendererProviderTests {
  private let provider = SwaTexMathRendererProvider()
  private let ink = TranscriptTheme.defaultLight.textPrimaryRGBA

  @Test func layoutsCommonLLMFormulasWithValidMetrics() {
    let formulas: [(String, MathDisplayStyle)] = [
      ("E = mc^2", .inline),
      (#"\frac{a}{b}"#, .inline),
      (#"\begin{align} a &= b + c \\ d &= e + f \end{align}"#, .display),
      (#"f(x) = \begin{cases} x^2 & x \ge 0 \\ -x & x < 0 \end{cases}"#, .display),
      (#"\begin{pmatrix} 1 & 0 \\ 0 & -1 \end{pmatrix}"#, .display),
      (#"\text{where } x \in \mathbb{R}^n"#, .display),
    ]

    for (latex, style) in formulas {
      let rendered = provider.layout(
        latex: latex,
        style: style,
        fontSize: 16,
        color: ink
      )
      #expect(rendered != nil, "Expected SwaTex to layout formula: \(latex)")
      if let rendered {
        #expect(rendered.width > 1)
        #expect(rendered.height > 1)
        #expect(rendered.ascent > 0)
      }
    }
  }

  @Test func malformedTeXFallsBackGracefullyWithoutCrashing() async {
    let malformed = #"\begin{align} \frac{1}{ \left( \unknownmacro{"#
    let rendered = provider.layout(
      latex: malformed,
      style: .display,
      fontSize: 18,
      color: ink
    )
    #expect(rendered == nil)

    // Ensure full block layout falls back to raw monospace text cleanly.
    let engine = TranscriptLayoutEngine(mathProvider: provider)
    let blocks = TranscriptFlattener.flatten([
      TranscriptInputMessage(
        id: "bad-math",
        role: .assistant,
        markdown: "$$\n\(malformed)\n$$"
      )
    ])
    #expect(blocks.count == 1)
    let snapshot = await engine.layoutBlock(
      blocks[0],
      containerWidth: 400,
      theme: .defaultLight
    )
    #expect(snapshot.totalHeight > 20)
    if case .displayMath(let data) = snapshot.payload {
      #expect(data.math == nil)
      #expect(data.fallbackFrame != nil)
    } else {
      Issue.record("Expected displayMath fallback payload")
    }
  }
}
