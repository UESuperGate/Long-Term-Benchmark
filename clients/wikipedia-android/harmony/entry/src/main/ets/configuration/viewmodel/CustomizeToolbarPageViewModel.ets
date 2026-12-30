import { ToolbarAction, allToolbarActions } from '../model/CustomizeToolbarPage/ToolbarAction'

export class ToolbarRow {
  key: string
  kind: string
  action?: ToolbarAction

  constructor(key: string, kind: string, action?: ToolbarAction) {
    this.key = key
    this.kind = kind
    this.action = action
  }
}

@ObservedV2
export class CustomizeToolbarPageViewModel {
  private actions: ToolbarAction[] = allToolbarActions()
  @Trace rows: ToolbarRow[] = []
  // TODO(data-layer) Restore and persist Prefs.customizeToolbarOrder and customizeToolbarMenuOrder.
  @Trace toolbarOrder: number[] = [0, 1, 2, 3, 4]
  @Trace menuOrder: number[] = [5, 6, 7, 8, 13, 9, 10, 11, 12]

  constructor() {
    this.rebuild()
  }

  private action(id: number): ToolbarAction {
    return this.actions.filter((item: ToolbarAction) => item.id === id)[0]
  }

  private rebuild(): void {
    const rows: ToolbarRow[] = [new ToolbarRow('description', 'description'), new ToolbarRow('toolbar', 'headerToolbar')]
    if (this.toolbarOrder.length === 0) {
      rows.push(new ToolbarRow('emptyToolbar', 'placeholder'))
    } else {
      this.toolbarOrder.forEach((id: number) => rows.push(new ToolbarRow(`action${id}`, 'item', this.action(id))))
    }
    rows.push(new ToolbarRow('menu', 'headerMenu'))
    if (this.menuOrder.length === 0) {
      rows.push(new ToolbarRow('emptyMenu', 'placeholder'))
    } else {
      this.menuOrder.forEach((id: number) => rows.push(new ToolbarRow(`action${id}`, 'item', this.action(id))))
    }
    rows.push(new ToolbarRow('reset', 'reset'))
    this.rows = rows
  }

  reset(): void {
    this.toolbarOrder = [0, 1, 2, 3, 4]
    this.menuOrder = [5, 6, 7, 8, 13, 9, 10, 11, 12]
    this.rebuild()
  }

  move(from: number, to: number): void {
    const oldRows: ToolbarRow[] = this.rows.slice()
    if (from < 0 || to < 0 || from >= oldRows.length || to >= oldRows.length ||
        oldRows[from].kind !== 'item' || oldRows[to].kind !== 'item') {
      return
    }
    const selected: ToolbarRow = oldRows.splice(from, 1)[0]
    oldRows.splice(to, 0, selected)
    let inToolbar: boolean = true
    const toolbar: number[] = []
    const menu: number[] = []
    oldRows.forEach((row: ToolbarRow) => {
      if (row.kind === 'headerMenu') inToolbar = false
      if (row.kind === 'item' && row.action) {
        if (inToolbar) toolbar.push(row.action.id)
        else menu.push(row.action.id)
      }
    })
    while (toolbar.length > 5) {
      menu.unshift(toolbar.pop() as number)
    }
    this.toolbarOrder = toolbar
    this.menuOrder = menu
    this.rebuild()
  }
}
