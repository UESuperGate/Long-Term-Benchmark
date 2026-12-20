import {
  CommunityCardItem,
  ForYouModuleItem,
  ForYouModuleKind
} from './HomeFeed';

/**
 * r/50590 scoped Compose module UI application body (app/feed remainder).
 * Ports ForYouModulePager paging, CommunityModuleContainer grouping,
 * FeaturedArticle / News / TopRead / OnThisDay / FeaturedImage chrome, and
 * multi-age HomeScreen day sections — not full Material HomeScreen /
 * HorizontalPager animation / Places / announcements parity.
 */

export type CommunityChromeKind =
  | 'FEATURED_ARTICLE'
  | 'NEWS'
  | 'TOP_READ'
  | 'ON_THIS_DAY'
  | 'FEATURED_IMAGE';

const COMMUNITY_TITLES: Record<string, string> = {
  FEATURED_ARTICLE: 'Featured article',
  NEWS: 'In the news',
  TOP_READ: 'Top read',
  ON_THIS_DAY: 'On this day',
  FEATURED_IMAGE: 'Picture of the day'
};

const FOR_YOU_TITLES: Record<ForYouModuleKind, string> = {
  BASED_ON_INTEREST: 'Based on your interests',
  BECAUSE_YOU_READ: 'Because you read',
  CONTINUE_READING: 'Continue reading'
};

export function communityModuleTitle(moduleKey: string): string {
  return COMMUNITY_TITLES[moduleKey] || moduleKey;
}

export function forYouModuleTitle(kind: ForYouModuleKind): string {
  return FOR_YOU_TITLES[kind] || kind;
}

export interface ForYouPagerState {
  modules: ForYouModuleItem[];
  pageIndex: number;
}

export function createForYouPager(modules: ForYouModuleItem[]): ForYouPagerState {
  const list = (modules || []).filter((module) => module && module.cards && module.cards.length > 0);
  return { modules: list, pageIndex: list.length ? 0 : -1 };
}

export function forYouPagerPageCount(state: ForYouPagerState): number {
  return state.modules.length;
}

export function forYouPagerCurrent(state: ForYouPagerState): ForYouModuleItem | null {
  if (state.pageIndex < 0 || state.pageIndex >= state.modules.length) return null;
  return state.modules[state.pageIndex];
}

export function forYouPagerSelect(state: ForYouPagerState, index: number): ForYouPagerState {
  if (!state.modules.length) return { modules: [], pageIndex: -1 };
  const clamped = Math.max(0, Math.min(index | 0, state.modules.length - 1));
  return { modules: state.modules, pageIndex: clamped };
}

export function forYouPagerNext(state: ForYouPagerState): ForYouPagerState {
  if (!state.modules.length) return state;
  return forYouPagerSelect(state, state.pageIndex + 1);
}

export function forYouPagerPrev(state: ForYouPagerState): ForYouPagerState {
  if (!state.modules.length) return state;
  return forYouPagerSelect(state, state.pageIndex - 1);
}

export function forYouPagerIndicator(state: ForYouPagerState): string {
  const count = forYouPagerPageCount(state);
  if (count === 0) return '0/0';
  return (state.pageIndex + 1) + '/' + count;
}

export interface CommunityModuleGroup {
  moduleKey: string;
  title: string;
  age: number;
  cards: CommunityCardItem[];
}

/**
 * Group non-header community cards into module containers (one per moduleKey+age),
 * mirroring CommunityModuleContainer sectioning in the Compose Home feed.
 */
export function communityModuleContainers(cards: CommunityCardItem[]): CommunityModuleGroup[] {
  const groups: CommunityModuleGroup[] = [];
  const indexByKey = new Map<string, number>();
  (cards || []).forEach((card) => {
    if (!card || card.isDayHeader) return;
    const moduleKey = card.moduleKey || '';
    if (!moduleKey) return;
    const identity = moduleKey + '@' + (card.age | 0);
    let index = indexByKey.get(identity);
    if (index === undefined) {
      index = groups.length;
      indexByKey.set(identity, index);
      groups.push({
        moduleKey,
        title: communityModuleTitle(moduleKey),
        age: card.age | 0,
        cards: []
      });
    }
    groups[index].cards.push(card);
  });
  return groups;
}

export interface ModuleChromeView {
  kind: string;
  title: string;
  subtitle: string;
  cardIds: string[];
  primaryText: string;
}

export function featuredArticleModule(card: CommunityCardItem | null | undefined): ModuleChromeView | null {
  if (!card || card.moduleKey !== 'FEATURED_ARTICLE') return null;
  return {
    kind: 'FEATURED_ARTICLE',
    title: communityModuleTitle('FEATURED_ARTICLE'),
    subtitle: card.title || '',
    cardIds: [card.id],
    primaryText: card.text || ''
  };
}

