/**
 * Optional loopback override for ReadingListApi (readinglists/v1).
 *
 * Empty string = production Wikipedia REST origin (default / first_version lock).
 * Integration builds may set a loopback mock such as http://127.0.0.1:18772 via
 * prepare_local_integration.py --readinglists-mock. Non-loopback values are
 * rejected by ReadingListApi's constructor guard.
 *
 * This is a mock_pass harness bind, not dual_pass / fullClientParity.
 */
export const READING_LIST_ORIGIN_OVERRIDE: string = '';
