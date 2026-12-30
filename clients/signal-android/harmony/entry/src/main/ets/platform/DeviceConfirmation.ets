import userAuth from '@ohos.userIAM.userAuth';
import util from '@ohos.util';
import crypto from '@ohos.security.cryptoFramework';

// Local user presence for controlled credentials. A successful system prompt
// authorizes this challenge only. It does not produce a WebAuthn assertion.
export async function confirmDevice(challengeId: string): Promise<boolean> {
  if (!challengeId) return false;
  const hash = crypto.createMd('SHA256');
  await hash.update({ data: new util.TextEncoder().encodeInto(challengeId) });
  const params: userAuth.AuthParam = {
    challenge: (await hash.digest()).data,
    authType: [userAuth.UserAuthType.FINGERPRINT, userAuth.UserAuthType.FACE, userAuth.UserAuthType.PIN],
    authTrustLevel: userAuth.AuthTrustLevel.ATL1
  };
  const widget: userAuth.WidgetParam = { title: 'Confirm account security change or sign-in' };
  const auth = userAuth.getUserAuthInstance(params, widget);
  return new Promise<boolean>((resolve: (ok: boolean) => void) => {
    let done = false;
    let timer = -1;
    const finish = (ok: boolean): void => {
      if (done) return;
      done = true;
      clearTimeout(timer);
      try { auth.off('result'); } catch {} // Widget may already have closed.
      resolve(ok);
    };
    const callback: userAuth.IAuthCallback = {
      onResult: (result: userAuth.UserAuthResult): void => {
        finish(result.result === userAuth.UserAuthResultCode.SUCCESS);
      }
    };
    try {
      auth.on('result', callback);
      timer = setTimeout(() => {
        finish(false);
        try { auth.cancel(); } catch {} // Already closed.
      }, 60000);
      auth.start();
    } catch { finish(false); }
  });
}
