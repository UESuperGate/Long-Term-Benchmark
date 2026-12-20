import FormExtensionAbility from '@ohos.app.form.FormExtensionAbility';
import formBindingData from '@ohos.app.form.formBindingData';
import formProvider from '@ohos.app.form.formProvider';
import Want from '@ohos.app.ability.Want';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import {
  ChallengeFormBinding,
  ChallengePreferences,
  ChallengeViewState,
  ChallengeWidgetHostState,
  READING_CHALLENGE_END_DATE,
  READING_CHALLENGE_REMOVE_DATE,
  READING_CHALLENGE_START_DATE,
  READING_STREAK_GOAL,
  challengeFormBinding,
  hasActiveStreak,
  hasReadToday,
  resolveChallengeState
} from '../core/ReadingChallenge';
import '../core/ProductProfileConfig';
import { capabilityEnabled } from '../core/ProductProfile';

/** Harmony FormExtension stand-in for Android Glance ReadingChallengeWidget. */
export default class ReadingChallengeWidget extends FormExtensionAbility {
  private pending: Promise<void> = Promise.resolve();

  onAddForm(want: Want): formBindingData.FormBindingData {
    // First-version (r/50566) profile: Reading Challenge is later-ref-only — do not register/update.
    if (!capabilityEnabled('reading_challenge')) {
      return formBindingData.createFormBindingData(this.loadingBinding());
    }
    const id = String(want.parameters?.['ohos.extra.param.key.form_identity'] || '');
    if (id) {
      this.register(id);
      this.update(id);
    }
    return formBindingData.createFormBindingData(this.loadingBinding());
  }

  onUpdateForm(id: string): void {
    if (!capabilityEnabled('reading_challenge')) return;
    this.update(id);
  }

  onFormEvent(id: string, _message: string): void {
    if (!capabilityEnabled('reading_challenge')) return;
    this.update(id);
  }

  onRemoveForm(id: string): void {
    this.unregister(id);
  }

  private loadingBinding(): ChallengeFormBinding {
    return challengeFormBinding({ name: 'loading', streak: 0 });
  }

  private register(id: string): void {
    try {
      const host = this.loadHost();
      if (host.formIds.indexOf(id) < 0) {
        host.formIds.push(id);
        this.saveHost(host);
      }
    } catch (error) {
      console.warn('Reading challenge form register: ' + (error as Error).message);
    }
  }

  private unregister(id: string): void {
    try {
      const host = this.loadHost();
      host.formIds = host.formIds.filter((row) => row !== id);
      this.saveHost(host);
    } catch (error) {
      console.warn('Reading challenge form unregister: ' + (error as Error).message);
    }
  }

  private hostPath(): string {
    return this.context.filesDir + '/reading-challenge-widget-host.json';
  }

  private prefsPath(): string {
    return this.context.filesDir + '/reading-challenge.json';
  }

  private loadHost(): ChallengeWidgetHostState {
    const path = this.hostPath();
    if (!fs.accessSync(path)) {
      return { formIds: [], onboardingShown: false, installPromptShown: false };
    }
    try {
      const parsed = JSON.parse(fs.readTextSync(path)) as ChallengeWidgetHostState;
      return {
        formIds: Array.isArray(parsed.formIds) ? parsed.formIds.map((row) => String(row)) : [],
        onboardingShown: parsed.onboardingShown === true,
        installPromptShown: parsed.installPromptShown === true
      };
    } catch (_) {
      return { formIds: [], onboardingShown: false, installPromptShown: false };
    }
  }

  private saveHost(host: ChallengeWidgetHostState): void {
    const path = this.hostPath();
    const payload = JSON.stringify({
      formIds: host.formIds,
      onboardingShown: host.onboardingShown === true,
      installPromptShown: host.installPromptShown === true
    });
    const bytes = new util.TextEncoder().encodeInto(payload);
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const count = fs.writeSync(file.fd, bytes.slice(offset).buffer);
        if (count <= 0) throw new Error('Host write incomplete');
        offset += count;
      }
      fs.fsyncSync(file.fd);
    } finally {
      fs.closeSync(file);
    }
  }

  private loadPreferences(): ChallengePreferences {
    const path = this.prefsPath();
    if (!fs.accessSync(path)) {
      return { enrolled: false, streak: 0 };
    }
    try {
      const parsed = JSON.parse(fs.readTextSync(path)) as ChallengePreferences;
      return {
        enrolled: parsed.enrolled === true,
        streak: Number.isFinite(parsed.streak) ? Math.max(0, Math.floor(Number(parsed.streak))) : 0,
        lastReadDate: parsed.lastReadDate || undefined,
        enrollmentDate: parsed.enrollmentDate || undefined
      };
    } catch (_) {
      return { enrolled: false, streak: 0 };
    }
  }

  private today(): string {
    const now = new Date();
    const month = String(now.getMonth() + 1).padStart(2, '0');
    const day = String(now.getDate()).padStart(2, '0');
    return String(now.getFullYear()) + '-' + month + '-' + day;
  }

  private resolveState(): ChallengeViewState {
    const prefs = this.loadPreferences();
    const today = this.today();
    return resolveChallengeState({
      currentDate: today,
      enrolled: prefs.enrolled,
      currentStreak: prefs.streak,
      hasReadToday: hasReadToday(prefs.lastReadDate, today),
      hasActiveStreak: hasActiveStreak(prefs.lastReadDate, today)
    }, READING_CHALLENGE_REMOVE_DATE, READING_CHALLENGE_START_DATE, READING_CHALLENGE_END_DATE, READING_STREAK_GOAL);
  }

  private update(id: string): void {
    this.pending = this.pending.catch(() => {}).then(async () => {
      const binding = challengeFormBinding(this.resolveState(), 200, 200);
      await formProvider.updateForm(id, formBindingData.createFormBindingData(binding));
    }).catch((error: Error) => console.warn('Reading challenge widget update failed: ' + error.message));
  }
}
