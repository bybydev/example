import Foundation

#if canImport(JavaScriptCore)
  import JavaScriptCore
#endif

/// Rewrites JavaScript loop constructs (`while`, `do ... while`, `for`) to invoke
/// `__byokGuard()` on every iteration so infinite or runaway loops terminate safely
/// using 100% public App Store-safe JavaScriptCore APIs.
public enum JavaScriptLoopGuard {
  public static func instrument(_ source: String) -> String {
    let chars = Array(source)
    let count = chars.count
    var i = 0
    var output = ""
    output.reserveCapacity(source.count + 64)
    var lastSignificantChar: Character? = nil

    while i < count {
      let ch = chars[i]

      // Line comment
      if ch == "/", i + 1 < count, chars[i + 1] == "/" {
        let start = i
        i += 2
        while i < count, chars[i] != "\n" { i += 1 }
        output.append(contentsOf: chars[start..<i])
        continue
      }

      // Block comment
      if ch == "/", i + 1 < count, chars[i + 1] == "*" {
        let start = i
        i += 2
        while i + 1 < count, !(chars[i] == "*" && chars[i + 1] == "/") { i += 1 }
        if i + 1 < count { i += 2 } else { i = count }
        output.append(contentsOf: chars[start..<i])
        continue
      }

      // String / template literals
      if ch == "'" || ch == "\"" || ch == "`" {
        let end = scanQuoted(chars, from: i, quote: ch)
        output.append(contentsOf: chars[i..<end])
        lastSignificantChar = ch
        i = end
        continue
      }

      // Regex literal heuristic (when `/` does not follow an expression-ending token)
      if ch == "/", isRegexStartContext(lastSignificantChar),
        let end = scanRegexLiteral(chars, from: i)
      {
        output.append(contentsOf: chars[i..<end])
        lastSignificantChar = "/"
        i = end
        continue
      }

      // Identifier / keyword
      if isIdentifierStart(ch) {
        let start = i
        i += 1
        while i < count, isIdentifierContinue(chars[i]) { i += 1 }
        let word = String(chars[start..<i])
        let isPropertyAccess = lastSignificantChar == "."

        if !isPropertyAccess, word == "while" {
          output.append(word)
          let afterWS = scanWhitespaceAndComments(chars, from: i, into: &output)
          if afterWS < count, chars[afterWS] == "(",
            let closeParen = findMatchingParen(chars, openIndex: afterWS)
          {
            let inner = String(chars[(afterWS + 1)..<closeParen])
            let guardedInner = instrument(inner)
            output.append("(__byokGuard() && (")
            output.append(guardedInner)
            output.append("))")
            lastSignificantChar = ")"
            i = closeParen + 1
            continue
          }
          lastSignificantChar = "e"
          i = afterWS
          continue
        }

        if !isPropertyAccess, word == "for" {
          output.append(word)
          var cursor = scanWhitespaceAndComments(chars, from: i, into: &output)
          // Support `for await (...)`
          if cursor + 5 <= count,
            String(chars[cursor..<(cursor + 5)]) == "await",
            cursor + 5 == count || !isIdentifierContinue(chars[cursor + 5])
          {
            output.append("await")
            cursor = scanWhitespaceAndComments(chars, from: cursor + 5, into: &output)
          }

          if cursor < count, chars[cursor] == "(",
            let closeParen = findMatchingParen(chars, openIndex: cursor)
          {
            let headerInner = String(chars[(cursor + 1)..<closeParen])
            let bodyStart = skipWhitespaceAndCommentsIndex(chars, from: closeParen + 1)
            if bodyStart < count, chars[bodyStart] == "{" {
              output.append("(")
              output.append(headerInner)
              output.append(")")
              output.append(contentsOf: chars[(closeParen + 1)...bodyStart])
              output.append(" __byokGuard(); ")
              lastSignificantChar = ";"
              i = bodyStart + 1
              continue
            } else if let rewrittenHeader = guardThreePartForHeader(headerInner) {
              output.append("(")
              output.append(rewrittenHeader)
              output.append(")")
              lastSignificantChar = ")"
              i = closeParen + 1
              continue
            } else {
              output.append("(")
              output.append(headerInner)
              output.append(")")
              lastSignificantChar = ")"
              i = closeParen + 1
              continue
            }
          }
          lastSignificantChar = "r"
          i = cursor
          continue
        }

        output.append(word)
        lastSignificantChar = chars[i - 1]
        continue
      }

      output.append(ch)
      if !ch.isWhitespace {
        lastSignificantChar = ch
      }
      i += 1
    }

    return output
  }

