export interface PageReference {
  id?: string
  href?: string
  text: string
  html: string
}

export interface ReferenceGroup {
  selectedIndex: number
  tid?: string
  referencesGroup: PageReference[]
}
