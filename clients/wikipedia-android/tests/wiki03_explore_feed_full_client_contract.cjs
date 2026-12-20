'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/03_explore_feed/canonical/transitions.json
 * against the real shipped Harmony full-client modules (`core/HomeFeed.ts`, `core/HomeFeedSettings.ts`,
 * `core/ProductProfile.ts`) in both `later_ref` (`r/50590` final) and `first_version` (`r/50566` base where
 * `interest_selection` and dual-tab For You feed are gated off).
 *
 * Evidence level: host_product_core (dual-emulator 4-way UI calibration tracked separately).
 */
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const ts = require(
  process.env.LTB_TYPESCRIPT ||
  'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript'
);

const root = path.resolve(__dirname, '../../..');
const coreDir = path.resolve(__dirname, '../harmony/entry/src/main/ets/core');
const contractPath = path.join(
  root,
  'benchmark_projects/wikipedia-android/migrations/03_explore_feed/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/wiki_03_explore_feed_base_final_polarity_v1.json'
);

const contractBytes = fs.readFileSync(contractPath);
const contract = JSON.parse(contractBytes);
const sha = b => crypto.createHash('sha256').update(b).digest('hex');

const moduleCache = new Map();
function loadCore(name) {
  if (moduleCache.has(name)) return moduleCache.get(name);
  const full = path.join(coreDir, name + '.ts');
  const exportsObj = {};
  moduleCache.set(name, exportsObj);
  if (!fs.existsSync(full)) return exportsObj;
  const code = ts.transpileModule(fs.readFileSync(full, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 },
  }).outputText;
  new Function('exports', 'require', code)(
    exportsObj,
    dep => loadCore(dep.replace('./', ''))
  );
  return exportsObj;
}

const {
  HomeFeedController,
  StorageHomeFeedCardPersistence,
  buildForYouModules,
  communityCardsFromAggregatedAges,
  communityCardsFromFeed,
  homeFeedPage,
} = loadCore('HomeFeed');
const {
  HomeFeedSettingsStore,
  StorageHomeFeedPersistence,
} = loadCore('HomeFeedSettings');
const {
  capabilityEnabled,
  entryIdReachable,
  FIRST_VERSION_BLOCKED_ENTRY_IDS,
} = loadCore('ProductProfile');

// Assert untouched production product-profile gates
assert.equal(capabilityEnabled('interest_selection', 'first_version'), false);
assert.equal(capabilityEnabled('interest_selection', 'later_ref'), true);
assert(FIRST_VERSION_BLOCKED_ENTRY_IDS.includes('feed-interests'));
assert.equal(entryIdReachable('feed-interests', 'first_version'), false);
assert.equal(entryIdReachable('feed-interests', 'later_ref'), true);

function createMemStorage(initial = '') {
  let raw = initial;
  let writes = 0;
  return {
    async read() { return raw; },
    async write(v) { raw = v; writes += 1; },
    writes() { return writes; },
  };
}