  private static func guardThreePartForHeader(_ header: String) -> String? {
    let chars = Array(header)
    let count = chars.count
    var depthParen = 0
    var depthBracket = 0
    var depthBrace = 0
    var semicolonIndices: [Int] = []
    var i = 0

    while i < count {
      let ch = chars[i]
      if ch == "'" || ch == "\"" || ch == "`" {
        i = scanQuoted(chars, from: i, quote: ch)
        continue
      }
      if ch == "/", i + 1 < count, chars[i + 1] == "/" {
        i += 2
        while i < count, chars[i] != "\n" { i += 1 }
        continue
      }
      if ch == "/", i + 1 < count, chars[i + 1] == "*" {
        i += 2
        while i + 1 < count, !(chars[i] == "*" && chars[i + 1] == "/") { i += 1 }
        i = i + 1 < count ? i + 2 : count
        continue
      }
      switch ch {
      case "(": depthParen += 1
      case ")": depthParen = max(0, depthParen - 1)
      case "[": depthBracket += 1
      case "]": depthBracket = max(0, depthBracket - 1)
      case "{": depthBrace += 1
      case "}": depthBrace = max(0, depthBrace - 1)
      case ";" where depthParen == 0 && depthBracket == 0 && depthBrace == 0:
        semicolonIndices.append(i)
      default:
        break
      }
      i += 1
    }

    guard semicolonIndices.count == 2 else { return nil }
    let firstSemi = semicolonIndices[0]
    let secondSemi = semicolonIndices[1]
    let initPart = String(chars[0..<firstSemi])
    let condPart = String(chars[(firstSemi + 1)..<secondSemi])
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let stepPart = String(chars[(secondSemi + 1)..<count])
    let guardedCond = condPart.isEmpty ? "__byokGuard()" : "(__byokGuard() && (\(condPart)))"
    return "\(initPart); \(guardedCond); \(stepPart)"
  }

  private static func findMatchingParen(_ chars: [Character], openIndex: Int) -> Int? {
    let count = chars.count
    var depth = 0
    var i = openIndex
    while i < count {
      let ch = chars[i]
      if ch == "'" || ch == "\"" || ch == "`" {
        i = scanQuoted(chars, from: i, quote: ch)
        continue
      }
      if ch == "/", i + 1 < count, chars[i + 1] == "/" {
        i += 2
        while i < count, chars[i] != "\n" { i += 1 }
        continue
      }
      if ch == "/", i + 1 < count, chars[i + 1] == "*" {
        i += 2
        while i + 1 < count, !(chars[i] == "*" && chars[i + 1] == "/") { i += 1 }
        i = i + 1 < count ? i + 2 : count
        continue
      }
      if ch == "(" {
        depth += 1
      } else if ch == ")" {
        depth -= 1
        if depth == 0 { return i }
      }
      i += 1
    }
    return nil
  }

  private static func scanQuoted(_ chars: [Character], from start: Int, quote: Character) -> Int {
    let count = chars.count
    var i = start + 1
    while i < count {
      let ch = chars[i]
      if ch == "\\" {
        i += 2
        continue
      }
      if ch == quote {
        return i + 1
      }
      i += 1
    }
    return count
  }

  private static func scanRegexLiteral(_ chars: [Character], from start: Int) -> Int? {
    let count = chars.count
    guard start + 1 < count else { return nil }
    var i = start + 1
    var inCharClass = false
    while i < count {
      let ch = chars[i]
      if ch == "\n" || ch == "\r" { return nil }
      if ch == "\\" {
        i += 2
        continue
      }
      if ch == "[" {
        inCharClass = true
      } else if ch == "]" {
        inCharClass = false
      } else if ch == "/", !inCharClass {
        i += 1
        while i < count, chars[i].isLetter { i += 1 }
        return i
      }
      i += 1
    }
    return nil
  }

  private static func isRegexStartContext(_ prev: Character?) -> Bool {
    guard let prev else { return true }
    if isIdentifierContinue(prev) || prev == ")" || prev == "]" {
      return false
    }
    return true
  }

  private static func scanWhitespaceAndComments(
    _ chars: [Character],
    from start: Int,
    into output: inout String
  ) -> Int {
    let end = skipWhitespaceAndCommentsIndex(chars, from: start)
    if end > start {
      output.append(contentsOf: chars[start..<end])
    }
    return end
  }

  private static func skipWhitespaceAndCommentsIndex(_ chars: [Character], from start: Int) -> Int {
    let count = chars.count
    var i = start
    while i < count {
      if chars[i].isWhitespace {
        i += 1
      } else if chars[i] == "/", i + 1 < count, chars[i + 1] == "/" {
        i += 2
        while i < count, chars[i] != "\n" { i += 1 }
      } else if chars[i] == "/", i + 1 < count, chars[i + 1] == "*" {
        i += 2
        while i + 1 < count, !(chars[i] == "*" && chars[i + 1] == "/") { i += 1 }
        i = i + 1 < count ? i + 2 : count
      } else {
        break
      }
    }
    return i
  }

