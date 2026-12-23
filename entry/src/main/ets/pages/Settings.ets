import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { notificationManager } from '@kit.NotificationKit';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import {
  MAX_ADVANCE_DAYS,
  MIN_ADVANCE_DAYS,
  normalizeReminderSettings
} from '../model/ReminderSettings';
import { Space, Radius } from '../theme/Theme';

@Component
export struct SettingsPage {
  @State notifyEnabled: boolean = false;
  @State advanceDays: number = 7;
  @State reminderHour: number = 9;
  @State reminderMinute: number = 0;
  @State showTimePicker: boolean = false;
  @State settingsDirty: boolean = false;
  @State savingSettings: boolean = false;

  aboutToAppear(): void {
    this.refresh();
    this.loadReminderSettings();
  }

  async refresh(): Promise<void> {
    try {
      this.notifyEnabled = await notificationManager.isNotificationEnabled();
    } catch (err) {
      this.notifyEnabled = false;
    }
  }

  private loadReminderSettings(): void {
    const settings = ReminderSettingsService.get();
    this.advanceDays = settings.advanceDays;
    this.reminderHour = settings.hour;
    this.reminderMinute = settings.minute;
    this.settingsDirty = false;
  }

  async openSettings(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await notificationManager.openNotificationSettingsWithResult(context);
    } catch (err) {
      console.error('open notification settings failed: ' + JSON.stringify(err));
    }
    await this.refresh();
    if (this.notifyEnabled) {
      await ReminderService.reconcile();
      AppStorage.setOrCreate<number>('medicineDataVersion', Date.now());
    }
  }

  private timeText(): string {
    const hour = this.reminderHour < 10 ? '0' + this.reminderHour.toString() : this.reminderHour.toString();
    const minute = this.reminderMinute < 10 ? '0' + this.reminderMinute.toString() : this.reminderMinute.toString();
    return hour + ':' + minute;
  }

  private pickerDate(): Date {
    return new Date(1970, 0, 1, this.reminderHour, this.reminderMinute, 0);
  }

  private changeAdvanceDays(delta: number): void {
    const next = Math.min(MAX_ADVANCE_DAYS, Math.max(MIN_ADVANCE_DAYS, this.advanceDays + delta));
    if (next !== this.advanceDays) {
      this.advanceDays = next;
      this.settingsDirty = true;
    }
  }

  private onTimeChange(value: TimePickerResult): void {
    if (value.hour !== this.reminderHour || value.minute !== this.reminderMinute) {
      this.reminderHour = value.hour;
      this.reminderMinute = value.minute;
      this.settingsDirty = true;
    }
  }

  private async saveReminderSettings(): Promise<void> {
    if (this.savingSettings || !this.settingsDirty) {
      return;
    }
    this.savingSettings = true;
    try {
      const next = normalizeReminderSettings(this.advanceDays, this.reminderHour, this.reminderMinute);
      await ReminderSettingsService.save(next);
      this.advanceDays = next.advanceDays;
      this.reminderHour = next.hour;
      this.reminderMinute = next.minute;
      await ReminderService.reconcile(true);
      AppStorage.setOrCreate<number>('medicineDataVersion', Date.now());
      this.settingsDirty = false;
      promptAction.showToast({ message: '提醒方案已保存' });
    } catch (err) {
      console.error('save reminder settings failed: ' + JSON.stringify(err));
      promptAction.showToast({ message: '保存失败，请重试' });
    } finally {
      this.savingSettings = false;
    }
  }

  @Builder
  row(label: ResourceStr, value: ResourceStr) {
    Row() {
      Text(label)
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Text(value)
        .fontSize(15)
        .fontColor($r('app.color.text_secondary'))
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.card)
    .backgroundColor($r('app.color.bg_card'))
  }

  @Builder
  notifyRow() {
    Row() {
      Text($r('app.string.notification'))
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Text(this.notifyEnabled ? $r('app.string.enabled') : $r('app.string.disabled'))
        .fontSize(15)
        .fontColor(this.notifyEnabled ? $r('app.color.status_success') : $r('app.color.status_danger'))
      if (!this.notifyEnabled) {
        Button($r('app.string.go_enable'))
          .fontSize(13)
          .fontColor($r('app.color.primary'))
          .height(32)
          .padding({ left: Space.md, right: Space.md })
          .margin({ left: Space.md })
          .borderRadius(Radius.pill)
          .backgroundColor($r('app.color.primary_subtle'))
          .onClick(() => {
            this.openSettings();
          })
      }
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.card)
    .backgroundColor($r('app.color.bg_card'))
  }

  @Builder
  reminderPlanCard() {
    Column({ space: Space.md }) {
      Column({ space: 2 }) {
        Text($r('app.string.reminder_plan_title'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text($r('app.string.reminder_plan_subtitle'))
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
      }
      .alignItems(HorizontalAlign.Start)

      Row() {
        Column({ space: 2 }) {
          Text($r('app.string.advance_days_label'))
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))
          Text($r('app.string.advance_days_hint'))
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Row({ space: Space.sm }) {
          Button('−')
            .width(36)
            .height(36)
            .padding(0)
            .fontSize(18)
            .fontColor($r('app.color.primary'))
            .backgroundColor($r('app.color.primary_subtle'))
            .borderRadius(Radius.pill)
            .enabled(this.advanceDays > MIN_ADVANCE_DAYS)
            .accessibilityText('减少提前天数')
            .onClick(() => {
              this.changeAdvanceDays(-1);
            })
          Text(this.advanceDays.toString() + ' 天')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .width(56)
            .textAlign(TextAlign.Center)
          Button('+')
            .width(36)
            .height(36)
            .padding(0)
            .fontSize(18)
            .fontColor($r('app.color.primary'))
            .backgroundColor($r('app.color.primary_subtle'))
            .borderRadius(Radius.pill)
            .enabled(this.advanceDays < MAX_ADVANCE_DAYS)
            .accessibilityText('增加提前天数')
            .onClick(() => {
              this.changeAdvanceDays(1);
            })
        }
      }
      .width('100%')

      Divider().color($r('app.color.divider'))

      Row() {
        Column({ space: 2 }) {
          Text($r('app.string.reminder_time_label'))
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))
          Text($r('app.string.reminder_time_hint'))
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text(this.timeText())
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.primary'))
      }
      .width('100%')
      .onClick(() => {
        this.showTimePicker = !this.showTimePicker;
      })

      if (this.showTimePicker) {
        TimePicker({ selected: this.pickerDate() })
          .useMilitaryTime(true)
          .onChange((value: TimePickerResult) => {
            this.onTimeChange(value);
          })
      }

      Text('距过期不超过 ' + this.advanceDays.toString() + ' 天时提醒一次；若保存时已在提醒期内，会立即提醒。到期日当天 ' +
        this.timeText() + ' 再提醒一次。')
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .lineHeight(20)

      Button(this.savingSettings ? '保存中…' : '保存提醒方案')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.on_primary'))
        .width('100%')
        .height(44)
        .borderRadius(Radius.input)
        .backgroundColor($r('app.color.primary'))
        .enabled(this.settingsDirty && !this.savingSettings)
        .onClick(() => {
          this.saveReminderSettings();
        })
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.card)
    .backgroundColor($r('app.color.bg_card'))
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: Space.md }) {
          this.notifyRow()
          this.reminderPlanCard()
          this.row($r('app.string.data_note'), $r('app.string.data_note_value'))
          this.row($r('app.string.about'), $r('app.string.about_value'))
        }
        .width('100%')
        .padding({ left: Space.pageMargin, right: Space.pageMargin, top: Space.sm, bottom: Space.xl })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor($r('app.color.bg_page'))
    }
    .title('设置')
    .onShown(() => {
      this.refresh();
      this.loadReminderSettings();
    })
  }
}

