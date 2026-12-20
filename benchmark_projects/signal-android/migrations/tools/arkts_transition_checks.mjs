const subset = (actual, expected) => {
  if (expected === null || typeof expected !== 'object') return Object.is(actual, expected);
  if (Array.isArray(expected)) return Array.isArray(actual) && actual.length === expected.length && expected.every((item, index) => subset(actual[index], item));
  const read = (source, key) => key in source ? source[key] : key.split('.').reduce((value, part) => value?.[part], source);
  return actual !== null && typeof actual === 'object' && Object.entries(expected).every(([key, value]) => subset(read(actual, key), value));
};
const sameMembers = (left = [], right = []) => JSON.stringify([...left].sort()) === JSON.stringify([...right].sort());
const named = (observed, name) => (observed.effects ?? []).filter(effect => effect.name === name);

const invariantFacts = (caseId, observed) => {
  const before = observed.before ?? {};
  const after = observed.after ?? {};
  switch (caseId) {
    case 'mk_state_001_initialize_tabs': return [JSON.stringify(after.availableTabs) === JSON.stringify(['EMOJI', 'STICKER', 'GIF'])];
    case 'mk_state_002_restrict_fallback': return [after.preferredTab === before.preferredTab, Array.isArray(after.availableTabs) && after.availableTabs.every(tab => tab === 'EMOJI')];
    case 'mk_state_003_lift_restriction': return [after.selectedTab === before.preferredTab && after.availableTabs?.includes(before.preferredTab) === true];
    case 'mk_state_004_tab_clears_query': return [after.searchActive === before.searchActive];
    case 'mk_state_005_gif_initial_failure': return [after.isLoading === false && after.isLoadingMore === false];
    case 'mk_state_006_gif_retry_recovery': return [Array.isArray(before.gifs) && before.gifs.length === 0 && JSON.stringify(after.gifs) === JSON.stringify(['g1', 'g2'])];
    case 'mk_state_007_gif_pagination': return [JSON.stringify(after.gifs?.slice(0, before.gifs?.length)) === JSON.stringify(before.gifs), named(observed, 'getGifs')[0]?.offset === before.gifs?.length];
    case 'mk_state_008_sticker_tap_defers_send': return [named(observed, 'onSend').length === 0];
    case 'mk_state_009_confirmation_cancel': return [after.confirmation === null && named(observed, 'onSend').length === 0];
    case 'mk_state_010_confirmation_send_once': {
      const visibilityIndex = (observed.effects ?? []).findIndex(effect => effect.name === 'confirmationVisibility' && effect.value === false);
      const sendIndex = (observed.effects ?? []).findIndex(effect => effect.name === 'onSend');
      return [after.confirmation === null && sendIndex > visibilityIndex && named(observed, 'onSend')[0]?.confirmationAtCallback === null, named(observed, 'onSend').length === 1];
    }
    case 'mk_state_011_restrict_preserves_included_tab': return [after.preferredTab === before.preferredTab && after.selectedTab === 'GIF', Array.isArray(after.availableTabs) && after.availableTabs.includes('GIF') && !after.availableTabs.includes('STICKER')];
    case 'mk_state_012_gif_load_more_failure': return [JSON.stringify(after.gifs) === JSON.stringify(['g1', 'g2']), after.hasMore === false && after.loadFailed === false && after.isLoadingMore === false];
    case 'mk_state_013_sticker_replace_pending_confirmation': return [after.confirmation?.packId === 'pack-2' && after.confirmation?.stickerId === 9 && named(observed, 'onSend').length === 0];
    case 'sm_state_001_exit_multiselect': return [after.multiSelectEnabled === false && after.selectedPackIds?.length === 0 && JSON.stringify(after.installedPackIds) === JSON.stringify(before.installedPackIds)];
    case 'sm_state_002_install_lifecycle': return [JSON.stringify(observed.orderedTimeline) === JSON.stringify(['state:IN_PROGRESS', 'effect:installStickerPack', 'state:DOWNLOADED']), JSON.stringify(after.installedPackIds) === JSON.stringify(before.installedPackIds)];
    case 'sm_state_003_install_status_settles': return [named(observed, 'uninstallStickerPacks').length === 0, after.installedPackIds?.includes('p1') === true];
    case 'sm_state_004_drag_reorder': return [sameMembers(after.installedPackIds, before.installedPackIds)];
    case 'sm_state_005_drop_persists_order': return [observed.persistenceReopened === true && JSON.stringify(named(observed, 'setStickerPacksOrder')[0]?.packIds) === JSON.stringify(after.installedPackIds)];
    case 'sm_state_006_select_enters_multiselect': return [after.selectedPackIds?.every(id => after.installedPackIds?.includes(id)) === true];
    case 'sm_state_007_select_all_toggle': return [JSON.stringify(after.installedPackIds) === JSON.stringify(before.installedPackIds)];
    case 'sm_state_008_request_multi_delete': return [named(observed, 'uninstallStickerPacks').length === 0 && JSON.stringify(after.installedPackIds) === JSON.stringify(before.installedPackIds)];
    case 'sm_state_009_cancel_multi_delete': return [JSON.stringify(after.installedPackIds) === JSON.stringify(before.installedPackIds) && JSON.stringify(after.selectedPackIds) === JSON.stringify(before.selectedPackIds) && named(observed, 'uninstallStickerPacks').length === 0 && named(observed, 'enqueueLinkedOperation').length === 0];
    case 'sm_state_010_confirm_multi_delete': return [after.selectedPackIds?.every(id => !['a', 'c'].includes(id)) === true, named(observed, 'enqueueLinkedOperation').filter(effect => ['a', 'c'].includes(effect.packId) && effect.operation === 'REMOVE').length === 2];
    case 'sm_state_011_install_notifies_linked_devices': return [named(observed, 'enqueueLinkedOperation').filter(effect => effect.packId === 'p2' && effect.operation === 'INSTALL').length === 1, after.confirmation?.type === 'INSTALLED' && after.confirmation?.title === 'Two'];
    case 'sm_state_012_drag_reorder_upward_persists': return [JSON.stringify(after.installedPackIds) === JSON.stringify(['c', 'b', 'a', 'd']), observed.persistenceReopened === true && JSON.stringify(named(observed, 'setStickerPacksOrder')[0]?.packIds) === JSON.stringify(after.installedPackIds)];
    case 'sm_state_013_deselect_last_exits_multiselect': return [after.multiSelectEnabled === false && after.selectedPackIds?.length === 0 && JSON.stringify(after.installedPackIds) === JSON.stringify(['a', 'b'])];
    default: return [];
  }
};


export { subset, invariantFacts };
