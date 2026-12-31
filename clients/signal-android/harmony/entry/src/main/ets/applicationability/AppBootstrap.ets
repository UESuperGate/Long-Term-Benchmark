import type { Context } from '@kit.AbilityKit';
import { AppDependencies } from '../account/AppDependencies';
import { ApplicationMigrations } from '../migrations/ApplicationMigrations';

export class AppBootstrap {
  static async initApplication(context: Context): Promise<void> {
    await AppDependencies.init(context);
    await ApplicationMigrations.runPendingMigrationsIfNeeded();
  }
}