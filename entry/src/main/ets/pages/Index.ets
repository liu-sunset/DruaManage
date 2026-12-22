import router from '@ohos.router';
import { notificationManager } from '@kit.NotificationKit';
import { Medicine, MedicineStatus } from '../model/Medicine';
import { MedicineService } from '../service/MedicineService';
import { ReminderService } from '../service/ReminderService';
import { diffDays, formatEpochDay, todayEpochDay } from '../common/DateUtils';
import { statusOf } from '../common/StatusUtils';
import { buildReminderPlan } from '../common/ReminderPlan';

@Entry
@Component
struct Index {
  @State unhandled: Medicine[] = [];
  @State handled: Medicine[] = [];
  @State activeTab: number = 0;
  @State notificationEnabled: boolean = true;

  aboutToAppear(): void {
    this.loadData();
    this.checkNotification();
  }

  onPageShow(): void {
    this.loadData();
  }

  async loadData(): Promise<void> {
    const active = await MedicineService.list(false);
    const done = await MedicineService.list(true);
    this.unhandled = this.sorted(active);
    this.handled = done;
    ReminderService.reconcile().then(() => {
      return MedicineService.list(false);
    }).then((list: Medicine[]) => {
      this.unhandled = this.sorted(list);
    }).catch((err: Error) => {
      console.error(`reconcile failed: ${err.message}`);
    });
  }

  async checkNotification(): Promise<void> {
    try {
      this.notificationEnabled = await notificationManager.isNotificationEnabled();
    } catch (err) {
      this.notificationEnabled = false;
    }
  }

  private sorted(list: Medicine[]): Medicine[] {
    const arr = list.slice();
    const today = todayEpochDay();
    arr.sort((a: Medicine, b: Medicine) => {
      const pa = this.priority(a, today);
      const pb = this.priority(b, today);
      if (pa !== pb) {
        return pa - pb;
      }
      return a.expiryDay - b.expiryDay;
    });
    return arr;
  }

  private priority(m: Medicine, today: number): number {
    const status = statusOf(m.expiryDay, today);
    if (status === MedicineStatus.EXPIRING) {
      return 0;
    }
    if (status === MedicineStatus.EXPIRED) {
      return 1;
    }
    return 2;
  }

  private expiringCount(): number {
    const today = todayEpochDay();
    let count = 0;
    for (const m of this.unhandled) {
      if (statusOf(m.expiryDay, today) === MedicineStatus.EXPIRING) {
        count++;
      }
    }
    return count;
  }

  private expiredCount(): number {
    const today = todayEpochDay();
    let count = 0;
    for (const m of this.unhandled) {
      if (statusOf(m.expiryDay, today) === MedicineStatus.EXPIRED) {
        count++;
      }
    }
    return count;
  }

  private statusColor(status: MedicineStatus): ResourceColor {
    if (status === MedicineStatus.EXPIRED) {
      return $r('app.color.status_danger');
    }
    if (status === MedicineStatus.EXPIRING) {
      return $r('app.color.status_warning');
    }
    return $r('app.color.status_success');
  }

  private daysText(m: Medicine): string {
    const d = diffDays(m.expiryDay);
    if (d < 0) {
      return `已过期 ${-d} 天`;
    }
    if (d === 0) {
      return '今天到期';
    }
    return `剩余 ${d} 天`;
  }

  private missingReminder(m: Medicine): boolean {
    const plan = buildReminderPlan(m.expiryDay);
    return (plan.t7 && m.reminderT7 === 0) || (plan.t0 && m.reminderT0 === 0);
  }

  private async markHandled(m: Medicine): Promise<void> {
    await ReminderService.cancelFor(m);
    await MedicineService.setHandled(m.id, true);
    await this.loadData();
  }

