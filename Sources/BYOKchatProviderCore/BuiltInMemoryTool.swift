import Foundation

/// Built-in client tool (`manage_memory`) for saving, updating, and deleting
/// durable user facts in `MemoryStore`.
public struct BuiltInMemoryTool: Sendable {
  public static let maxCallsPerTurn = 10

  public static let definition = ChatToolDefinition(
    name: BuiltInToolID.manageMemory.rawValue,
    description:
      "Save, update, or delete durable facts and preferences about the user across chats (such as role, tech stack, response style, or ongoing projects, or when the user asks you to remember or forget something). Never save one-off tasks, temporary state, secrets, API keys, or passwords. Keep each memory concise (under 200 characters).",
    inputSchema: .object([
      "type": .string("object"),
      "properties": .object([
        "action": .object([
          "type": .string("string"),
          "enum": .array([.string("save"), .string("update"), .string("delete")]),
          "description": .string(
            "Operation to perform: 'save' to add a new memory, 'update' to revise an existing memory by id, or 'delete' to remove a memory by id."
          ),
        ]),
        "content": .object([
          "type": .string("string"),
          "description": .string(
            "Concise single-sentence memory fact (required for 'save' and 'update', max 200 characters)."
          ),
        ]),
        "id": .object([
          "type": .string("string"),
          "description": .string(
            "Existing memory identifier such as 'm1' (required for 'update' and 'delete')."
          ),
        ]),
      ]),
      "required": .array([.string("action")]),
    ])
  )

  public init() {}

  public func execute(
    _ call: ChatToolCall,
    memoryStore: MemoryStore
  ) async -> ChatToolResult {
    guard case .object(let args) = call.arguments,
      case .string(let rawAction)? = args["action"]
    else {
      return errorResult(call, "Missing required string parameter 'action' (save, update, or delete).")
    }

    let action = rawAction.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    switch action {
    case "save":
      guard case .string(let rawContent)? = args["content"] else {
        return errorResult(call, "Missing required string parameter 'content' for action 'save'.")
      }
      do {
        let outcome = try await memoryStore.saveItem(content: rawContent, source: .assistant)
        let status: String
        let item: MemoryItem
        switch outcome {
        case .saved(let saved):
          status = "saved"
          item = saved
        case .alreadyExists(let existing):
          status = "already_exists"
          item = existing
        }
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .object([
            "status": .string(status),
            "id": .string(item.id),
            "content": .string(item.content),
          ])
        )
      } catch {
        return errorResult(call, error.localizedDescription)
      }

    case "update":
      guard case .string(let rawID)? = args["id"] else {
        return errorResult(call, "Missing required string parameter 'id' for action 'update'.")
      }
      guard case .string(let rawContent)? = args["content"] else {
        return errorResult(call, "Missing required string parameter 'content' for action 'update'.")
      }
      do {
        let updated = try await memoryStore.updateItem(id: rawID, content: rawContent)
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .object([
            "status": .string("updated"),
            "id": .string(updated.id),
            "content": .string(updated.content),
          ])
        )
      } catch {
        return errorResult(call, error.localizedDescription)
      }

    case "delete":
      guard case .string(let rawID)? = args["id"] else {
        return errorResult(call, "Missing required string parameter 'id' for action 'delete'.")
      }
      do {
        let removed = try await memoryStore.deleteItem(id: rawID)
        return ChatToolResult(
          callID: call.id,
          name: call.name,
          content: .object([
            "status": .string("deleted"),
            "id": .string(removed.id),
            "content": .string(removed.content),
          ])
        )
      } catch {
        return errorResult(call, error.localizedDescription)
      }

    default:
      return errorResult(
        call,
        "Unsupported action '\(rawAction)'. Expected 'save', 'update', or 'delete'."
      )
    }
  }

  private func errorResult(_ call: ChatToolCall, _ message: String) -> ChatToolResult {
    ChatToolResult(
      callID: call.id,
      name: call.name,
      content: .string(message),
      isError: true
    )
  }
}
