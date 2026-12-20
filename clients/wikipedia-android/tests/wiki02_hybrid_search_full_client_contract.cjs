'use strict';
/**
 * Evaluates all 14 cases of benchmark_projects/wikipedia-android/migrations/02_hybrid_search/canonical/transitions.json
 * against the real shipped Harmony full-client modules (`core/HybridSearch.ts` + `core/ProductProfile.ts`)
 * in both `later_ref` (final, hybrid_search enabled) and `first_version` (r/50566 base, hybrid_search gated off).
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
  'benchmark_projects/wikipedia-android/migrations/02_hybrid_search/canonical/transitions.json'
);
const outPath = path.join(
  root,
  'audits/full_client_tasks_20261217/wiki_02_hybrid_search_base_final_polarity_v1.json'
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

const { HybridSearchController } = loadCore('HybridSearch');
const {
  capabilityEnabled,
  entryIdReachable,
  PRODUCT_CAPABILITIES,
  FIRST_VERSION_BLOCKED_ENTRY_IDS,
} = loadCore('ProductProfile');

// Assert untouched production product-profile gates in shipped Harmony client
const hybridSpec = PRODUCT_CAPABILITIES.find(c => c.id === 'hybrid_search');
assert(hybridSpec && hybridSpec.inFirstVersion50566 === false, 'ProductProfile must mark hybrid_search absent in r/50566');
assert(FIRST_VERSION_BLOCKED_ENTRY_IDS.includes('search-hybrid'), 'search-hybrid must be blocked in first_version');
assert.equal(capabilityEnabled('hybrid_search', 'first_version'), false);
assert.equal(capabilityEnabled('hybrid_search', 'later_ref'), true);
assert.equal(entryIdReachable('search-hybrid', 'first_version'), false);
assert.equal(entryIdReachable('search-hybrid', 'later_ref'), true);

function createMemoryStorage(initialHybridEnabled) {
  let raw = initialHybridEnabled === undefined ? '' : JSON.stringify({ hybridEnabled: initialHybridEnabled });
  return {
    async read() { return raw; },
    async write(v) { raw = v; },
    snapshot() { return raw ? JSON.parse(raw) : null; },
  };
}

function createScriptedLeaves(initialSpec) {
  let spec = initialSpec || {};
  let prefixCalls = 0;
  let fullTextCalls = 0;
  let semanticCalls = 0;
  const started = { lexical: false, semantic: false };
  const heldResolvers = [];

  const http = {
    async prefix() {
      prefixCalls += 1;
      started.lexical = true;
      if (spec.lexical === 'error') throw new Error('lexical_error');
      if (spec.lexical === 'held') {
        return new Promise(resolve => { heldResolvers.push(() => resolve([])); });
      }
      if (spec.prefix === 'error') throw new Error('prefix_error');
      return Array.isArray(spec.prefix) ? spec.prefix.slice() : [];
    },
    async fullText() {
      fullTextCalls += 1;
      started.lexical = true;
      if (spec.lexical === 'error') throw new Error('lexical_error');
      if (spec.lexical === 'held') {
        return new Promise(resolve => { heldResolvers.push(() => resolve([])); });
      }
      if (spec.fullText === 'error') throw new Error('fulltext_error');
      return Array.isArray(spec.fullText) ? spec.fullText.slice() : [];
    },
    async semantic() {
      semanticCalls += 1;
      started.semantic = true;
      if (spec.semantic === 'error') throw new Error('semantic_error');
      if (spec.semantic === 'held') {
        return new Promise(resolve => { heldResolvers.push(() => resolve([])); });
      }
      return Array.isArray(spec.semantic) ? spec.semantic.slice() : [];
    },
  };

  const feedbackCalls = [];
  const feedback = {
    async submit(payload) {
      feedbackCalls.push(payload);
    },
  };

  const standardRequests = [];
  const standardSearch = {
    request(q) {
      standardRequests.push(q);
    },
  };

  return {
    http,
    feedback,
    standardSearch,
    setSpec(nextSpec) { spec = nextSpec || {}; },
    releaseAll() { while (heldResolvers.length) heldResolvers.shift()(); },
    stats() { return { prefixCalls, fullTextCalls, semanticCalls, started, feedbackCalls, standardRequests }; },
  };
}

async function evaluateCase(c, profile) {
  const hybridCapable = capabilityEnabled('hybrid_search', profile) && entryIdReachable('search-hybrid', profile);
  if (!hybridCapable) {
    // Under r/50566 first_version profile, hybrid_search capability & search-hybrid entry are gated off.
    return {
      ok: false,
      observed: { profile, hybridCapable: false, mode: 'standard', reason: 'gated_off_in_r50566' },
    };
  }

  const given = c.given || {};
  const initialRemote = given.remoteEnabled === undefined ? true : given.remoteEnabled;
  const prefEnabled = given.preferenceEnabled !== undefined
    ? given.preferenceEnabled
    : (given.hybridEnabled === undefined ? true : given.hybridEnabled);

  const storage = createMemoryStorage(prefEnabled);
  const leaves = createScriptedLeaves(given.http || {});
  const settings = {
    language: given.language || 'fr',
    experimentGroup: given.experimentGroup || 'lexicalsemantic',
    remoteEnabled: initialRemote && hybridCapable,
    hybridEnabled: prefEnabled,
    supportedLanguages: given.supportedLanguages,
    query: given.query || '',
  };

  const ctrl = await HybridSearchController.create(
    storage,
    settings,
    leaves.http,
    leaves.feedback,
    leaves.standardSearch
  );

  for (const step of (c.setup || [])) {
    if (step.http) leaves.setSpec(step.http);
    if (step.name === 'openHybridSearch') {
      ctrl.openHybrid();
    } else if (step.name === 'submitSearchAndComplete') {
      await ctrl.submit();
    } else {
      throw new Error('Unknown setup step: ' + step.name);
    }
  }

  const ev = c.event;
  if (ev.name === 'openHybridSearch') {
    ctrl.openHybrid();
    const st = ctrl.viewModel.state;
    const s = leaves.stats();
    const exp = c.expected.state;
    const ok =
      ctrl.mode === exp.mode &&
      st.phase === exp.phase &&
      ctrl.currentSettings().query === exp.query &&
      ctrl.currentSettings().hybridEnabled === c.expected.persistence.hybridEnabled &&
      s.prefixCalls === 0 &&
      s.fullTextCalls === 0 &&
      s.semanticCalls === 0;
    return { ok, observed: { mode: ctrl.mode, phase: st.phase, query: ctrl.currentSettings().query } };
  }

  if (ev.name === 'submitSearch') {
    const pending = ctrl.submit();
    await Promise.resolve();
    await Promise.resolve();
    const s = leaves.stats();
    const exp = c.expected.state;
    const ok =
      ctrl.mode === exp.mode &&
      ctrl.viewModel.state.phase === exp.phase &&
      s.started.lexical === true &&
      s.started.semantic === true;
    leaves.setSpec({ prefix: ['Paris'], fullText: [], semantic: ['History_of_Paris#Origins'] });
    leaves.releaseAll();
    await pending;
    return { ok, observed: { mode: ctrl.mode, phase: ctrl.viewModel.state.phase, started: s.started } };
  }

  if (ev.name === 'submitSearchAndComplete' || ev.name === 'retryAndComplete') {
    if (ev.name === 'retryAndComplete') {
      leaves.setSpec(given.nextHttp || {});
      await ctrl.retry();
    } else {
      await ctrl.submit();
    }
    const st = ctrl.viewModel.state;
    const sections = ctrl.sections();
    const s = leaves.stats();
    const exp = c.expected.state;
    let ok = ctrl.mode === exp.mode && st.phase === exp.phase;
    if (exp.sections !== undefined) ok = ok && JSON.stringify(sections) === JSON.stringify(exp.sections);
    if (exp.lexicalTitles !== undefined) ok = ok && JSON.stringify(st.lexicalTitles) === JSON.stringify(exp.lexicalTitles);
    if (exp.semanticTitles !== undefined) ok = ok && JSON.stringify(st.semanticTitles) === JSON.stringify(exp.semanticTitles);
    if (exp.notice !== undefined) ok = ok && st.notice === exp.notice;
    if (exp.retryAvailable !== undefined) ok = ok && st.retryAvailable === exp.retryAvailable;
    for (const ab of (c.expected.absentEffects || [])) {
      if (ab === 'fulltext_http') ok = ok && s.fullTextCalls === 0;
    }
    if (ev.name === 'retryAndComplete') {
      ok = ok && s.prefixCalls >= 2 && s.semanticCalls >= 2;
    }
    return {
      ok,
      observed: {
        mode: ctrl.mode,
        phase: st.phase,
        sections,
        lexicalTitles: st.lexicalTitles,
        semanticTitles: st.semanticTitles,
        notice: st.notice,
        calls: { prefix: s.prefixCalls, fullText: s.fullTextCalls, semantic: s.semanticCalls },
      },
    };
  }

  if (ev.name === 'rateSemanticResult') {
    await ctrl.rate(ev.title, ev.position, ev.positive);
    const st = ctrl.viewModel.state;
    const s = leaves.stats();
    const expPayload = c.expected.effects[0].payload;
    const ok =
      st.phase === c.expected.state.phase &&
      JSON.stringify(st.semanticTitles) === JSON.stringify(c.expected.state.semanticTitles) &&
      s.feedbackCalls.length === 1 &&
      JSON.stringify(s.feedbackCalls[0]) === JSON.stringify(expPayload);
    return { ok, observed: { feedbackCalls: s.feedbackCalls, semanticTitles: st.semanticTitles } };
  }

  if (ev.name === 'turnOffHybridSearch') {
    await ctrl.optOut();
    const s = leaves.stats();
    const persisted = storage.snapshot();
    const exp = c.expected.state;
    const ok =
      ctrl.mode === exp.mode &&
      ctrl.currentSettings().query === exp.query &&
      persisted && persisted.hybridEnabled === c.expected.persistence.hybridEnabled &&
      JSON.stringify(s.standardRequests) === JSON.stringify([exp.query]);
    return { ok, observed: { mode: ctrl.mode, persisted, standardRequests: s.standardRequests } };
  }

  throw new Error('Unhandled event: ' + ev.name);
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
    taskId: '02_hybrid_search',
    androidRefs: { base: 'r/50566', final: 'r/50574' },
    contractPath: 'benchmark_projects/wikipedia-android/migrations/02_hybrid_search/canonical/transitions.json',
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
