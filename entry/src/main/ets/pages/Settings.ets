import router from '@ohos.router';
import { common } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';

@Entry
@Component
struct Settings {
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
  }

  @Builder
  private row(label: ResourceStr, value: ResourceStr) {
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
    .padding(16)
    .borderRadius(12)
    .backgroundColor($r('app.color.bg_card'))
  }

  @Builder
  private notifyRow() {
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
          .height(30)
          .margin({ left: 12 })
          .backgroundColor($r('app.color.bg_page'))
          .fontColor($r('app.color.primary'))
          .onClick(() => {
            this.openSettings();
          })
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(12)
    .backgroundColor($r('app.color.bg_card'))
  }

  build() {
    Column({ space: 12 }) {
      Row() {
        Text($r('app.string.back'))
          .fontSize(16)
          .fontColor($r('app.color.primary'))
          .onClick(() => {
            router.back();
          })
        Blank()
        Text($r('app.string.settings_title'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Blank()
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      this.notifyRow()
      this.row($r('app.string.reminder_rule'), $r('app.string.reminder_rule_value'))
      this.row($r('app.string.data_note'), $r('app.string.data_note_value'))
      this.row($r('app.string.about'), $r('app.string.about_value'))
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 8 })
    .backgroundColor($r('app.color.bg_page'))
  }
}