export function newsModule(cards: CommunityCardItem[]): ModuleChromeView | null {
  const items = (cards || []).filter((card) => card.moduleKey === 'NEWS' && !card.isDayHeader);
  if (!items.length) return null;
  return {
    kind: 'NEWS',
    title: communityModuleTitle('NEWS'),
    subtitle: items.length + (items.length === 1 ? ' story' : ' stories'),
    cardIds: items.map((card) => card.id),
    primaryText: items.map((card) => card.title || card.text || '').filter(Boolean).join(' · ')
  };
}

export function topReadModule(cards: CommunityCardItem[]): ModuleChromeView | null {
  const items = (cards || []).filter((card) => card.moduleKey === 'TOP_READ' && !card.isDayHeader);
  if (!items.length) return null;
  return {
    kind: 'TOP_READ',
    title: communityModuleTitle('TOP_READ'),
    subtitle: items.length + (items.length === 1 ? ' article' : ' articles'),
    cardIds: items.map((card) => card.id),
    primaryText: items.map((card) => card.title || '').filter(Boolean).join(' · ')
  };
}

export function onThisDayModule(cards: CommunityCardItem[]): ModuleChromeView | null {
  const items = (cards || []).filter((card) => card.moduleKey === 'ON_THIS_DAY' && !card.isDayHeader);
  if (!items.length) return null;
  return {
    kind: 'ON_THIS_DAY',
    title: communityModuleTitle('ON_THIS_DAY'),
    subtitle: items.length + (items.length === 1 ? ' event' : ' events'),
    cardIds: items.map((card) => card.id),
    primaryText: items.map((card) => card.text || card.title || '').filter(Boolean).join(' · ')
  };
}

export function featuredImageModule(card: CommunityCardItem | null | undefined): ModuleChromeView | null {
  if (!card || card.moduleKey !== 'FEATURED_IMAGE') return null;
  return {
    kind: 'FEATURED_IMAGE',
    title: communityModuleTitle('FEATURED_IMAGE'),
    subtitle: card.title || '',
    cardIds: [card.id],
    primaryText: card.text || ''
  };
}

export function moduleChromeForGroup(group: CommunityModuleGroup): ModuleChromeView {
  if (group.moduleKey === 'FEATURED_ARTICLE') {
    return featuredArticleModule(group.cards[0]) || {
      kind: group.moduleKey,
      title: group.title,
      subtitle: '',
      cardIds: group.cards.map((card) => card.id),
      primaryText: ''
    };
  }
  if (group.moduleKey === 'NEWS') {
    return newsModule(group.cards) || {
      kind: group.moduleKey,
      title: group.title,
      subtitle: '',
      cardIds: [],
      primaryText: ''
    };
  }
  if (group.moduleKey === 'TOP_READ') {
    return topReadModule(group.cards) || {
      kind: group.moduleKey,
      title: group.title,
      subtitle: '',
      cardIds: [],
      primaryText: ''
    };
  }
  if (group.moduleKey === 'ON_THIS_DAY') {
    return onThisDayModule(group.cards) || {
      kind: group.moduleKey,
      title: group.title,
      subtitle: '',
      cardIds: [],
      primaryText: ''
    };
  }
  if (group.moduleKey === 'FEATURED_IMAGE') {
    return featuredImageModule(group.cards[0]) || {
      kind: group.moduleKey,
      title: group.title,
      subtitle: '',
      cardIds: group.cards.map((card) => card.id),
      primaryText: ''
    };
  }
  return {
    kind: group.moduleKey,
    title: group.title,
    subtitle: group.cards.length + (group.cards.length === 1 ? ' card' : ' cards'),
    cardIds: group.cards.map((card) => card.id),
    primaryText: group.cards.map((card) => card.title || card.text || '').filter(Boolean).join(' · ')
  };
}

/** Scoped HomeScreen day label (Android day header row). */
export function homeScreenDayLabel(age: number): string {
  const value = age | 0;
  return value === 0 ? 'Today' : 'Day −' + value;
}

export interface HomeScreenDaySection {
  age: number;
  dayLabel: string;
  groups: CommunityModuleGroup[];
  chrome: ModuleChromeView[];
}

/**
 * Partition Community cards into age-ordered HomeScreen day sections with
 * module containers + chrome. Scoped Material Home chrome — not full Compose.
 */
export function homeScreenCommunitySections(cards: CommunityCardItem[]): HomeScreenDaySection[] {
  const ages: number[] = [];
  (cards || []).forEach((card) => {
    if (!card || card.isDayHeader) return;
    if (ages.indexOf(card.age | 0) < 0) ages.push(card.age | 0);
  });
  ages.sort((a, b) => a - b);
  return ages.map((age) => {
    const ageCards = (cards || []).filter((card) => (card.age | 0) === age);
    const groups = communityModuleContainers(ageCards);
    return {
      age,
      dayLabel: homeScreenDayLabel(age),
      groups,
      chrome: groups.map((group) => moduleChromeForGroup(group))
    };
  });
}
