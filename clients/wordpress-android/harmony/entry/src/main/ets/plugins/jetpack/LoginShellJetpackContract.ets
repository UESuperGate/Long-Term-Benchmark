/** JETPACK_STATS login flow result — consumed by Jetpack connection pages. */
export type JetpackLoginPopHandler = (success: boolean) => void;

let pendingJetpackLoginHandler: JetpackLoginPopHandler | undefined;

export function registerJetpackLoginHandler(handler: JetpackLoginPopHandler): void {
  pendingJetpackLoginHandler = handler;
}

export function clearJetpackLoginHandler(): void {
  pendingJetpackLoginHandler = undefined;
}

export function completeJetpackLogin(success: boolean): void {
  pendingJetpackLoginHandler?.(success);
  pendingJetpackLoginHandler = undefined;
}

export function isJetpackStatsLoginRequest(param: Object | string | undefined): boolean {
  if (typeof param === 'string') {
    return param === 'JETPACK_STATS';
  }
  if (param !== undefined && typeof param === 'object') {
    const flow = (param as Record<string, string>)['loginFlow'];
    return flow === 'JETPACK_STATS';
  }
  return false;
}