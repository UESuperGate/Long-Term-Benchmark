import fs from '@ohos.file.fs'
import image from '@ohos.multimedia.image'
import fileUri from '@ohos.file.fileuri'
import util from '@ohos.util'

// Media selected for a story or avatar must outlive the picker grant and app restart.
export class PeopleMedia {
  private directory: string

  constructor(filesDir: string, owner: string) {
    if (!owner || owner.length > 128) throw new Error('Account unavailable')
    const root = filesDir + '/people-media'
    if (!fs.accessSync(root)) fs.mkdirSync(root)
    this.directory = root + '/' + encodeURIComponent(owner)
    if (!fs.accessSync(this.directory)) fs.mkdirSync(this.directory)
  }

  async copyPhoto(uri: string): Promise<string> {
    const name = new fileUri.FileUri(uri).name.toLowerCase()
    const ext = name.substring(name.lastIndexOf('.') + 1)
    if (ext !== 'jpg' && ext !== 'jpeg' && ext !== 'png' && ext !== 'webp') {
      throw new Error('Choose a JPEG, PNG or WebP photo')
    }
    const target = this.directory + '/' + util.generateRandomUUID() + '.' + ext
    const temporary = target + '.part'
    const source = fs.openSync(uri, fs.OpenMode.READ_ONLY)
    try {
      const length = fs.statSync(source.fd).size
      if (length <= 0 || length > 33554432) throw new Error('Choose a photo up to 32 MB')
      await fs.copyFile(source.fd, temporary)
      if (fs.statSync(temporary).size !== length) throw new Error('Photo copy interrupted')
      const decoder = image.createImageSource(temporary)
      try {
        const info = await decoder.getImageInfo()
        if (info.size.width * info.size.height > 32000000) throw new Error('Photo too large')
      } finally { await decoder.release() }
      fs.renameSync(temporary, target)
      return fileUri.getUriFromPath(target)
    } finally {
      fs.closeSync(source.fd)
      if (fs.accessSync(temporary)) fs.unlinkSync(temporary)
    }
  }
}
