export interface LibraryAsset {
  key: string
  name: string
  pack: string
  kind: string
  tags?: string[]
}

export interface LocalPack {
  sourceId?: string
  id: string
  title: string
}

export class LibraryState {
  version: number = 1
  packs: LocalPack[] = []
  installed: string[] = []
  assets: LibraryAsset[] = []
  favorites: string[] = []
  recent: string[] = []
  allowGifs: boolean = true
  preferred: string = 'Emoji'
  catalogEndpoint: string = ''
}

export const categories: string[] = ['Emoji', 'Stickers', 'GIF']

export function emojiCatalog(): LibraryAsset[] {
  const labels: string[] = ['😀 smile happy 笑脸', '😂 joy laugh', '😊 blush smile', '😍 love', '🥰 affection',
    '😎 sunglasses', '😢 cry sad', '😭 tears', '😡 angry', '😮 surprise', '😴 sleepy', '🤔 think',
    '❤️ heart love 爱心', '💙 blue heart', '👍 like yes', '👋 wave hello', '👏 clap', '🙏 thanks',
    '🐱 cat 猫', '🐶 dog 狗', '🌍 earth', '🌻 flower', '🎉 party', '🔥 fire', '✨ sparkles', '☀️ sun',
    '🍕 pizza', '☕ coffee', '🎂 cake', '⚽ ball', '🚲 bike', '🌙 moon']
  return labels.map((label: string): LibraryAsset => {
    return { key: label.split(' ')[0], name: label, pack: '', kind: 'Emoji' }
  })
}

export function checkLibrary(state: LibraryState): void {
  if (state.version !== 1 || !categories.includes(state.preferred) || !Array.isArray(state.packs) ||
    !Array.isArray(state.assets) || !Array.isArray(state.installed) ||
    !Array.isArray(state.favorites) || !Array.isArray(state.recent)) throw new Error('Unreadable media catalog')
  if (state.catalogEndpoint !== undefined && (typeof state.catalogEndpoint !== 'string' ||
    state.catalogEndpoint.length > 2048 || (state.catalogEndpoint && !state.catalogEndpoint.startsWith('https://')))) {
    throw new Error('Invalid media catalog endpoint')
  }
  const ids: string[] = []
  const keys: string[] = []
  for (const p of state.packs) {
    if (!/^p[0-9]+$/.test(p.id) || ids.includes(p.id) || !p.title.trim()) throw new Error('Invalid pack')
    ids.push(p.id)
  }
  for (const item of state.assets) {
    if (!/^m[0-9]+_[0-9]+\.(gif|png|webp|jpg|jpeg)$/.test(item.key) || keys.includes(item.key) ||
      !item.name.trim() || !(item.kind === 'GIF' ? item.pack === '' : item.kind === 'Stickers' && ids.includes(item.pack))) {
      throw new Error('Invalid media reference')
    }
    if (item.tags !== undefined && (!Array.isArray(item.tags) || item.tags.length > 32 ||
      item.tags.some(tag => typeof tag !== 'string' || tag.length > 80))) throw new Error('Invalid media tags')
    keys.push(item.key)
  }
  const known = keys.concat(emojiCatalog().map(a => a.key))
  if (state.installed.some(id => !ids.includes(id)) || state.favorites.some(id => !keys.includes(id)) ||
    state.recent.some(id => !known.includes(id)) || new Set(state.installed).size !== state.installed.length) {
    throw new Error('Inconsistent media index')
  }
}

export function movePack(s: LibraryState, id: string, offset: number): void {
  const pos = s.installed.indexOf(id)
  const next = pos + offset
  if (pos < 0 || next < 0 || next >= s.installed.length) return
  s.installed.splice(pos, 1)
  s.installed.splice(next, 0, id)
}

export function setInstalled(s: LibraryState, id: string, install: boolean): void {
  if (!s.packs.some(p => p.id === id)) throw new Error('Pack unavailable')
  if (install) {
    if (!s.installed.includes(id)) s.installed.push(id)
  } else {
    s.installed = s.installed.filter(p => p !== id)
    s.recent = s.recent.filter(k => !s.assets.some(a => a.key === k && a.pack === id))
  }
}

export function recordSelection(s: LibraryState, asset: LibraryAsset): void {
  if (asset.kind === 'GIF' && s.allowGifs === false) throw new Error('GIFs are disabled')
  if (asset.pack && !s.installed.includes(asset.pack) && !s.favorites.includes(asset.key)) {
    throw new Error('Install this sticker pack first')
  }
  s.recent = [asset.key].concat(s.recent.filter(k => k !== asset.key)).slice(0, 60)
}

export function filterLibrary(s: LibraryState, kind: string, text: string, section: string): LibraryAsset[] {
  if (kind === 'GIF' && s.allowGifs === false) return []
  const query = text.toLowerCase().trim()
  const items = kind === 'Emoji' ? emojiCatalog() : s.assets.filter(a => a.kind === kind)
  const result: LibraryAsset[] = []
  if (section === 'Recent' || section === 'Favorites') {
    const order = section === 'Recent' ? s.recent : s.favorites
    order.forEach(k => {
      const item = items.find(a => a.key === k)
      if (item) result.push(item)
    })
  } else if (kind === 'Stickers') {
    const order = section === 'All' ? s.installed : [section]
    order.forEach(id => items.forEach(a => { if (a.pack === id) result.push(a) }))
  } else {
    items.forEach(a => result.push(a))
  }
  return result.filter(a => {
    const pack = s.packs.find(p => p.id === a.pack)
    return (a.name + ' ' + (pack ? pack.title : '') + ' ' + (a.tags ? a.tags.join(' ') : '')).toLowerCase().includes(query)
  })
}
