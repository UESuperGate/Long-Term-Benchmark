import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { TalkTemplateRecord } from './TalkTemplatesPage/TalkTemplateRecord'

export class TalkLocalStore {
  private context: common.UIAbilityContext

  constructor(context: common.UIAbilityContext) { this.context = context }

  private async store(): Promise<preferences.Preferences> {
    return preferences.getPreferences(this.context, 'wikipedia_talk')
  }

  async templates(): Promise<TalkTemplateRecord[]> {
    const store = await this.store()
    const raw = await store.get('TalkTemplate', '[]') as string
    const rows = JSON.parse(raw) as TalkTemplateRecord[]
    return rows.sort((a: TalkTemplateRecord, b: TalkTemplateRecord) => a.order - b.order)
  }

  async saveTemplate(subject: string, message: string, selectedId: number = 0): Promise<TalkTemplateRecord> {
    const store = await this.store()
    const rows = await this.templates()
    const found = rows.find((row: TalkTemplateRecord) => row.id === selectedId)
    let result: TalkTemplateRecord
    if (found) {
      result = { id: found.id, type: found.type, order: found.order, title: found.title,
        subject: subject, message: message, exampleIndex: -1 }
      rows.splice(rows.indexOf(found), 1, result)
    } else {
      const nextId = rows.reduce((maximum: number, row: TalkTemplateRecord) => Math.max(maximum, row.id), 0) + 1
      const nextOrder = rows.reduce((maximum: number, row: TalkTemplateRecord) => Math.max(maximum, row.order), 0) + 1
      result = { id: nextId, type: 0, order: nextOrder, title: '', subject: subject,
        message: message, exampleIndex: -1 }
      rows.push(result)
    }
    await store.put('TalkTemplate', JSON.stringify(rows))
    await store.flush()
    return result
  }

  async replaceTemplates(rows: TalkTemplateRecord[]): Promise<void> {
    const store = await this.store()
    await store.put('TalkTemplate', JSON.stringify(rows))
    await store.flush()
  }

  async getBoolean(key: string, fallback: boolean = false): Promise<boolean> {
    return await (await this.store()).get(key, fallback) as boolean
  }

  async setBoolean(key: string, value: boolean): Promise<void> {
    const store = await this.store()
    await store.put(key, value)
    await store.flush()
  }

  async getNumber(key: string, fallback: number = 0): Promise<number> {
    return await (await this.store()).get(key, fallback) as number
  }

  async setNumber(key: string, value: number): Promise<void> {
    const store = await this.store()
    await store.put(key, value)
    await store.flush()
  }
}