  private static func isIdentifierStart(_ ch: Character) -> Bool {
    ch.isLetter || ch == "_" || ch == "$"
  }

  private static func isIdentifierContinue(_ ch: Character) -> Bool {
    ch.isLetter || ch.isNumber || ch == "_" || ch == "$"
  }
}

/// Sandboxed local JavaScript (`JavaScriptCore`) built-in tool for exact math,
/// date/timezone calculations, regex checks, and JSON/CSV transforms.
public struct BuiltInRunJSTool: Sendable {
  public static let maxCallsPerTurn = 25
  public static let maxCodeChars = 16_000
  public static let maxOutputChars = 8_000
  public static let maxLogChars = 4_000
  public static let defaultTimeoutSeconds: TimeInterval = 2.0
  public static let defaultMaxLoopIterations = 250_000

  public static var isSupportedOnCurrentPlatform: Bool {
    #if canImport(JavaScriptCore)
      true
    #else
      false
    #endif
  }

  public static let definition = ChatToolDefinition(
    name: BuiltInToolID.runJS.rawValue,
    description:
      "Run sandboxed local JavaScript (ECMAScript) with no network or file access. Call only when exact arithmetic, finance/unit math, date/timezone calculations, regex, or JSON/CSV transforms are needed; return the final value or print via console.log.",
    inputSchema: .object([
      "type": .string("object"),
      "properties": .object([
        "code": .object([
          "type": .string("string"),
          "description": .string(
            "Pure JavaScript code to evaluate. The last expression or explicit return value is returned."
          ),
        ])
      ]),
      "required": .array([.string("code")]),
    ])
  )

  private let timeoutSeconds: TimeInterval
  private let maxLoopIterations: Int
  private let maxOutputChars: Int
  private let maxLogChars: Int

  public init(
    timeoutSeconds: TimeInterval = BuiltInRunJSTool.defaultTimeoutSeconds,
    maxLoopIterations: Int = BuiltInRunJSTool.defaultMaxLoopIterations,
    maxOutputChars: Int = BuiltInRunJSTool.maxOutputChars,
    maxLogChars: Int = BuiltInRunJSTool.maxLogChars
  ) {
    self.timeoutSeconds = max(0.1, timeoutSeconds)
    self.maxLoopIterations = max(1_000, maxLoopIterations)
    self.maxOutputChars = max(64, maxOutputChars)
    self.maxLogChars = max(64, maxLogChars)
  }

  public func execute(_ call: ChatToolCall) async -> ChatToolResult {
    guard Self.isSupportedOnCurrentPlatform else {
      return errorResult(call, "JavaScript execution is not supported on this platform.")
    }
    guard case .object(let args) = call.arguments,
      case .string(let rawCode)? = args["code"]
    else {
      return errorResult(call, "Missing required string parameter 'code'.")
    }

    let trimmed = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      return errorResult(call, "Parameter 'code' cannot be empty.")
    }
    guard rawCode.count <= Self.maxCodeChars else {
      return errorResult(
        call,
        "JavaScript input exceeds the \(Self.maxCodeChars)-character limit."
      )
    }

