export class SettingsPrompt {
  title: ResourceStr
  message: Resource
  cancel: Resource
  confirm: Resource
  accept: () => void
  vanish: boolean
  constructor(title: ResourceStr, message: Resource, cancel: Resource,
    confirm: Resource, accept: () => void, vanish: boolean = false) {
    this.title = title
    this.message = message
    this.cancel = cancel
    this.confirm = confirm
    this.accept = accept
    this.vanish = vanish
  }
}
