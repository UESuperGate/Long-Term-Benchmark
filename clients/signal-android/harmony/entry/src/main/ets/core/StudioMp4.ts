// Classic unfragmented MP4 only. Keep original chunk offsets, copying exclusively
// the selected video samples into a zeroed mdat. Audio and ancillary tracks are
// dropped, including their sample bytes. A presentation trim is an edit list.
class Atom {
  offset: number
  end: number
  type: string

  constructor(offset: number, end: number, type: string) {
    this.offset = offset
    this.end = end
    this.type = type
  }
}

class Mp4Reader {
  data: DataView
  constructor(bytes: ArrayBuffer) {
    this.data = new DataView(bytes)
  }

  word(atom: Atom, pos: number): number {
    if (pos < 0 || atom.offset + pos + 4 > atom.end) throw new Error('Truncated MP4')
    return this.data.getUint32(atom.offset + pos)
  }

  children(parent: Atom): Atom[] {
    const atoms: Atom[] = []
    let pos = parent.offset + 8
    while (pos < parent.end) {
      const size = this.word(parent, pos - parent.offset)
      if (size < 8 || pos + size > parent.end || atoms.length > 4096) throw new Error('Unsupported MP4 layout')
      const type = String.fromCharCode(this.data.getUint8(pos + 4), this.data.getUint8(pos + 5),
        this.data.getUint8(pos + 6), this.data.getUint8(pos + 7))
      atoms.push(new Atom(pos, pos + size, type))
      pos += size
    }
    return atoms
  }

  child(parent: Atom, type: string): Atom {
    const matches = this.children(parent).filter((atom: Atom) => atom.type === type)
    if (matches.length !== 1) throw new Error('Expected one ' + type + ' in MP4')
    return matches[0]
  }
}

function tag(view: DataView, offset: number, value: string): void {
  for (let i = 0; i < 4; i++) view.setUint8(offset + i, value.charCodeAt(i))
}

export function validateTrimRange(start: number, end: number, duration: number): void {
  if (!Number.isFinite(start) || !Number.isFinite(end) || !Number.isFinite(duration) ||
    duration <= 0 || start < 0 || start >= duration || end < 0 ||
    (end !== 0 && (end <= start || end > duration))) {
    throw new Error('Invalid or zero-length video trim interval')
  }
}

