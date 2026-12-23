import { common } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { ReminderService } from '../service/ReminderService';
import { Space, Radius } from '../theme/Theme';

@Component
export struct SettingsPage {
  @State notifyEnabled: boolean = false;

  aboutToAppear(): void {
    this.refresh();
  }

  async refresh(): Promise<void> {
    try {
      this.notifyEnabled = await notificationManager.isNotificationEnabled();
    } catch (err) {
      this.notifyEnabled = false;
    }
  }

  async openSettings(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await notificationManager.openNotificationSettingsWithResult(context);
    } catch (err) {
      console.error(`open notification settings failed: ${JSON.stringify(err)}`);
    }
    await this.refresh();
    if (this.notifyEnabled) {
      await ReminderService.reconcile();
      AppStorage.setOrCreate<number>('medicineDataVersion', Date.now());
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

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: Space.md }) {
          this.notifyRow()
          this.row($r('app.string.reminder_rule'), $r('app.string.reminder_rule_value'))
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
    })
  }
}
