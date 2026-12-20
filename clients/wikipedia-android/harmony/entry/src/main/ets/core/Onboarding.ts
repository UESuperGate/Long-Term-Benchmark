// Adapted from Wikipedia Android 6a085362ecf74ff69a3abf689038ba2882976c07,
// InitialOnboardingFragment and values/strings.xml, Apache-2.0.
export const onboardingTitles:string[]=['The Free Encyclopedia\n…in over 300 languages','New ways to explore','Reading lists with sync','Data & Privacy'];
export const onboardingDescriptions:string[]=[
  'Read Wikipedia in your preferred languages.',
  'Dive down the Wikipedia rabbit hole with a constantly updating Explore feed. Customize the feed to your interests – whether it’s learning about historical events On this day, or rolling the dice with Random.',
  'You can make reading lists from articles you want to read later, even when you’re offline. Login to your Wikipedia account to sync your reading lists.',
  'We believe that you should not have to provide personal information to participate in the free knowledge movement. Learn more about our privacy policy and terms of use.'
];
// The upstream analytics sentence is omitted until that subsystem is ported.
export const onboardingLinks:Record<string,string>={
  privacy:'https://foundation.wikimedia.org/wiki/Special:MyLanguage/Privacy_policy',
  termsOfUse:'https://foundation.wikimedia.org/wiki/Special:MyLanguage/Terms_of_Use',
  about:'https://en.wikipedia.org/wiki/Wikipedia:About',
  offline:'https://www.mediawiki.org/wiki/Special:MyLanguage/Wikimedia_Apps/Android_FAQ#Offline_reading_and_data'
};