export function silentVideo(bytes: ArrayBuffer, start: number, end: number): ArrayBuffer {
  if (bytes.byteLength < 24) throw new Error('Unsupported or truncated MP4 container')
  if (bytes.byteLength > 32 * 1024 * 1024) throw new Error('Silent MP4 export exceeds 32 MB')
  const reader = new Mp4Reader(bytes)
  const root = new Atom(-8, bytes.byteLength, '')
  if (reader.children(root).filter((atom: Atom) => atom.type === 'ftyp').length !== 1) {
    throw new Error('Unsupported MP4 container: missing ftyp')
  }
  const movie = reader.child(root, 'moov')
  const payload = reader.child(root, 'mdat')
  const tracks = reader.children(movie).filter((a: Atom) => a.type === 'trak')
  const video = tracks.filter((a: Atom) =>
    reader.word(reader.child(reader.child(a, 'mdia'), 'hdlr'), 16) === 0x76696465)
  if (video.length !== 1 || reader.children(movie).some((a: Atom) => a.type === 'mvex')) {
    throw new Error('Only one non-fragmented video track is supported')
  }
  const track = video[0]
  const media = reader.child(track, 'mdia')
  const samples = reader.child(reader.child(media, 'minf'), 'stbl')
  const descriptions = reader.child(samples, 'stsd')
  if (reader.word(descriptions, 12) !== 1 || descriptions.end < descriptions.offset + 24) {
    throw new Error('Unsupported MP4 sample descriptions')
  }
  const codecBytes = reader.data
  const codec = String.fromCharCode(codecBytes.getUint8(descriptions.offset + 20),
    codecBytes.getUint8(descriptions.offset + 21), codecBytes.getUint8(descriptions.offset + 22),
    codecBytes.getUint8(descriptions.offset + 23))
  if (['avc1', 'avc3', 'hvc1', 'hev1'].indexOf(codec) < 0) {
    throw new Error('Unsupported MP4 video codec: ' + codec)
  }
  const sizes = reader.child(samples, 'stsz')
  const offsets = reader.child(samples, 'stco')
  const mapping = reader.child(samples, 'stsc')
  const count = reader.word(sizes, 16)
  const chunks = reader.word(offsets, 12)
  const entries = reader.word(mapping, 12)
  if (!count || count > 500000 || !chunks || chunks > count || !entries ||
    entries > chunks || reader.word(mapping, 16) !== 1) throw new Error('Invalid MP4 sample count')
  const out = new Uint8Array(bytes.byteLength)
  const input = new Uint8Array(bytes)
  const view = new DataView(out.buffer)
  for (const atom of reader.children(root)) {
    if (atom.type === 'moov' || atom.type === 'ftyp') out.set(input.subarray(atom.offset, atom.end), atom.offset)
    else {
      view.setUint32(atom.offset, atom.end - atom.offset)
      tag(view, atom.offset + 4, atom.type === 'mdat' ? 'mdat' : 'free')
    }
  }
  for (const a of tracks) {
    if (a.offset !== track.offset) {
      tag(view, a.offset + 4, 'free')
      out.fill(0, a.offset + 8, a.end)
    }
  }
  let entry = 0
  let sample = 0
  let previous = payload.offset + 8
  for (let i = 0; i < chunks; i++) {
    if (entry + 1 < entries && reader.word(mapping, 16 + (entry + 1) * 12) === i + 1) entry++
    const n = reader.word(mapping, 20 + entry * 12)
    const pos = reader.word(offsets, 16 + i * 4)
    if (pos < previous || !n || sample + n > count) throw new Error('Invalid MP4 chunk')
    let length = 0
    for (let j = 0; j < n; j++) {
      length += reader.word(sizes, 12) || reader.word(sizes, 20 + sample * 4)
      sample++
    }
    previous = pos + length
    if (previous > payload.end) throw new Error('Truncated MP4 samples')
    out.set(input.subarray(pos, previous), pos)
  }
  if (sample !== count) throw new Error('Missing MP4 samples')
  if (start !== 0 || end !== 0) {
    const mvhd = reader.child(movie, 'mvhd')
    const mdhd = reader.child(media, 'mdhd')
    const tkhd = reader.child(track, 'tkhd')
    const edits = reader.children(track).filter((atom: Atom) => atom.type === 'edts')
    if (edits.length > 1) throw new Error('Multiple MP4 edit lists are unsupported')
    const elst = edits.length ? reader.child(edits[0], 'elst') : null
    for (const atom of [mvhd, mdhd, tkhd]) {
      if (reader.word(atom, 8) >>> 24 !== 0) throw new Error('64-bit edit lists are unsupported')
    }
    const scale = reader.word(mvhd, 20)
    const duration = reader.word(tkhd, 28) / scale
    const stop = end || duration
    validateTrimRange(start, end, duration)
    const ticks = Math.round((stop - start) * scale)
    const mediaScale = reader.word(mdhd, 20)
    if (elst && (reader.word(elst, 8) !== 0 || reader.word(elst, 12) !== 1 ||
      reader.word(elst, 24) !== 65536)) throw new Error('Unsupported MP4 edit rate or version')
    const origin = (elst ? reader.word(elst, 20) : 0) + Math.round(start * mediaScale)
    if (!scale || !mediaScale || !Number.isSafeInteger(origin) || origin > 2147483647 ||
      !Number.isSafeInteger(ticks) || ticks < 1) throw new Error('Invalid interval or unsupported edit list')
    reader.word(mvhd, 24)
    view.setUint32(mvhd.offset + 24, ticks)
    view.setUint32(tkhd.offset + 28, ticks)
    if (elst) {
      view.setUint32(elst.offset + 16, ticks)
      view.setUint32(elst.offset + 20, origin)
    } else {
      // Insert edts after tkhd. Only the retained video track has live offsets.
      const at = tkhd.end
      const extra = 36
      const expanded = new Uint8Array(out.length + extra)
      view.setUint32(movie.offset, movie.end - movie.offset + extra)
      view.setUint32(track.offset, track.end - track.offset + extra)
      if (payload.offset > at) {
        for (let i = 0; i < chunks; i++) {
          view.setUint32(offsets.offset + 16 + i * 4, reader.word(offsets, 16 + i * 4) + extra)
        }
      }
      expanded.set(out.subarray(0, at))
      expanded.set(out.subarray(at), at + extra)
      const edit = new DataView(expanded.buffer, at, extra)
      edit.setUint32(0, extra)
      tag(edit, 4, 'edts')
      edit.setUint32(8, 28)
      tag(edit, 12, 'elst')
      edit.setUint32(20, 1)
      edit.setUint32(24, ticks)
      edit.setUint32(28, origin)
      edit.setUint32(32, 65536)
      return expanded.buffer
    }
  }
  return out.buffer
}
