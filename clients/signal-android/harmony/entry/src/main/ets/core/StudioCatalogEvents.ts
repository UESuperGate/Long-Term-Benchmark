export type StudioCatalogListener = () => void

export class StudioCatalogEvents {
  private static listeners: Map<string, Set<StudioCatalogListener>> = new Map()

  static subscribe(scope: string, listener: StudioCatalogListener): void {
    let group = StudioCatalogEvents.listeners.get(scope)
    if (!group) {
      group = new Set<StudioCatalogListener>()
      StudioCatalogEvents.listeners.set(scope, group)
    }
    group.add(listener)
  }

  static unsubscribe(scope: string, listener: StudioCatalogListener): void {
    const group = StudioCatalogEvents.listeners.get(scope)
    if (!group) return
    group.delete(listener)
    if (group.size === 0) StudioCatalogEvents.listeners.delete(scope)
  }

  static publish(scope: string): void {
    const group = StudioCatalogEvents.listeners.get(scope)
    if (!group) return
    for (const listener of group) listener()
  }
}
