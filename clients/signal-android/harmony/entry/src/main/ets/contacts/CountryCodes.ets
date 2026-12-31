export interface Country {
  name: string;
  countryCode: number;
  emoji: string;
}

const COUNTRIES: Country[] = [
  { name: 'United States', countryCode: 1, emoji: '🇺🇸' },
  { name: 'China', countryCode: 86, emoji: '🇨🇳' },
  { name: 'United Kingdom', countryCode: 44, emoji: '🇬🇧' },
  { name: 'Germany', countryCode: 49, emoji: '🇩🇪' },
  { name: 'France', countryCode: 33, emoji: '🇫🇷' },
  { name: 'India', countryCode: 91, emoji: '🇮🇳' },
  { name: 'Japan', countryCode: 81, emoji: '🇯🇵' },
  { name: 'Canada', countryCode: 1, emoji: '🇨🇦' },
  { name: 'Australia', countryCode: 61, emoji: '🇦🇺' },
  { name: 'Brazil', countryCode: 55, emoji: '🇧🇷' },
];

export class CountryCodes {
  static all(): Country[] {
    return COUNTRIES;
  }

  static defaultCountry(): Country {
    return COUNTRIES[0];
  }

  static filterCountries(query: string): Country[] {
    if (query.length === 0) {
      return [];
    }
    const normalized = query.trim();
    return COUNTRIES.filter((country: Country) => {
      return country.name.toLowerCase().includes(normalized.toLowerCase()) ||
        country.countryCode.toString().includes(normalized.replace('+', '')) ||
        (normalized.toLowerCase() === 'usa' && country.name === 'United States');
    });
  }
}