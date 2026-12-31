import { InkHeader } from '../components/InkHeader';
import { common } from '@kit.AbilityKit';
import { INK, showNote } from '../theme/Ink';
import { notificationManager } from '@kit.NotificationKit';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import {
  MAX_ADVANCE_DAYS,
  MIN_ADVANCE_DAYS,
  normalizeReminderSettings
} from '../model/ReminderSettings';
import { createImmersiveTitleOptions } from '../common/TitleMaterial';
import { pageMarginForWidth } from '../common/ResponsiveLayout';
import { LayoutSize, Radius, Space, TypeLine, TypeSize } from '../theme/Theme';

@Component
export struct SettingsPage {
  pathStack: NavPathStack = new NavPathStack();
  @State notifyEnabled: boolean = false;
  @State advanceDays: number = 7;
  @State reminderHour: number = 9;
  @State reminderMinute: number = 0;
  @State showTimePicker: boolean = false;
  @State settingsDirty: boolean = false;
  @State savingSettings: boolean = false;
  @State viewportWidth: number = 0;
  private readonly titleOptions: NavigationTitleOptions = createImmersiveTitleOptions($r('app.color.canvas'));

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
      showNote('提醒已保存');
    } catch (err) {
      console.error('save reminder settings failed: ' + JSON.stringify(err));
      showNote('保存失败，请重试');
    } finally {
      this.savingSettings = false;
    }
  }

  @Builder
  row(label: ResourceStr, value: ResourceStr) {
    Row() {
      Text(label)
        .fontFamily(INK)
        .fontSize(TypeSize.body)
        .lineHeight(TypeLine.body)
        .fontWeight(FontWeight.Regular)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Text(value)
        .fontFamily(INK)
        .fontSize(TypeSize.meta)
        .lineHeight(TypeLine.meta)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.End)
        .constraintSize({ maxWidth: '68%' })
    }
    .width('100%')
    .constraintSize({ minHeight: 72 })
    .padding({ left: Space.lg, right: Space.lg, top: Space.md, bottom: Space.md })
    .borderRadius(Radius.md)
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  notifyRow() {
    Row() {
      Text($r('app.string.notification'))
        .fontFamily(INK)
        .fontSize(TypeSize.body)
        .lineHeight(TypeLine.body)
        .fontWeight(FontWeight.Regular)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Text(this.notifyEnabled ? $r('app.string.enabled') : $r('app.string.disabled'))
        .fontFamily(INK)
        .fontSize(TypeSize.meta)
        .lineHeight(TypeLine.meta)
        .fontWeight(FontWeight.Regular)
        .fontColor(this.notifyEnabled ? $r('app.color.success') : $r('app.color.danger'))
      if (!this.notifyEnabled) {
        Button($r('app.string.go_enable'))
          .fontFamily(INK)
          .fontSize(TypeSize.label)
          .fontWeight(FontWeight.Regular)
          .fontColor($r('app.color.on_brand'))
          .height(40)
          .padding({ left: Space.md, right: Space.md })
          .margin({ left: Space.sm })
          .borderRadius(Radius.sm)
          .backgroundColor($r('app.color.brand'))
          .onClick(() => {
            this.openSettings();
          })
      }
    }
    .width('100%')
    .constraintSize({ minHeight: 72 })
    .padding({ left: Space.lg, right: Space.lg, top: Space.sm, bottom: Space.sm })
    .borderRadius(Radius.md)
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  reminderPlanCard() {
    Column({ space: Space.lg }) {
      Text($r('app.string.reminder_plan_title'))
        .fontFamily(INK)
        .fontSize(TypeSize.section)
        .lineHeight(TypeLine.section)
        .fontWeight(FontWeight.Regular)
        .fontColor($r('app.color.text_primary'))
      Row() {
        Text($r('app.string.advance_days_label'))
          .fontFamily(INK)
          .fontSize(TypeSize.body)
          .lineHeight(TypeLine.body)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Row({ space: Space.sm }) {
          Button('−')
            .fontFamily(INK)
            .width(40)
            .height(40)
            .padding(0)
            .fontSize(TypeSize.cardTitle)
            .fontColor($r('app.color.on_secondary'))
            .backgroundColor($r('app.color.secondary'))
            .borderRadius(Radius.sm)
            .enabled(this.advanceDays > MIN_ADVANCE_DAYS)
            .accessibilityText('减少提前天数')
            .onClick(() => {
              this.changeAdvanceDays(-1);
            })
          Text(this.advanceDays.toString() + ' 天')
            .fontFamily(INK)
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontWeight(FontWeight.Regular)
            .fontColor($r('app.color.text_primary'))
            .width(64)
            .textAlign(TextAlign.Center)
          Button('+')
            .fontFamily(INK)
            .width(40)
            .height(40)
            .padding(0)
            .fontSize(TypeSize.cardTitle)
            .fontColor($r('app.color.on_secondary'))
            .backgroundColor($r('app.color.secondary'))
            .borderRadius(Radius.sm)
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
        Text($r('app.string.reminder_time_label'))
          .fontFamily(INK)
          .fontSize(TypeSize.body)
          .lineHeight(TypeLine.body)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Button(this.timeText())
          .fontFamily(INK)
          .fontSize(TypeSize.body)
          .fontWeight(FontWeight.Regular)
          .fontColor($r('app.color.on_secondary'))
          .height(48)
          .padding({ left: Space.lg, right: Space.lg })
          .borderRadius(Radius.sm)
          .backgroundColor($r('app.color.secondary'))
          .onClick(() => {
            this.showTimePicker = !this.showTimePicker;
          })
      }
      .width('100%')

      if (this.showTimePicker) {
        TimePicker({ selected: this.pickerDate() })
          .useMilitaryTime(true)
          .backgroundColor($r('app.color.surface_muted'))
          .borderRadius(Radius.sm)
          .selectedTextStyle({ font: { family: INK }, color: $r('app.color.brand_ink') })
          .textStyle({ font: { family: INK }, color: $r('app.color.text_primary') })
          .disappearTextStyle({ font: { family: INK }, color: $r('app.color.text_tertiary') })
          .onChange((value: TimePickerResult) => {
            this.onTimeChange(value);
          })
      }

      Button(this.savingSettings ? $r('app.string.save_pending') : $r('app.string.save'))
        .fontFamily(INK)
        .fontSize(TypeSize.body)
        .fontWeight(FontWeight.Regular)
        .fontColor($r('app.color.on_brand'))
        .width('100%')
        .height(52)
        .borderRadius(Radius.md)
        .backgroundColor($r('app.color.brand'))
        .enabled(this.settingsDirty && !this.savingSettings)
        .onClick(() => {
          this.saveReminderSettings();
        })
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.lg)
    .backgroundColor($r('app.color.surface'))
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  inkTitle() {
    InkHeader({ label: '设置', pathStack: this.pathStack })
  }

  build() {
    NavDestination() {
      Scroll() {
        Row() {
          Column({ space: Space.md }) {
            this.notifyRow()
            this.reminderPlanCard()
            this.row($r('app.string.data_note'), $r('app.string.data_note_value'))
            this.row($r('app.string.about'), $r('app.string.about_value'))
          }
          .width('100%')
          .constraintSize({ maxWidth: LayoutSize.mediumContentMax })
          .padding({
            left: pageMarginForWidth(this.viewportWidth),
            right: pageMarginForWidth(this.viewportWidth),
            top: Space.xl,
            bottom: Space.xxl
          })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .backgroundColor($r('app.color.canvas'))
    }
    .hideBackButton(true)
    .systemTransition(NavigationSystemTransitionType.FADE)
    .title(this.inkTitle, this.titleOptions)
    .backgroundColor($r('app.color.canvas'))
    .onShown(() => {
      this.refresh();
      this.loadReminderSettings();
    })
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const width = Number(newValue.width);
      if (Number.isFinite(width) && width > 0) {
        this.viewportWidth = width;
      }
    })
  }
}
