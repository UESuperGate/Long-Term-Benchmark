import { ArticleInput, ArticleSection, ReaderAction } from '../model/PagePage/Article'

@ObservedV2
export class PagePageViewModel {
  @Trace article: ArticleInput = {}
  @Trace title: string = ''
  @Trace sections: ArticleSection[] = []
  @Trace error: string = ''
  @Trace saved: boolean = false
  @Trace watched: boolean = false
  @Trace refreshing: boolean = false
  @Trace query: string = ''
  @Trace hits: number[] = []
  @Trace cursor: number = 0
  @Trace reminder: string = ''
  @Trace forward: ArticleInput[] = []
  @Trace editorVisual: boolean = true
  @Trace remember: boolean = false
  @Trace survey: number = -1
  @Trace feedback: string = ''
  @Trace target: string = ''
  @Trace sectionId: number = 0
  @Trace definitionTerm: string = ''
  @Trace definitionLoading: boolean = false
  @Trace toolbar: number[] = [0, 1, 2, 3, 4]
  @Trace overflow: number[] = [5, 6, 7, 8, 13, 9, 10, 11, 12]
  private history: ArticleInput[] = []
  readonly actions: ReaderAction[] = [
    new ReaderAction(0, $r('app.string.article_menu_bar_save_button'), $r('app.media.ic_bookmark_border_white_24dp')),
    new ReaderAction(1, $r('app.string.article_menu_bar_language_button'), $r('app.media.ic_translate_white_24dp')),
    new ReaderAction(2, $r('app.string.menu_page_find_in_page'), $r('app.media.ic_find_in_page_24px')),
    new ReaderAction(3, $r('app.string.article_menu_bar_theme_button'), $r('app.media.ic_icon_format_size')),
    new ReaderAction(4, $r('app.string.article_menu_bar_contents_button'), $r('app.media.ic_icon_list')),
    new ReaderAction(5, $r('app.string.menu_page_article_share'), $r('app.media.ic_share')),
    new ReaderAction(6, $r('app.string.menu_page_watch'), $r('app.media.ic_baseline_star_outline_24')),
    new ReaderAction(7, $r('app.string.menu_page_talk_page'), $r('app.media.ic_icon_speech_bubbles_ooui_ltr')),
    new ReaderAction(8, $r('app.string.menu_page_edit_history'), $r('app.media.ic_icon_revision_history_apps')),
    new ReaderAction(9, $r('app.string.menu_new_tab'), $r('app.media.ic_add_gray_white_24dp')),
    new ReaderAction(10, $r('app.string.home'), $r('app.media.ic_home_filled_24dp')),
    new ReaderAction(11, $r('app.string.action_item_categories'), $r('app.media.ic_category_black_24dp')),
    new ReaderAction(12, $r('app.string.menu_edit_article'), $r('app.media.ic_mode_edit_white_24dp')),
    new ReaderAction(13, $r('app.string.action_item_view_on_map'), $r('app.media.baseline_location_on_24')),
    new ReaderAction(14, $r('app.string.nav_item_forward'), $r('app.media.ic_arrow_forward_black_24dp')),
    new ReaderAction(15, $r('app.string.customize_toolbar_title'), $r('app.media.ic_settings_black_24dp'))
  ]

  load(input: ArticleInput, push: boolean = false): void {
    if (push) {
      this.history.push(this.article)
      this.forward = []
    }
    this.article = input
    // TODO(data-layer) Replace local article samples with mobile-html sections from the page repository.
    this.title = input.title || input.displayText || input.pageTitle || 'Moon'
    this.saved = input.saved ?? false
    this.watched = input.watched ?? false
    this.reminder = input.reminder ?? ''
    this.error = input.error ?? ''
    this.sections = input.sections ?? this.example()
    this.search(input.highlightText ?? '')
  }