  @Builder
  private header() {
    Row() {
      Text($r('app.string.home_title'))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Text($r('app.string.settings_title'))
        .fontSize(16)
        .fontColor($r('app.color.primary'))
        .margin({ right: 20 })
        .onClick(() => {
          router.pushUrl({ url: 'pages/Settings' });
        })
      Text($r('app.string.new_medicine'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.primary'))
        .onClick(() => {
          router.pushUrl({ url: 'pages/EditMedicine' });
        })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }

  @Builder
  private summaryCard() {
    Row() {
      Column({ space: 4 }) {
        Text(`${this.expiringCount()}`)
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.status_warning'))
        Text($r('app.string.expiring_count_label'))
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
      }
      .layoutWeight(1)
      Divider().vertical(true).height(36).color($r('app.color.divider'))
      Column({ space: 4 }) {
        Text(`${this.expiredCount()}`)
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.status_danger'))
        Text($r('app.string.expired_count_label'))
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
      }
      .layoutWeight(1)
    }
    .width('100%')
    .padding(16)
    .borderRadius(16)
    .backgroundColor($r('app.color.bg_card'))
    .margin({ left: 16, right: 16, top: 4 })
  }

  @Builder
  private notifyBanner() {
    Row({ space: 8 }) {
      Text($r('app.string.notify_off_banner'))
        .fontSize(14)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Text($r('app.string.go_enable'))
        .fontSize(14)
        .fontColor($r('app.color.primary'))
    }
    .width('100%')
    .padding(12)
    .borderRadius(12)
    .backgroundColor($r('app.color.bg_card'))
    .margin({ left: 16, right: 16, top: 8 })
    .onClick(() => {
      router.pushUrl({ url: 'pages/Settings' });
    })
  }

  @Builder
  private tabs() {
    Row({ space: 8 }) {
      Text($r('app.string.tab_unhandled'))
        .fontSize(16)
        .fontColor(this.activeTab === 0 ? $r('app.color.primary') : $r('app.color.text_secondary'))
        .fontWeight(this.activeTab === 0 ? FontWeight.Medium : FontWeight.Normal)
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .borderRadius(18)
        .backgroundColor(this.activeTab === 0 ? $r('app.color.bg_card') : Color.Transparent)
        .onClick(() => {
          this.activeTab = 0;
        })
      Text($r('app.string.tab_handled'))
        .fontSize(16)
        .fontColor(this.activeTab === 1 ? $r('app.color.primary') : $r('app.color.text_secondary'))
        .fontWeight(this.activeTab === 1 ? FontWeight.Medium : FontWeight.Normal)
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .borderRadius(18)
        .backgroundColor(this.activeTab === 1 ? $r('app.color.bg_card') : Color.Transparent)
        .onClick(() => {
          this.activeTab = 1;
        })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12 })
  }

  @Builder
  private listSection(list: Medicine[], isUnhandled: boolean) {
    List({ space: 8 }) {
      ForEach(list, (item: Medicine) => {
        ListItem() {
          this.itemRow(item, isUnhandled)
        }
      }, (item: Medicine) => item.id.toString())
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  private itemRow(item: Medicine, isUnhandled: boolean) {
    Row({ space: 12 }) {
      Circle({ width: 10, height: 10 })
        .fill(this.statusColor(statusOf(item.expiryDay)))
      Column({ space: 4 }) {
        Row({ space: 8 }) {
          Text(item.name)
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
          if (item.spec.length > 0) {
            Text(item.spec)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
          }
        }
        .width('100%')
        Text(`到期 ${formatEpochDay(item.expiryDay)} · ${this.daysText(item)}`)
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
        if (this.missingReminder(item)) {
          Text($r('app.string.not_built_warning'))
            .fontSize(12)
            .fontColor($r('app.color.status_warning'))
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (isUnhandled) {
        Button($r('app.string.buy_new'))
          .fontSize(13)
          .height(30)
          .backgroundColor($r('app.color.bg_page'))
          .fontColor($r('app.color.primary'))
          .onClick(() => {
            this.markHandled(item);
          })
      }
    }
    .width('100%')
    .padding(14)
    .borderRadius(14)
    .backgroundColor($r('app.color.bg_card'))
    .onClick(() => {
      router.pushUrl({
        url: 'pages/EditMedicine',
        params: { medicineId: item.id }
      });
    })
  }

  build() {
    Column() {
      this.header()
      this.summaryCard()
      if (!this.notificationEnabled) {
        this.notifyBanner()
      }
      this.tabs()
      if (this.activeTab === 0) {
        this.listSection(this.unhandled, true)
      } else {
        this.listSection(this.handled, false)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}
