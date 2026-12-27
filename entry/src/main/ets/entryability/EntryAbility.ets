import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError, commonEventManager } from '@kit.BasicServicesKit';
import { privacyManager } from '@kit.AppGalleryKit';
import { DbHelper } from '../db/DbHelper';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { isPrivacyConsentAgreed, PRIVACY_STATE_CHANGED_EVENT } from '../common/PrivacyConsent';

const DOMAIN = 0x0000;
const TAG = 'EntryAbility';
const NOTIFICATION_PERMISSION_VERSION_KEY = 'notificationPermissionVersion';

export default class EntryAbility extends UIAbility {
  private pendingMedicineId: number = -1;
  private pendingMedicationPlanId: number = -1;
  private windowReady: boolean = false;
  private privacyStateSubscriber: commonEventManager.CommonEventSubscriber | undefined = undefined;
  private notificationAuthorizationRequested: boolean = false;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate<number>('pendingMedicineId', -1);
    AppStorage.setOrCreate<number>('pendingMedicationPlanId', -1);
    AppStorage.setOrCreate<number>('medicineDataVersion', 0);
    ReminderSettingsService.init(this.context);
    DbHelper.init(this.context).then(() => {
      hilog.info(DOMAIN, TAG, 'DbHelper initialized');
      this.readMedicineId(want);
      this.readMedicationPlanId(want);
      this.tryRoutePendingMedicine();
      this.tryRoutePendingMedication();
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'DbHelper init failed: %{public}s', err.message);
    });
  }

  onDestroy(): void {
    this.unsubscribePrivacyConsent();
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
      this.requestNotificationAfterPrivacyConsent();
      this.tryRoutePendingMedicine();
      this.tryRoutePendingMedication();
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
    MedicationReminderService.reconcile().catch((err: BusinessError) => {
      hilog.warn(DOMAIN, TAG, 'medication reconcile failed: %{public}s', err.message);
    });
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'Ability onBackground');
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.readMedicineId(want);
    this.readMedicationPlanId(want);
    this.tryRoutePendingMedicine();
    this.tryRoutePendingMedication();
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

  private readMedicationPlanId(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    const value = parameters['medicationPlanId'];
    if (value !== undefined) {
      const id = Number(`${value}`);
      if (Number.isFinite(id) && id > 0) {
        this.pendingMedicationPlanId = id;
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

  private tryRoutePendingMedication(): void {
    if (!this.windowReady || this.pendingMedicationPlanId <= 0) {
      return;
    }
    const id = this.pendingMedicationPlanId;
    this.pendingMedicationPlanId = -1;
    AppStorage.setOrCreate<number>('pendingMedicationPlanId', id);
  }

  private async requestNotificationAuthorization(): Promise<void> {
    if (this.notificationAuthorizationRequested) {
      return;
    }
    this.notificationAuthorizationRequested = true;
    try {
      await notificationManager.requestEnableNotification(this.context);
      hilog.info(DOMAIN, TAG, 'requestEnableNotification success');
    } catch (err) {
      const error = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'requestEnableNotification failed, code=%{public}d message=%{public}s',
        error.code, error.message);
    } finally {
      const version = AppStorage.get<number>(NOTIFICATION_PERMISSION_VERSION_KEY) ?? 0;
      AppStorage.setOrCreate<number>(NOTIFICATION_PERMISSION_VERSION_KEY, version + 1);
    }
  }

  private privacyAgreementPending(): boolean {
    try {
      const results = privacyManager.getAppPrivacyResult();
      if (results.length === 0) {
        return true;
      }
      let hasAgreement = false;
      for (const item of results) {
        if (item.type !== privacyManager.AppPrivacyType.PRIVACY_AGREEMENT) {
          continue;
        }
        hasAgreement = true;
        if (item.result !== privacyManager.AppPrivacyResultType.FULL_MODE_AGREED) {
          return true;
        }
      }
      return !hasAgreement;
    } catch (err) {
      const error = err as BusinessError;
      hilog.info(DOMAIN, TAG, 'getAppPrivacyResult unavailable, code=%{public}d message=%{public}s',
        error.code, error.message);
      return error.code !== 1006700003;
    }
  }

  private currentAppCloneIndex(): number {
    try {
      return this.context.getApplicationContext().getCurrentAppCloneIndex();
    } catch (err) {
      return 0;
    }
  }

  private async requestNotificationAfterPrivacyConsent(): Promise<void> {
    if (!this.privacyAgreementPending()) {
      await this.requestNotificationAuthorization();
      return;
    }
    try {
      const subscribeInfo: commonEventManager.CommonEventSubscribeInfo = {
        events: [PRIVACY_STATE_CHANGED_EVENT]
      };
      const subscriber = await commonEventManager.createSubscriber(subscribeInfo);
      this.privacyStateSubscriber = subscriber;
      await commonEventManager.subscribeToEvent(subscriber, (data: commonEventManager.CommonEventData) => {
        if (!isPrivacyConsentAgreed(data.data, this.currentAppCloneIndex())) {
          return;
        }
        this.unsubscribePrivacyConsent();
        this.requestNotificationAuthorization();
      });
      if (!this.privacyAgreementPending()) {
        this.unsubscribePrivacyConsent();
        await this.requestNotificationAuthorization();
      }
    } catch (err) {
      const error = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'subscribe privacy consent failed, code=%{public}d message=%{public}s',
        error.code, error.message);
    }
  }

  private unsubscribePrivacyConsent(): void {
    const subscriber = this.privacyStateSubscriber;
    if (subscriber === undefined) {
      return;
    }
    this.privacyStateSubscriber = undefined;
    try {
      commonEventManager.unsubscribe(subscriber);
    } catch (err) {
      const error = err as BusinessError;
      hilog.warn(DOMAIN, TAG, 'unsubscribe privacy consent failed, code=%{public}d message=%{public}s',
        error.code, error.message);
    }
  }
}
