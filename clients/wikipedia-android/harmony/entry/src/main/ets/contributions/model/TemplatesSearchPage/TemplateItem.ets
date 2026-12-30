export interface TemplateItem {
  title: string
  displayTitle: string
  description: string
  uri: string
}

export interface TemplateParameter {
  key: string
  label: string
  description: string
  required: boolean
  suggested: boolean
  isDeprecated: boolean
  suggestedValue: string
  value: string
}
