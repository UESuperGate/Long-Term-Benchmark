'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/01_reading_challenge/canonical/transitions.json
 * against the real shipped Harmony full-client modules (`core/ReadingChallenge.ts` + `core/ProductProfile.ts`)
 * in both `later_ref` (final, reading_challenge enabled) and `first_version` (r/50566 base, reading_challenge gated off).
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
  'benchmark_projects/wikipedia-android/migrations/01_reading_challenge/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/wiki_01_reading_challenge_base_final_polarity_v1.json'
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
  FixedChallengeClock,
  StorageChallengePersistence,
  ReadingChallengeStore,
} = loadCore('ReadingChallenge');
const {
  capabilityEnabled,
  entryIdReachable,
  PRODUCT_CAPABILITIES,
  FIRST_VERSION_BLOCKED_ENTRY_IDS,
} = loadCore('ProductProfile');

// Assert untouched production product-profile gates in shipped Harmony client
const rcSpec = PRODUCT_CAPABILITIES.find(c => c.id === 'reading_challenge');
assert(rcSpec && rcSpec.inFirstVersion50566 === false, 'ProductProfile must mark reading_challenge absent in r/50566');
assert(FIRST_VERSION_BLOCKED_ENTRY_IDS.includes('reading-challenge'), 'reading-challenge must be blocked in first_version');
assert.equal(capabilityEnabled('reading_challenge', 'first_version'), false);
assert.equal(capabilityEnabled('reading_challenge', 'later_ref'), true);
assert.equal(entryIdReachable('reading-challenge', 'first_version'), false);
assert.equal(entryIdReachable('reading-challenge', 'later_ref'), true);

function createMemoryStorage(initialPrefs) {
  let raw = JSON.stringify({
    enrolled: initialPrefs.enrolled === true,
    streak: initialPrefs.streak || 0,
    lastReadDate: initialPrefs.lastReadDate || '',
    enrollmentDate: initialPrefs.enrollmentDate || '',
  });
  let writeCount = 0;
  return {
    async read() { return raw; },
    async write(v) { raw = v; writeCount += 1; },
    writes() { return writeCount; },
    parsed() { return JSON.parse(raw); },
  };
}

async function evaluateCase(c, profile) {
  const rcCapable = capabilityEnabled('reading_challenge', profile) && entryIdReachable('reading-challenge', profile);
  if (!rcCapable) {
    return {
      ok: false,
      observed: { profile, rcCapable: false, reason: 'gated_off_in_r50566' },
    };
  }

  const given = c.given || {};
  const initPrefs = Object.assign({}, given.preferences || {});
  const storage = createMemoryStorage(initPrefs);
  const persistence = new StorageChallengePersistence(storage);
  const clock = new FixedChallengeClock(given.clockDate);
  const emitted = [];
  const effects = {
    heartbeat() { emitted.push('heartbeat_requested'); },
    updateWidget() { emitted.push('widget_update_requested'); },
  };

  const store = new ReadingChallengeStore(clock, persistence, effects);
  await store.refresh();

  // Record writes from setup separately when checking unchanged persistence for final event
  for (const step of (c.setup || [])) {
    if (step.name === 'refreshChallengeSurface') {
      await store.refresh();
    } else if (step.name === 'enroll') {
      await store.enroll();
    } else if (step.name === 'openArticle') {
      await store.openArticle();
    } else {
      throw new Error('Unknown setup step: ' + step.name);
    }
  }

  // Clear setup emissions and snapshot writes before main event
  emitted.length = 0;
  const writesBeforeEvent = storage.writes();
  const prefsBeforeEvent = store.preferences();

  const ev = c.event;
  let state;
  if (ev.name === 'refreshChallengeSurface') {
    state = await store.refresh();
  } else if (ev.name === 'enroll') {
    state = await store.enroll();
  } else if (ev.name === 'openArticle') {
    state = await store.openArticle();
  } else {
    throw new Error('Unhandled event: ' + ev.name);
  }

  const afterPrefs = store.preferences();
  const expState = c.expected.state;
  const expPersist = c.expected.persistence || {};
  const expEffects = c.expected.effects || [];

  let ok =
    state.name === expState.name &&
    state.streak === expState.streak &&
    JSON.stringify(emitted) === JSON.stringify(expEffects);

  if (expPersist.unchanged === true) {
    ok = ok &&
      storage.writes() === writesBeforeEvent &&
      JSON.stringify(afterPrefs) === JSON.stringify(prefsBeforeEvent);
  }
  if (expPersist.enrolled !== undefined) ok = ok && afterPrefs.enrolled === expPersist.enrolled;
  if (expPersist.streak !== undefined) ok = ok && afterPrefs.streak === expPersist.streak;
  if (expPersist.lastReadDate !== undefined) {
    const actualDate = afterPrefs.lastReadDate === undefined ? null : afterPrefs.lastReadDate;
    ok = ok && actualDate === expPersist.lastReadDate;
  }
  if (expPersist.enrollmentDate !== undefined) {
    ok = ok && afterPrefs.enrollmentDate === expPersist.enrollmentDate;
  }

  return {
    ok,
    observed: {
      state,
      prefs: afterPrefs,
      emitted,
      writesDelta: storage.writes() - writesBeforeEvent,
    },
  };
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
    taskId: '01_reading_challenge',
    androidRefs: { base: 'r/50579', final: 'r/50585' },
    contractPath: 'benchmark_projects/wikipedia-android/migrations/01_reading_challenge/canonical/transitions.json',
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
