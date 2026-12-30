export interface OnThisDayGameEvent {
  year: number
  text: string
  thumbnailUrl: string
}

export interface OnThisDayGameQuestion {
  first: OnThisDayGameEvent
  second: OnThisDayGameEvent
}

// TODO(data-layer) Fixture events are replaced by OnThisDayGameProvider for the selected date.
export const mockOnThisDayGameQuestions: OnThisDayGameQuestion[] = [
  {
    "first": {
      "year": 1983,
      "text": "As the military dictatorship came to an end, Argentina's first democratic election in a decade resulted in Raúl Alfonsín (pictured) being elected President of Argentina.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/1/1a/Flag_of_Argentina.svg/320px-Flag_of_Argentina.svg.png"
    },
    "second": {
      "year": 2015,
      "text": "Sixty-four people are killed and more than 147 injuries after a fire in a nightclub in the Romanian capital Bucharest.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/en/thumb/1/18/Colectiv_foc.png/320px-Colectiv_foc.png"
    }
  },
  {
    "first": {
      "year": 2014,
      "text": "Sweden is the first European Union member state to officially recognize the State of Palestine.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/en/thumb/4/4c/Flag_of_Sweden.svg/320px-Flag_of_Sweden.svg.png"
    },
    "second": {
      "year": 1961,
      "text": "The Soviet hydrogen bomb Tsar Bomba, the largest nuclear weapon ever detonated, was set off over Novaya Zemlya in the Arctic Ocean as a test.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/en/thumb/c/c9/Tsar_photo11.jpg/320px-Tsar_photo11.jpg"
    }
  },
  {
    "first": {
      "year": 1918,
      "text": "The Armistice of Mudros was signed in Moudros in the Lesbos Prefecture, Greece, ending the hostilities in the Middle-Eastern theatre of World War I, and paving the way for the occupation of Constantinople and the subsequent partitioning of the Ottoman Empire.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/5/5f/Agamemnon_at_Mudros.jpg/320px-Agamemnon_at_Mudros.jpg"
    },
    "second": {
      "year": 2005,
      "text": "The rebuilt Dresden Frauenkirche (destroyed in the firebombing of Dresden during World War II) is reconsecrated after a thirteen-year rebuilding project.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/7/7a/Frauenkirche_bei_Nacht.jpg/213px-Frauenkirche_bei_Nacht.jpg"
    }
  },
  {
    "first": {
      "year": 1995,
      "text": "Quebec citizens narrowly vote (50.58% to 49.42%) in favour of remaining a province of Canada in their second referendum on national sovereignty.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/5/5f/Flag_of_Quebec.svg/320px-Flag_of_Quebec.svg.png"
    },
    "second": {
      "year": 1888,
      "text": "King Lobengula of Matabeleland granted the Rudd Concession to agents of Cecil Rhodes, setting in motion the creation of the British South Africa Company.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/6/63/Lobengula-image.jpg/227px-Lobengula-image.jpg"
    }
  },
  {
    "first": {
      "year": 1806,
      "text": "War of the Fourth Coalition: Believing they were massively outnumbered, the 5,300-man German garrison at Stettin, Prussia (now Szczecin, Poland), surrendered to a much smaller French force without a fight.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/6/63/Charles_Meynier_-_Napoleon_in_Berlin.png/320px-Charles_Meynier_-_Napoleon_in_Berlin.png"
    },
    "second": {
      "year": 1993,
      "text": "The Troubles: Loyalists carry out a mass shooting at a Halloween party in Greysteel, Northern Ireland, killing eight civilians, six Catholics and two Protestants.",
      "thumbnailUrl": "https://upload.wikimedia.org/wikipedia/commons/thumb/6/63/Ireland-Capitals.PNG/251px-Ireland-Capitals.PNG"
    }
  }
]