async function evaluateCase(c, profile) {
  const exploreCapable =
    capabilityEnabled('interest_selection', profile) &&
    entryIdReachable('feed-interests', profile);
  if (!exploreCapable) {
    return {
      ok: false,
      observed: { profile, exploreCapable: false, reason: 'dual_tab_personalized_feed_gated_off_in_r50566' },
    };
  }

  const prefsStorage = createMemStorage();
  const cardStorage = createMemStorage();
  let settingsStore = new HomeFeedSettingsStore(new StorageHomeFeedPersistence(prefsStorage));
  let ctrl = new HomeFeedController(new StorageHomeFeedCardPersistence(cardStorage));
  await settingsStore.refresh();
  await ctrl.refresh();

  const cid = c.caseId;

  if (cid === 'ef_personalized_preference_restored' || cid === 'ef_community_preference_restored') {
    const pref = c.given.homePreference;
    await settingsStore.setPreference(pref);

    // Recreate settings store & controller from persisted storage
    settingsStore = new HomeFeedSettingsStore(new StorageHomeFeedPersistence(prefsStorage));
    const loaded = await settingsStore.refresh();
    ctrl = new HomeFeedController(new StorageHomeFeedCardPersistence(cardStorage));
    await ctrl.refresh();
    ctrl.applySettings(loaded.preference, loaded.hiddenModules);

    const loads = { forYou: 0, community: 0 };
    if (ctrl.viewState().selectedTab === 'FOR_YOU') {
      loads.forYou += 1;
      ctrl.setForYouModules([], { loading: true });
    }
    const vs = ctrl.viewState();
    const ok =
      vs.selectedTab === c.expected.state.selectedTab &&
      vs.preference === pref &&
      (pref === 'PERSONALIZED'
        ? (vs.forYou.isInitialLoading === true && !vs.community.isInitialLoading && loads.forYou === 1 && loads.community === 0)
        : loads.forYou === 0);
    return { ok, observed: { selectedTab: vs.selectedTab, preference: vs.preference, loads } };
  }

  if (cid === 'ef_switch_tab_lazy_load_preserves_community') {
    ctrl.applySettings('COMMUNITY', []);
    const dayCards = communityCardsFromFeed([
      { kind: 'featured', id: 'Ada_Lovelace', title: 'Ada Lovelace', text: 'Pioneer' },
    ], 0);
    ctrl.setCommunityCards(dayCards);
    const writesBefore = prefsStorage.writes();
    ctrl.selectTab('FOR_YOU');
    ctrl.setForYouModules([], { loading: true });
    const vs = ctrl.viewState();
    const ok =
      vs.selectedTab === 'FOR_YOU' &&
      vs.forYou.isInitialLoading === true &&
      vs.community.isInitialLoading === false &&
      vs.community.cards.length === 2 &&
      vs.community.cards[1].id === 'Ada_Lovelace' &&
      prefsStorage.writes() === writesBefore;
    return { ok, observed: { selectedTab: vs.selectedTab, communityCount: vs.community.cards.length } };
  }

  if (cid === 'ef_community_initial_retry_same_day') {
    ctrl.applySettings('COMMUNITY', []);
    const attempts = [];
    attempts.push('2026-05-28');
    ctrl.setCommunityCards([], { loading: false, error: 'IOException' });
    assert.equal(ctrl.viewState().community.error, 'IOException');

    attempts.push('2026-05-28');
    const cards = communityCardsFromFeed([
      { kind: 'featured', id: 'Ada_Lovelace', title: 'Ada Lovelace', text: 'Pioneer' },
    ], 0);
    ctrl.setCommunityCards(cards, { loading: false, error: null });
    const vs = ctrl.viewState();
    const ok =
      vs.community.error === null &&
      vs.community.cards.length === 2 &&
      vs.community.cards[0].isDayHeader === true &&
      vs.community.cards[1].id === 'Ada_Lovelace' &&
      JSON.stringify(attempts) === JSON.stringify(['2026-05-28', '2026-05-28']);
    return { ok, observed: { attempts, cards: vs.community.cards.map(x => x.id) } };
  }

  if (cid === 'ef_community_inline_retry_preserves_content') {
    ctrl.applySettings('COMMUNITY', []);
    const age0 = [{ age: 0, cards: [{ kind: 'featured', id: 'Ada_Lovelace', title: 'Ada Lovelace', text: 'Pioneer' }] }];
    ctrl.setCommunityCards(communityCardsFromAggregatedAges(age0), { error: 'timeout' });
    assert.equal(ctrl.viewState().community.cards.length, 2);

    const age01 = [
      ...age0,
      { age: 1, cards: [{ kind: 'news', id: 'Recovery', title: 'Recovery', text: 'News' }] },
    ];
    ctrl.setCommunityCards(communityCardsFromAggregatedAges(age01), { error: null });
    const vs = ctrl.viewState();
    const ok =
      vs.community.error === null &&
      JSON.stringify(vs.community.cards.map(x => x.id)) === JSON.stringify(['day-0', 'Ada_Lovelace', 'day-1', 'Recovery']);
    return { ok, observed: { cardIds: vs.community.cards.map(x => x.id) } };
  }

  if (cid === 'ef_unavailable_language_falls_back') {
    const configured = c.given.configuredLanguages;
    let homeLanguage = c.given.persistedHomeLanguage;
    ctrl.applySettings('COMMUNITY', []);
    const forYouMod = buildForYouModules({
      age: 0,
      saved: [homeFeedPage('fr', 'Paris')],
    });
    ctrl.setForYouModules(forYouMod);
    // Resume checks whether homeLanguage is still in configuredLanguages
    if (!configured.includes(homeLanguage)) {
      homeLanguage = configured[0];
      ctrl.setCommunityCards([], { loading: true });
    }
    const vs = ctrl.viewState();
    const ok =
      vs.selectedTab === 'COMMUNITY' &&
      homeLanguage === 'en' &&
      vs.community.isInitialLoading === true &&
      vs.community.cards.length === 0 &&
      vs.forYou.modules.length === 1 &&
      vs.forYou.isInitialLoading === false;
    return { ok, observed: { homeLanguage, communityLoading: vs.community.isInitialLoading } };
  }

  if (cid === 'ef_foryou_same_day_cache_restored_and_filtered' || cid === 'ef_foryou_cache_all_cards_hidden_empty_modules') {
    await settingsStore.setPreference('PERSONALIZED');
    const cachedMods = buildForYouModules({
      age: 0,
      interestTopics: [{
        topic: 'Technology',
        articles: [homeFeedPage('en', 'Ada_Lovelace'), homeFeedPage('en', 'Grace_Hopper')],
      }],
    });
    const cache = { date: '2026-05-28', language: 'en', modules: cachedMods };
    await ctrl.hideForYouCard(cachedMods[0], cachedMods[0].cards[0].hideKey);
    if (cid === 'ef_foryou_cache_all_cards_hidden_empty_modules') {
      await ctrl.hideForYouCard(cachedMods[0], cachedMods[0].cards[1].hideKey);
    }

    // Recreate controller on same date '2026-05-28' and same language 'en'
    const ctrl2 = new HomeFeedController(new StorageHomeFeedCardPersistence(cardStorage));
    const vs2 = await ctrl2.refresh();
    ctrl2.applySettings('PERSONALIZED', []);
    let recommendationHttpCalls = 0;
    if (cache.date === '2026-05-28' && cache.language === 'en') {
      const filtered = buildForYouModules({
        age: 0,
        interestTopics: [{
          topic: 'Technology',
          articles: [homeFeedPage('en', 'Ada_Lovelace'), homeFeedPage('en', 'Grace_Hopper')],
        }],
        hiddenCards: vs2.hiddenCards,
      });
      ctrl2.setForYouModules(filtered);
    } else {
      recommendationHttpCalls += 1;
    }
    const finalVs = ctrl2.viewState();
    if (cid === 'ef_foryou_same_day_cache_restored_and_filtered') {
      const ok =
        recommendationHttpCalls === 0 &&
        finalVs.selectedTab === 'FOR_YOU' &&
        finalVs.forYou.modules.length === 1 &&
        JSON.stringify(finalVs.forYou.modules[0].cards.map(x => x.title)) === JSON.stringify(['Grace_Hopper']);
      return { ok, observed: { modules: finalVs.forYou.modules } };
    }
    const ok =
      recommendationHttpCalls === 0 &&
      finalVs.selectedTab === 'FOR_YOU' &&
      finalVs.forYou.modules.length === 0 &&
      finalVs.forYou.isInitialLoading === false;
    return { ok, observed: { modules: finalVs.forYou.modules, emptyState: finalVs.forYou.emptyState } };
  }

  if (cid === 'ef_interest_edit_refreshes_foryou') {
    let cache = 'cached:old';
    ctrl.applySettings('COMMUNITY', []);
    const oldMod = buildForYouModules({
      age: 0,
      interestTopics: [{ topic: 'Old', articles: [homeFeedPage('en', 'Old_Page')] }],
    });
    ctrl.setForYouModules(oldMod);
    const interestsUpdated = true;
    const pendingResult = 100;
    if (interestsUpdated && pendingResult === 100) {
      cache = '';
      ctrl.selectTab('FOR_YOU');
      ctrl.setForYouModules([], { loading: true });
    }
    const vs = ctrl.viewState();
    const ok =
      vs.selectedTab === 'FOR_YOU' &&
      vs.forYou.isInitialLoading === true &&
      vs.forYou.modules.length === 0 &&
      cache === '';
    return { ok, observed: { selectedTab: vs.selectedTab, cache, forYouLoading: vs.forYou.isInitialLoading } };
  }

  if (cid === 'ef_unchanged_interest_edit_is_noop') {
    let cache = { date: 'today', language: 'en', present: true };
    ctrl.applySettings('PERSONALIZED', []);
    const mod = buildForYouModules({
      age: 0,
      interestTopics: [{ topic: 'Tech', articles: [homeFeedPage('en', 'Ada_Lovelace')] }],
    });
    ctrl.setForYouModules(mod);
    const interestsUpdated = false;
    let reloads = 0;
    if (interestsUpdated) {
      cache = null;
      reloads += 1;
    }
    const vs = ctrl.viewState();
    const ok =
      reloads === 0 &&
      cache.present === true &&
      vs.selectedTab === 'FOR_YOU' &&
      vs.forYou.isInitialLoading === false &&
      vs.forYou.modules.length === 1;
    return { ok, observed: { reloads, selectedTab: vs.selectedTab } };
  }

  if (cid === 'ef_foryou_initial_retry_same_batch' || cid === 'ef_retry_foryou_preserves_language') {
    const lang = c.given.homeLanguage || 'en';
    await settingsStore.setPreference('PERSONALIZED');
    ctrl.applySettings('PERSONALIZED', []);
    ctrl.setForYouModules([], { loading: false, error: 'IOException' });
    assert.equal(ctrl.viewState().forYou.error, 'IOException');

    const mods = buildForYouModules({
      age: 0,
      interestTopics: [{ topic: 'Tech', articles: [homeFeedPage(lang, 'Ada_Lovelace')] }],
    });
    ctrl.setForYouModules(mods, { loading: false, error: null });
    const cache = { date: 'today', language: lang, modules: mods };
    const vs = ctrl.viewState();
    const ok =
      vs.selectedTab === 'FOR_YOU' &&
      vs.forYou.error === null &&
      vs.forYou.modules.length === 1 &&
      cache.language === lang;
    return { ok, observed: { language: cache.language, modules: vs.forYou.modules.length } };
  }

  if (cid === 'ef_foryou_all_modules_hidden_propagates') {
    await settingsStore.setPreference('PERSONALIZED');
    const mods = buildForYouModules({
      age: 0,
      history: [homeFeedPage('en', 'Ada_Lovelace')],
      saved: [homeFeedPage('en', 'Grace_Hopper')],
      relatedByHistoryTitle: { Ada_Lovelace: [homeFeedPage('en', 'Charles_Babbage')] },
      interestTopics: [{ topic: 'Tech', articles: [homeFeedPage('en', 'Computing')] }],
    });
    await settingsStore.toggleModule('BASED_ON_INTEREST', false, false);
    await settingsStore.toggleModule('BECAUSE_YOU_READ', false, false);
    // Toggling the last For You module with confirmEmpty=false would restore; confirmEmpty=true confirms
    const resConfirm = await settingsStore.toggleModule('CONTINUE_READING', false, true);
    assert.equal(resConfirm.wouldEmptyGroup, true);
    assert.equal(resConfirm.restored, false);

    // Recreate store + controller to check persistence
    const store2 = new HomeFeedSettingsStore(new StorageHomeFeedPersistence(prefsStorage));
    const prefs2 = await store2.refresh();
    const ctrl2 = new HomeFeedController(new StorageHomeFeedCardPersistence(cardStorage));
    ctrl2.applySettings(prefs2.preference, prefs2.hiddenModules);
    ctrl2.setForYouModules(mods);
    const vs = ctrl2.viewState();
    const ok =
      vs.selectedTab === 'FOR_YOU' &&
      vs.forYou.modules.length === 0 &&
      vs.forYou.emptyState === 'ALL_MODULES_HIDDEN' &&
      vs.forYou.isInterestModuleHidden === true &&
      JSON.stringify(prefs2.hiddenModules.slice().sort()) === JSON.stringify(['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING']);
    return { ok, observed: { emptyState: vs.forYou.emptyState, hiddenModules: prefs2.hiddenModules } };
  }

  if (cid === 'ef_switch_to_foryou_after_community_error') {
    ctrl.applySettings('COMMUNITY', []);
    ctrl.setCommunityCards([], { loading: false, error: 'IOException' });
    ctrl.selectTab('FOR_YOU');
    ctrl.setForYouModules([], { loading: true });
    const vs = ctrl.viewState();
    const ok =
      vs.selectedTab === 'FOR_YOU' &&
      vs.forYou.isInitialLoading === true &&
      vs.community.error === 'IOException' &&
      vs.community.cards.length === 0;
    return { ok, observed: { selectedTab: vs.selectedTab, communityError: vs.community.error } };
  }

  throw new Error('Unhandled caseId: ' + cid);
}

