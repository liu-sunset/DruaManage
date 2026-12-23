import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { DbHelper } from '../db/DbHelper';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';

const DOMAIN = 0x0000;
const TAG = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  private pendingMedicineId: number = -1;
  private windowReady: boolean = false;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate<number>('pendingMedicineId', -1);
    AppStorage.setOrCreate<number>('medicineDataVersion', 0);
    ReminderSettingsService.init(this.context);
    DbHelper.init(this.context).then(() => {
      hilog.info(DOMAIN, TAG, 'DbHelper initialized');
      this.readMedicineId(want);
      this.tryRoutePendingMedicine();
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'DbHelper init failed: %{public}s', err.message);
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading the content.');
      this.windowReady = true;
      this.requestNotificationAuthorization();
      this.tryRoutePendingMedicine();
    });

    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    ReminderService.reconcile().catch((err: BusinessError) => {
      hilog.warn(DOMAIN, TAG, 'reconcile failed: %{public}s', err.message);
    });
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'Ability onBackground');
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.readMedicineId(want);
    this.tryRoutePendingMedicine();
  }

  private readMedicineId(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    const value = parameters['medicineId'];
    if (value !== undefined) {
      const id = Number(`${value}`);
      if (Number.isFinite(id) && id > 0) {
        this.pendingMedicineId = id;
      }
    }
  }

  private tryRoutePendingMedicine(): void {
    if (!this.windowReady || this.pendingMedicineId <= 0) {
      return;
    }
    const id = this.pendingMedicineId;
    this.pendingMedicineId = -1;
    AppStorage.setOrCreate<number>('pendingMedicineId', id);
  }

  private requestNotificationAuthorization(): void {
    notificationManager.requestEnableNotification(this.context).then(() => {
      hilog.info(DOMAIN, TAG, 'requestEnableNotification success');
    }).catch((err: BusinessError) => {
      hilog.warn(DOMAIN, TAG, 'requestEnableNotification failed, code=%{public}d message=%{public}s', err.code, err.message);
    });
  }
}
