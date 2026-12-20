import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { subset, invariantFacts } from './arkts_transition_checks.mjs';
const arg = name => process.argv[process.argv.indexOf(name) + 1];
const project = path.resolve(arg('--project'));
const migration = path.resolve(project, '../..');
const contract = JSON.parse(fs.readFileSync(path.join(migration, 'canonical/transitions.json')));
const captured = JSON.parse(fs.readFileSync(arg('--captured')));
const sourceFiles = [];
const visit = dir => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) visit(file);
    else if (/\.(ets|ts)$/.test(file)) sourceFiles.push({path: path.relative(project, file).split(path.sep).join('/'), sha256: crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex'), bytes: fs.statSync(file).size});
  }
};
visit(path.join(project, 'entry/src/main/ets'));
const manifestFile = path.join(project, 'SOURCE_MANIFEST.json');
const manifest = fs.existsSync(manifestFile) ? JSON.parse(fs.readFileSync(manifestFile)) : null;
const provenanceMatches = manifest !== null && sourceFiles.length === manifest.files.length && sourceFiles.every(file => manifest.files.some(expected => expected.path === file.path && expected.sha256 === file.sha256 && expected.bytes === file.bytes));
const observations = new Map(captured.observations.map(row => [row.caseId, row]));
const ownerIds = new Set(captured.observations.map(row => row.ownerId));
const cases = contract.cases.map(item => {
  const row = observations.get(item.caseId);
  if (!provenanceMatches) return {caseId:item.caseId, traceDigest:item.traceDigest, status:'not_scored', diagnostic:'candidate_source_provenance_mismatch'};
  if (!row || row.uiInteractionMode !== 'real_ui' || !row.uiInteractions?.length || !row.uiInteractions.every(x => x.found && x.performed)) {
    return {caseId: item.caseId, traceDigest: item.traceDigest, status: 'not_scored', diagnostic: captured.error ?? 'Missing real UI evidence'};
  }
  const focused = ['03_media_editor','06_numberless_registration'].includes(contract.taskId);
  const facts = focused ? row.invariantFacts ?? [] : invariantFacts(item.caseId, row);
  const checks = item.invariants.map((text, index) => ({text, passed: facts[index] === true}));
  const givenPassed = subset(row.given, item.given);
  const statePassed = subset(row.after, item.expected.state);
  const effectsPassed = (item.expected.effects ?? []).every(expected => row.effects.some(actual => subset(actual, expected)));
  const absentPassed = (item.expected.absentEffects ?? []).every(name => row.effects.every(actual => actual.name !== name));
  const orderedPassed = !item.expected.orderedStates || subset(row.orderedStates, item.expected.orderedStates);
  const ownerPassed = ownerIds.size === 1 && typeof row.ownerId === 'string' && row.entryLifecycle === 'Index.aboutToAppear' && row.availability === (focused ? 'executed_api23_arkvm_index_page_owner' : 'executed_arkvm_entryability_arkui_page_owner');
  const passed = givenPassed && statePassed && effectsPassed && absentPassed && orderedPassed && ownerPassed && checks.every(c => c.passed);
  return {caseId: item.caseId, traceDigest: item.traceDigest, checkpointId: item.checkpointId, status: passed ? 'pass' : 'fail', productionSources: sourceFiles, invokedProductionMethods: [row.productionEntrypoint], checkpoints: [{label:'before', state:row.before},{label:'after',state:row.after}], observed:{state:row.after,effects:row.effects,orderedStates:row.orderedStates ?? []}, invariantChecks:checks, uiInteractions:row.uiInteractions, diagnostics:{givenPassed,statePassed,effectsPassed,absentPassed,orderedPassed,ownerPassed,persistenceReopened:row.persistenceReopened ?? false}};
});
const hap = path.join(project, 'entry/build/default/outputs/default/entry-default-unsigned.hap');
const report = {schemaVersion:1,taskId:contract.taskId,platform:'arkts',role:arg('--role'),observationMode:'runtime_state_transition',uiInteractionMode:'real_ui',runtime:'API23 ArkVM mounted ArkUI controls with OS touch/text',compile:{passed:fs.existsSync(hap)},runtimeArtifact:{kind:'api23_hap',sha256:crypto.createHash('sha256').update(fs.readFileSync(hap)).digest('hex'),bytes:fs.statSync(hap).size},semantic:{cases},diagnostics:{target:captured.target,apiVersion:captured.apiVersion,error:captured.error ?? null}};
fs.writeFileSync(arg('--output'), JSON.stringify(report,null,2)+'\n');