    let outcome = await evaluate(code: rawCode)
    switch outcome {
    case .success(let resultText, let logs, let truncated):
      var payload: [String: JSONValue] = [
        "result": resultText.map(JSONValue.string) ?? .null,
        "truncated": .bool(truncated),
      ]
      if !logs.isEmpty {
        payload["logs"] = .array(logs.map(JSONValue.string))
      }
      return ChatToolResult(
        callID: call.id,
        name: call.name,
        content: .object(payload)
      )
    case .failure(let message):
      return errorResult(call, message)
    }
  }

  private enum EvaluationOutcome: Sendable {
    case success(result: String?, logs: [String], truncated: Bool)
    case failure(String)
  }

  private func evaluate(code: String) async -> EvaluationOutcome {
    #if canImport(JavaScriptCore)
      let timeoutMs = Int((timeoutSeconds * 1_000).rounded())
      let maxLoops = maxLoopIterations
      let outputCap = maxOutputChars
      let logCap = maxLogChars
      let instrumented = JavaScriptLoopGuard.instrument(code)

      return await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
          let outcome = Self.runInFreshContext(
            instrumentedCode: instrumented,
            timeoutMs: timeoutMs,
            maxLoopIterations: maxLoops,
            maxOutputChars: outputCap,
            maxLogChars: logCap
          )
          continuation.resume(returning: outcome)
        }
      }
    #else
      return .failure("JavaScript execution is not supported on this platform.")
    #endif
  }

  #if canImport(JavaScriptCore)
    private static func runInFreshContext(
      instrumentedCode: String,
      timeoutMs: Int,
      maxLoopIterations: Int,
      maxOutputChars: Int,
      maxLogChars: Int
    ) -> EvaluationOutcome {
      let vm = JSVirtualMachine()
      guard let context = JSContext(virtualMachine: vm) else {
        return .failure("Could not initialize JavaScript runtime.")
      }

      var exceptionMessage: String?
      context.exceptionHandler = { _, exception in
        exceptionMessage = exception?.toString() ?? "Unknown JavaScript error."
      }

      let prelude = """
        var __byokLogs = [];
        var __byokLogChars = 0;
        var __byokLogsTruncated = false;
        var __byokMaxLogChars = \(maxLogChars);
        var __byokSteps = 0;
        var __byokDeadline = Date.now() + \(timeoutMs);
        var __byokGuard = () => {
          if (++__byokSteps > \(maxLoopIterations)) {
            throw new Error("Execution exceeded maximum loop iterations.");
          }
          if ((__byokSteps & 1023) === 0 && Date.now() > __byokDeadline) {
            throw new Error("Execution timed out.");
          }
          return true;
        };
        var __byokFormat = (value) => {
          if (typeof value === "string") return value;
          if (typeof value === "undefined") return "undefined";
          if (typeof value === "bigint") return value.toString() + "n";
          if (typeof value === "function") return "[Function]";
          if (typeof value === "symbol") return String(value);
          if (value instanceof Date) return isNaN(value.getTime()) ? "Invalid Date" : value.toISOString();
          if (value instanceof Error) return value.stack || String(value);
          if (typeof value === "number") return Object.is(value, -0) ? "-0" : String(value);
          try {
            const seen = new WeakSet();
            const json = JSON.stringify(value, (k, v) => {
              if (typeof v === "bigint") return v.toString() + "n";
              if (typeof v === "object" && v !== null) {
                if (seen.has(v)) return "[Circular]";
                seen.add(v);
              }
              return v;
            });
            return json === undefined ? String(value) : json;
          } catch {
            return String(value);
          }
        };
        var __byokLog = (...args) => {
          const line = args.map(__byokFormat).join(" ");
          if (__byokLogChars >= __byokMaxLogChars) {
            __byokLogsTruncated = true;
            return;
          }
          const remaining = __byokMaxLogChars - __byokLogChars;
          if (line.length > remaining) {
            __byokLogs.push(line.slice(0, remaining));
            __byokLogChars = __byokMaxLogChars;
            __byokLogsTruncated = true;
          } else {
            __byokLogs.push(line);
            __byokLogChars += line.length;
          }
        };
        var console = Object.freeze({
          log: __byokLog,
          info: __byokLog,
          warn: __byokLog,
          error: __byokLog,
        });
        """

      context.evaluateScript(prelude)
      if let preludeError = exceptionMessage {
        return .failure("JavaScript runtime error: \(preludeError)")
      }

      var resultValue = context.evaluateScript(instrumentedCode)
      if let err = exceptionMessage,
        err.lowercased().contains("syntaxerror"),
        err.lowercased().contains("return")
      {
        // Support top-level `return` statements by retrying inside an IIFE.
        exceptionMessage = nil
        context.evaluateScript("__byokSteps = 0;")
        resultValue = context.evaluateScript("(function() {\n\(instrumentedCode)\n})()")
      }

      if let err = exceptionMessage {
        return .failure("JavaScript error: \(err)")
      }

      var resultTruncated = false
      let formattedResult: String? = {
        guard let resultValue, !resultValue.isUndefined else { return nil }
        guard let formatter = context.objectForKeyedSubscript("__byokFormat"),
          !formatter.isUndefined,
          let formatted = formatter.call(withArguments: [resultValue])?.toString()
        else {
          return resultValue.toString()
        }
        if formatted.count > maxOutputChars {
          resultTruncated = true
          return String(formatted.prefix(maxOutputChars))
        }
        return formatted
      }()

      let logsValue = context.objectForKeyedSubscript("__byokLogs")
      let logs: [String] =
        (logsValue?.isUndefined == false ? logsValue?.toArray() as? [String] : nil) ?? []
      let logsTruncatedValue = context.objectForKeyedSubscript("__byokLogsTruncated")
      let logsTruncated =
        logsTruncatedValue?.isUndefined == false ? (logsTruncatedValue?.toBool() ?? false) : false

      return .success(
        result: formattedResult,
        logs: logs,
        truncated: resultTruncated || logsTruncated
      )
    }
  #endif

  private func errorResult(_ call: ChatToolCall, _ message: String) -> ChatToolResult {
    ChatToolResult(
      callID: call.id,
      name: call.name,
      content: .string(message),
      isError: true
    )
  }
}