  private example(): ArticleSection[] {
    // TODO(data-layer) Mock lead and section metadata, including inline links and references.
    if (this.title === 'Earth') {
      return [
        { heading: this.title, html: '<b>Earth</b> is the third planet from the Sun and the only astronomical object known to harbor life. Almost all of its water is contained in its global ocean. The remaining water is distributed across glaciers, lakes, rivers, and the atmosphere.<a href="#cite_note-1">[1]</a>' },
        { heading: 'Natural history', html: 'Earth formed around 4.54 billion years ago from gas and dust orbiting the young Sun. Its only natural satellite, the <a href="/wiki/Moon">Moon</a>, is thought to have formed shortly afterwards.' },
        { heading: 'Physical characteristics', html: 'Earth is a rocky planet. A dense metallic core is surrounded by a mantle of silicate rock and a thin outer crust. The crust and the uppermost mantle form the lithosphere.' },
        { heading: 'Surface', level: 2, html: 'The surface consists of oceans and continents. The continents drift slowly on tectonic plates. Where these plates meet, earthquakes and volcanic activity are common.' },
        { heading: 'Orbit and rotation', html: 'Earth rotates on its axis once per sidereal day and orbits the Sun once per year. The tilt of its axis produces seasonal changes in the sunlight reaching each hemisphere.' }
      ]
    }
    if (this.title === 'Mars') {
      return [
        { heading: this.title, html: '<b>Mars</b> is the fourth planet from the Sun. It is a terrestrial planet with a thin atmosphere and a surface rich in iron oxides. Its reddish appearance has led to the name Red Planet.' },
        { heading: 'Physical characteristics', html: 'Mars is about half the diameter of <a href="/wiki/Earth">Earth</a>. The rocky surface contains volcanoes, impact craters, and deep canyons.' },
        { heading: 'Atmosphere', html: 'Carbon dioxide accounts for most of the atmosphere. Fine dust suspended in the air scatters sunlight and gives the daytime sky a tawny color.' },
        { heading: 'Moons', html: 'The two small moons, Phobos and Deimos, orbit close to the planet. Phobos completes more than two orbits during a Martian day.' }
      ]
    }
    if (this.title === 'Moon') {
      return [
        { heading: this.title, html: 'The <b>Moon</b> is the only natural satellite of <a href="/wiki/Earth">Earth</a>. It orbits at an average distance of 384,400 km. Its gravitational influence is the main driver of the tides on Earth.<a href="#cite_note-1">[1]</a>' },
        { heading: 'Formation', html: 'The prevailing theory is that the Earth–Moon system formed after a giant impact of a Mars-sized body named <a href="/wiki/Theia">Theia</a> with the proto-Earth. Debris from the impact collected in orbit around Earth.' },
        { heading: 'Physical characteristics', html: 'The Moon is a planetary-mass object with a differentiated rocky body. Its surface is marked by dark volcanic plains and bright, heavily cratered highlands.' },
        { heading: 'Surface', level: 2, html: 'The dark areas visible to the naked eye are called maria, from the Latin word for seas. They are vast pools of ancient basaltic lava.' }
      ]
    }
    if (this.title === 'Main Page') {
      return [{ heading: this.title, html: '<b>Welcome to Wikipedia</b>, the free encyclopedia that anyone can edit.' },
        { heading: 'From today’s featured article', html: '<a href="/wiki/Moon">The Moon</a> is the only natural satellite of Earth.' }]
    }
    return [{ heading: this.title, html: this.article.extract || this.article.description || '<b>' + this.title + '</b>' }]
  }

  image(): string {
    // TODO(data-layer) Resolve the full-size lead image from the page summary.
    if (!this.article.imageUrl && !this.article.thumbnail) {
      if (this.title === 'Earth') return 'https://upload.wikimedia.org/wikipedia/commons/9/97/The_Earth_seen_from_Apollo_17.jpg'
      if (this.title === 'Mars') return 'https://upload.wikimedia.org/wikipedia/commons/0/02/OSIRIS_Mars_true_color.jpg'
    }
    return this.article.imageUrl || this.article.thumbnail ||
      (this.title === 'Moon' ? 'https://upload.wikimedia.org/wikipedia/commons/e/e1/FullMoon2010.jpg' : '')
  }

  url(): string {
    return this.article.url || 'https://' + (this.article.languageCode || this.article.wikiSite || 'en') + '.wikipedia.org/wiki/' +
      encodeURIComponent(this.title.replace(/ /g, '_'))
  }

  back(): boolean {
    const last = this.history.pop()
    if (!last) return false
    this.forward = this.forward.concat([this.article])
    this.load(last)
    return true
  }

  next(): void {
    const last = this.forward[this.forward.length - 1]
    if (last) {
      this.history.push(this.article)
      this.forward = this.forward.slice(0, -1)
      this.load(last)
    }
  }

  enabled(id: number, loggedIn: boolean): boolean {
    return !this.error && (id !== 6 || loggedIn) &&
      (!this.article.mobileWeb || ![0, 1, 3, 4, 6, 13].includes(id))
  }

  icon(id: number): Resource {
    if (id === 0 && this.saved) return $r('app.media.ic_bookmark_white_24dp')
    if (id === 6 && this.watched) return $r('app.media.ic_star_24')
    if (id === 12 && this.article.locked) return $r('app.media.ic_edit_pencil_locked')
    return this.actions[id].icon
  }

  label(id: number): Resource {
    return id === 6 && this.watched ? $r('app.string.menu_page_unwatch') : this.actions[id].label
  }

  search(value: string): void {
    this.query = value
    this.cursor = 0
    const hits: number[] = []
    if (value) {
      this.sections.forEach((section: ArticleSection, index: number) => {
        const text = section.html.replace(/<[^>]+>/g, '').toLowerCase()
        let at = text.indexOf(value.toLowerCase())
        while (at >= 0) {
          hits.push(index)
          at = text.indexOf(value.toLowerCase(), at + value.length)
        }
      })
    }
    this.hits = hits
  }

  highlighted(index: number): string {
    const html = this.sections[index].html
    if (!this.query) return html
    const query = this.query.toLowerCase()
    return html.split(/(<[^>]+>)/g).map((chunk: string) => {
      if (chunk.startsWith('<')) return chunk
      let start = 0
      let at = chunk.toLowerCase().indexOf(query)
      let result = ''
      while (at >= 0) {
        result += chunk.slice(start, at) + '<mark>' + chunk.slice(at, at + query.length) + '</mark>'
        start = at + query.length
        at = chunk.toLowerCase().indexOf(query, start)
      }
      return result + chunk.slice(start)
    }).join('')
  }

  refresh(): void {
    // TODO(data-layer) Reload cached content and update the page load state.
    this.refreshing = true
    setTimeout(() => {
      this.refreshing = false
      this.error = ''
    }, 250)
  }

  define(term: string): void {
    this.definitionTerm = term
    this.definitionLoading = true
    // TODO(data-layer) Load Wiktionary definitions for the selected word and language.
    setTimeout(() => { this.definitionLoading = false }, 250)
  }
}
