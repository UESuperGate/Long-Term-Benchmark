@ObservedV2
export class WikiTheme {
  @Trace mode: number = 0
  @Trace followSystem: boolean = true

  select(mode: number): void {
    this.followSystem = false
    this.mode = mode
  }

  @Computed
  get paper(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_paper')
    }
    return [$r('app.color.white'), $r('app.color.gray700'),
      $r('app.color.black'), $r('app.color.beige100')][this.mode]
  }

  @Computed
  get background(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_background')
    }
    return [$r('app.color.gray100'), $r('app.color.gray675'),
      $r('app.color.gray700'), $r('app.color.beige300')][this.mode]
  }

  @Computed
  get border(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_border')
    }
    return [$r('app.color.gray200'), $r('app.color.gray650'),
      $r('app.color.gray675'), $r('app.color.beige400')][this.mode]
  }

  @Computed
  get inactive(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_inactive')
    }
    return [$r('app.color.gray400'), $r('app.color.gray500'),
      $r('app.color.gray500'), $r('app.color.taupe200')][this.mode]
  }

  @Computed
  get placeholder(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_placeholder')
    }
    return [$r('app.color.gray500'), $r('app.color.gray400'),
      $r('app.color.gray400'), $r('app.color.taupe600')][this.mode]
  }

  @Computed
  get secondary(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_secondary')
    }
    return [$r('app.color.gray600'), $r('app.color.gray300'),
      $r('app.color.gray300'), $r('app.color.gray600')][this.mode]
  }

  @Computed
  get primary(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_primary')
    }
    return [$r('app.color.gray700'), $r('app.color.gray200'),
      $r('app.color.gray200'), $r('app.color.gray700')][this.mode]
  }

  @Computed
  get progressive(): Resource {
    if (this.followSystem) {
      return $r('app.color.wiki_progressive')
    }
    return [$r('app.color.blue600'), $r('app.color.blue300'),
      $r('app.color.blue300'), $r('app.color.blue600')][this.mode]
  }
}

export const wikiTheme: WikiTheme = new WikiTheme()
