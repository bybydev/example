import BYOKchatProviderCore
import Foundation
import Observation

@MainActor
@Observable
final class MacMemoryModel {
  private let store: MemoryStore

  private(set) var items: [MemoryItem] = []
  private(set) var settings: MemorySettings = MemorySettings()
  var errorMessage: String?

  init(store: MemoryStore) {
    self.store = store
  }

  var atLimit: Bool {
    items.count >= MemoryStore.maxItems
  }

  func load() async {
    errorMessage = nil
    do {
      try await store.load()
      await syncFromStore()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func refreshFromStore() async {
    await syncFromStore()
  }

  func setSavedMemoriesEnabled(_ enabled: Bool) async {
    errorMessage = nil
    do {
      try await store.setSavedMemoriesEnabled(enabled)
      await syncFromStore()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func setReferencePastChatsEnabled(_ enabled: Bool) async {
    errorMessage = nil
    do {
      try await store.setReferencePastChatsEnabled(enabled)
      await syncFromStore()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  @discardableResult
  func addMemory(_ content: String) async -> Bool {
    errorMessage = nil
    do {
      _ = try await store.saveItem(content: content, source: .user)
      await syncFromStore()
      return true
    } catch {
      errorMessage = error.localizedDescription
      return false
    }
  }

  @discardableResult
  func updateMemory(id: String, content: String) async -> Bool {
    errorMessage = nil
    do {
      _ = try await store.updateItem(id: id, content: content)
      await syncFromStore()
      return true
    } catch {
      errorMessage = error.localizedDescription
      return false
    }
  }

  func deleteMemory(id: String) async {
    errorMessage = nil
    do {
      _ = try await store.deleteItem(id: id)
      await syncFromStore()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func clearAllMemories() async {
    errorMessage = nil
    do {
      try await store.clearAllItems()
      await syncFromStore()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func syncFromStore() async {
    let snapshot = await store.snapshot()
    items = snapshot.items
    settings = snapshot.settings
  }
}
