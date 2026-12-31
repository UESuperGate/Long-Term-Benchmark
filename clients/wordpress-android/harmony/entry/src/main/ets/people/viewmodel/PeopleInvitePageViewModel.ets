@ObservedV2
export class PeopleInvitePageViewModel {
  @Trace entry: string = ''
  @Trace users: string[] = []
  @Trace role: string = ''
  @Trace message: string = ''
  @Trace missingUsers: boolean = false

  addEntry(): void {
    const values = this.entry.split(/[,\n]/).map((item: string) => item.trim()).filter((item: string) => item.length > 0)
    const next: string[] = this.users.slice()
    values.forEach((item: string) => { if (next.length < 10 && !next.includes(item)) next.push(item) })
    this.users = next
    this.entry = ''
    if (next.length > 0) this.missingUsers = false
  }
  remove(value: string): void { this.users = this.users.filter((item: string) => item !== value) }
}