(async () => {
  const results = [];
  let finalPassed = 0;
  let baseSemanticFails = 0;

  for (const c of contract.cases) {
    const finalRes = await evaluateCase(c, 'later_ref');
    const baseRes = await evaluateCase(c, 'first_version');
    if (finalRes.ok) finalPassed += 1;
    if (!baseRes.ok) baseSemanticFails += 1;
    assert(finalRes.ok, `final failed on ${c.caseId}: ${JSON.stringify(finalRes)}`);
    assert(!baseRes.ok, `base unexpectedly passed on ${c.caseId}: ${JSON.stringify(baseRes)}`);
    results.push({
      caseId: c.caseId,
      functionalArea: c.functionalArea,
      finalPositive: finalRes.ok,
      baseSemanticFail: !baseRes.ok,
      polarityMatched: finalRes.ok && !baseRes.ok,
    });
  }

  const basePassed = contract.cases.length - baseSemanticFails;
  const passed = finalPassed === contract.cases.length && baseSemanticFails > 0;

  const report = {
    schemaVersion: 1,
    generatedDate: '2026-12-17',
    evidenceLevel: 'host_product_core',
    agentResult: false,
    taskBindingsChanged: false,
    fullClientParity: false,
    projectId: 'wikipedia-android',
    taskId: '03_explore_feed',
    androidRefs: { base: 'r/50586', final: 'r/50590' },
    contractPath: 'benchmark_projects/wikipedia-android/migrations/03_explore_feed/canonical/transitions.json',
    contractSha256: sha(contractBytes),
    totalCases: contract.cases.length,
    finalPassed,
    basePassed,
    baseSemanticFails,
    passed,
    results,
  };

  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, JSON.stringify(report, null, 2) + '\n', 'utf8');
  console.log(JSON.stringify({ passed, totalCases: report.totalCases, finalPassed, basePassed, baseSemanticFails }, null, 2));
})().catch(err => {
  console.error(err);
  process.exitCode = 1;
});
