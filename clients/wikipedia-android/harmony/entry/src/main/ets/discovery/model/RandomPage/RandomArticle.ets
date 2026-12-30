export interface RandomArgs {
  wikiSite?: string
  invokeSource?: string
}

export interface RandomArticle {
  text: string
  displayText: string
  description: string
  extract: string
  thumbUrl: string
  wikiSite: string
}

// TODO(data-layer) Android app/src/test/res/raw response fixtures.
export function previews(site: string): RandomArticle[] {
  return [
    {
      text: "From The Doctor to my son Thomas",
      displayText: "From The Doctor to my son Thomas",
      description: "viral video recorded by actor Peter Capaldi",
      extract: "\"From The Doctor to my son Thomas\" is a viral video recorded by actor Peter Capaldi and sent to Thomas Goodall, an autistic nine-year-old boy in England, to console the child over grief from the death of Goodall's grandmother. Capaldi filmed the 42-second video in character as the 12th incarnation of The Doctor in the BBC science-fiction series Doctor Who. Capaldi's message had a positive effect on Thomas; his father said that the boy smiled for the first time since learning of his grandmother's death, and gained the courage to go to her funeral.",
      thumbUrl: "https://upload.wikimedia.org/wikipedia/en/thumb/b/b0/From_The_Doctor_to_my_son_Thomas.jpg/320px-From_The_Doctor_to_my_son_Thomas.jpg",
      wikiSite: site
    },
    {
      text: "Moscow",
      displayText: "Moscow",
      description: "Capital and largest city of Russia",
      extract: "Moscow is the capital and largest city of Russia. The city stands on the Moskva River in Central Russia, with a population estimated at 12.4 million residents within the city limits, while over 17 million residents in the urban area, and over 20 million residents in the Moscow Metropolitan Area. The city covers an area of 2,511 square kilometres (970 sq mi), while the urban area covers 5,891 square kilometres (2,275 sq mi), and the metropolitan area covers over 26,000 square kilometres (10,000 sq mi). Moscow is among the world's largest cities, being the largest city entirely in Europe, the largest urban area in Europe, the largest metropolitan area in Europe, and the largest city by land area on the European continent.",
      thumbUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/2/23/Spasskaya_Tower_and_the_St._Basil%27s_Cathedral.jpg/320px-Spasskaya_Tower_and_the_St._Basil%27s_Cathedral.jpg",
      wikiSite: site
    },
    {
      text: "Fermat's Last Theorem",
      displayText: "Fermat's Last Theorem",
      description: "theorem in number theory",
      extract: "In number theory, Fermat's Last Theorem states that no three positive integers a, b, and c satisfy the equation an + bn = cn for any integer value of n greater than 2. The cases n = 1 and n = 2 have been known to have infinitely many solutions since antiquity.",
      thumbUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/Diophantus-II-8-Fermat.jpg/203px-Diophantus-II-8-Fermat.jpg",
      wikiSite: site
    },
  ]
}
