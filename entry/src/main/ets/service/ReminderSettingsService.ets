import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  DEFAULT_ADVANCE_DAYS,
  DEFAULT_REMINDER_HOUR,
  DEFAULT_REMINDER_MINUTE,
  ReminderSettings,
  normalizeReminderSettings
} from '../model/ReminderSettings';

const STORE_NAME = 'reminder_settings';
const KEY_ADVANCE_DAYS = 'advance_days';
const KEY_HOUR = 'hour';
const KEY_MINUTE = 'minute';

export class ReminderSettingsService {
  private static store: preferences.Preferences | null = null;
  private static current: ReminderSettings = new ReminderSettings();

  static init(context: common.Context): void {
    if (ReminderSettingsService.store !== null) {
      return;
    }
    try {
      const options: preferences.Options = { name: STORE_NAME };
      const store = preferences.getPreferencesSync(context, options);
      ReminderSettingsService.store = store;
      const advanceDays = Number(store.getSync(KEY_ADVANCE_DAYS, DEFAULT_ADVANCE_DAYS));
      const hour = Number(store.getSync(KEY_HOUR, DEFAULT_REMINDER_HOUR));
      const minute = Number(store.getSync(KEY_MINUTE, DEFAULT_REMINDER_MINUTE));
      ReminderSettingsService.current = normalizeReminderSettings(advanceDays, hour, minute);
    } catch (err) {
      console.error('load reminder settings failed: ' + JSON.stringify(err));
      ReminderSettingsService.current = new ReminderSettings();
    }
  }

  static get(): ReminderSettings {
    return new ReminderSettings(
      ReminderSettingsService.current.advanceDays,
      ReminderSettingsService.current.hour,
      ReminderSettingsService.current.minute
    );
  }

  static async save(settings: ReminderSettings): Promise<void> {
    const next = normalizeReminderSettings(settings.advanceDays, settings.hour, settings.minute);
    if (ReminderSettingsService.store !== null) {
      await ReminderSettingsService.store.put(KEY_ADVANCE_DAYS, next.advanceDays);
      await ReminderSettingsService.store.put(KEY_HOUR, next.hour);
      await ReminderSettingsService.store.put(KEY_MINUTE, next.minute);
      await ReminderSettingsService.store.flush();
    }
    ReminderSettingsService.current = next;
  }
}
