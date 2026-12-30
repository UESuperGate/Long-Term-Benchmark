export class Action {
  kind: string
  target: string
  id: string
  text: string
  extra: string
  value: number
  items: string[]

  constructor(kind: string, target: string = '', id: string = '', text: string = '',
    extra: string = '', value: number = 0, items: string[] = []) {
    this.kind = kind
    this.target = target
    this.id = id
    this.text = text
    this.extra = extra
    this.value = value
    this.items = items.slice()
  }
}
