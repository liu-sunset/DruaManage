import { notificationManager } from '@kit.NotificationKit';
import { Medicine, MedicineStatus } from '../model/Medicine';
import { MedicineService } from '../service/MedicineService';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import { MedicationService } from '../service/MedicationService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { MedicationToday } from '../model/Medication';
import { diffDays, formatEpochDay, minutesOfDay, todayEpochDay } from '../common/DateUtils';
import { countdownText, statusOf } from '../common/StatusUtils';
import { buildReminderPlan } from '../common/ReminderPlan';
import { MedicineRouteParam, EmptyRouteParam } from '../common/RouteParams';
import { MedicationRouteParam } from '../common/RouteParams';
import { localDayKey } from '../common/MedicationRules';
import { openRootDestination, RootNavigationStack } from '../common/AppNavigation';
import { EditMedicinePage } from './EditMedicine';
import { EditMedicationPage } from './EditMedication';
import { TodayMedicationPage } from './TodayMedication';
import { SettingsPage } from './Settings';
import { Space, Radius, MotionDuration } from '../theme/Theme';

class NavStackAdapter implements RootNavigationStack {
  private stack: NavPathStack;

  constructor(stack: NavPathStack) {
    this.stack = stack;
  }

  clear(animated?: boolean): void {
    this.stack.clear(animated);
  }

  pushPathByName(name: string, param: Object): void {
    this.stack.pushPathByName(name, param);
  }
}

@Entry
@Component
struct Index {
  @State unhandled: Medicine[] = [];
  @State handled: Medicine[] = [];
  @State activeTab: number = 0;
  @State notificationEnabled: boolean = true;
  @State selectedId: number = 0;
  @State focusMedicationPlanId: number = 0;
  @State medicationToday: MedicationToday = new MedicationToday();
  @StorageLink('pendingMedicineId') @Watch('onPendingMedicine') pendingMedicineId: number = -1;
  @StorageLink('medicineDataVersion') @Watch('onMedicineDataChanged') medicineDataVersion: number = 0;
  @StorageLink('pendingMedicationPlanId') @Watch('onPendingMedication') pendingMedicationPlanId: number = -1;
  @StorageLink('medicationDataVersion') @Watch('onMedicationDataChanged') medicationDataVersion: number = 0;
  pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.loadData();
    this.loadMedicationToday();
    this.checkNotification();
    this.consumePendingMedicine();
    this.consumePendingMedication();
  }

  onPageShow(): void {
    this.loadData();
    this.loadMedicationToday();
  }

  onPendingMedicine(): void {
    this.consumePendingMedicine();
  }

  onPendingMedication(): void {
    this.consumePendingMedication();
  }

  onMedicationDataChanged(): void {
    this.loadMedicationToday();
  }

  onMedicineDataChanged(): void {
    this.selectedId = 0;
    this.checkNotification();
    this.loadData();
  }

  private consumePendingMedicine(): void {
    if (this.pendingMedicineId > 0) {
      const id = this.pendingMedicineId;
      this.pendingMedicineId = -1;
      this.openEdit(id);
    }
  }

  private consumePendingMedication(): void {
    if (this.pendingMedicationPlanId > 0) {
      const id = this.pendingMedicationPlanId;
      this.pendingMedicationPlanId = -1;
      this.openMedicationToday(id);
    }
  }

  private openMedicationToday(planId: number): void {
    this.selectedId = 0;
    this.focusMedicationPlanId = planId;
    openRootDestination(new NavStackAdapter(this.pathStack), 'TodayMedication', new MedicationRouteParam(planId));
  }

  private async loadMedicationToday(): Promise<void> {
    try {
      this.medicationToday = await MedicationService.getToday(localDayKey(new Date()));
    } catch (err) {
      console.error(`load medication today failed: ${(err as Error).message}`);
    }
  }

  private openEdit(id: number): void {
    this.selectedId = id;
    openRootDestination(new NavStackAdapter(this.pathStack), 'EditMedicine', new MedicineRouteParam(id));
  }

  private openSettings(): void {
    this.selectedId = 0;
    openRootDestination(new NavStackAdapter(this.pathStack), 'Settings', new EmptyRouteParam());
  }

  async loadData(): Promise<void> {
    const active = await MedicineService.list(false);
    const done = await MedicineService.list(true);
    this.applyUnhandled(active);
    this.handled = this.sorted(done);
    ReminderService.reconcile().then(() => {
      return MedicineService.list(false);
    }).then((list: Medicine[]) => {
      this.applyUnhandled(list);
    }).catch((err: Error) => {
      console.error(`reconcile failed: ${err.message}`);
    });
    MedicationReminderService.reconcile().then(() => {
      return MedicationService.getToday(localDayKey(new Date()));
    }).then((today: MedicationToday) => {
      this.medicationToday = today;
    }).catch((err: Error) => {
      console.error(`medication reconcile failed: ${err.message}`);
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

  private applyUnhandled(list: Medicine[]): void {
    this.unhandled = this.sorted(list);
  }

  private byStatus(status: MedicineStatus): Medicine[] {
    const today = todayEpochDay();
    return this.unhandled.filter((m: Medicine) => statusOf(m.expiryDay, today) === status);
  }

  private rowKey(item: Medicine): string {
    return item.id.toString() + '_' + item.updatedAt.toString();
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

  private missingReminder(m: Medicine): boolean {
    const settings = ReminderSettingsService.get();
    const plan = buildReminderPlan(m.expiryDay, todayEpochDay(), settings, minutesOfDay(), m.firstReminded);
    return (plan.first && m.reminderT7 === 0) || (plan.expiry && m.reminderT0 === 0);
  }

  private async markHandled(m: Medicine): Promise<void> {
    await ReminderService.cancelFor(m);
    await MedicineService.setHandled(m.id, true);
    if (this.selectedId === m.id) {
      this.selectedId = 0;
    }
    await this.loadData();
  }

  @Builder
  PageMap(name: string) {
    if (name === 'EditMedicine') {
      EditMedicinePage({ pathStack: this.pathStack })
    } else if (name === 'EditMedication') {
      EditMedicationPage({ pathStack: this.pathStack })
    } else if (name === 'TodayMedication') {
      TodayMedicationPage({ pathStack: this.pathStack, focusPlanId: this.focusMedicationPlanId })
    } else if (name === 'Settings') {
      SettingsPage()
    }
  }

  @Builder
  homeContent() {
    Column() {
      this.header()
      this.medicationSummary()
      Column({ space: Space.md }) {
        if (!this.notificationEnabled) {
          this.notifyBanner()
        }
        this.tabs()
      }
      .width('100%')
      .padding({ left: Space.pageMargin, right: Space.pageMargin })
      if (this.activeTab === 0) {
        if (this.unhandled.length === 0) {
          this.emptyState($r('app.string.empty_list'))
        } else {
          this.unhandledList()
        }
      } else {
        if (this.handled.length === 0) {
          this.emptyState($r('app.string.empty_detail'))
        } else {
          this.handledList()
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }

  @Builder
  medicationSummary() {
    Row({ space: Space.md }) {
      Column({ space: 4 }) {
        Text('今日用药')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        if (this.medicationToday.plans.length === 0) {
          Text('还没有计划，制定每天要吃的药')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
        } else if (this.medicationToday.completedCount === this.medicationToday.totalCount) {
          Text('今天 ' + this.medicationToday.totalCount + ' 项已全部完成')
            .fontSize(13)
            .fontColor($r('app.color.status_success'))
        } else {
          Text('还有 ' + this.medicationToday.pendingCount + ' 项待完成 · 共 ' +
            this.medicationToday.totalCount + ' 项')
            .fontSize(13)
            .fontColor($r('app.color.status_warning'))
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text(this.medicationToday.plans.length > 0 && this.medicationToday.pendingCount > 0 ? '去打卡' : '查看计划')
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.primary'))
        .padding({ left: Space.md, right: Space.md, top: Space.sm, bottom: Space.sm })
        .borderRadius(Radius.pill)
        .backgroundColor($r('app.color.primary_subtle'))
    }
    .width('calc(100% - 32vp)')
    .padding(Space.lg)
    .borderRadius(Radius.card)
    .backgroundColor($r('app.color.bg_card'))
    .margin({ left: Space.pageMargin, right: Space.pageMargin, bottom: Space.sm })
    .onClick(() => {
      this.openMedicationToday(0);
    })
  }

  @Builder
  header() {
    Row({ space: Space.sm }) {
      Text($r('app.string.home_title'))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Button($r('app.string.settings_title'))
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .height(40)
        .padding({ left: Space.lg, right: Space.lg })
        .borderRadius(Radius.pill)
        .backgroundColor($r('app.color.bg_card'))
        .onClick(() => {
          this.openSettings();
        })
      Button($r('app.string.new_medicine'))
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.on_primary'))
        .height(40)
        .padding({ left: Space.lg, right: Space.lg })
        .borderRadius(Radius.pill)
        .backgroundColor($r('app.color.primary'))
        .onClick(() => {
          this.openEdit(0);
        })
    }
    .width('100%')
    .padding({ left: Space.pageMargin, right: Space.pageMargin, top: Space.md, bottom: Space.sm })
  }

  @Builder
  notifyBanner() {
    Row({ space: Space.sm }) {
      Text($r('app.string.notify_off_banner'))
        .fontSize(14)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Text($r('app.string.go_enable'))
        .fontSize(14)
        .fontColor($r('app.color.primary'))
    }
    .width('100%')
    .padding({ left: Space.lg, right: Space.lg, top: Space.md, bottom: Space.md })
    .borderRadius(Radius.card)
    .backgroundColor($r('app.color.status_warning_bg'))
    .onClick(() => {
      this.openSettings();
    })
    .transition(TransitionEffect.OPACITY.animation({ duration: MotionDuration.short }))
  }

  @Builder
  tabs() {
    Row({ space: Space.sm }) {
      this.tab($r('app.string.tab_unhandled'), 0)
      this.tab($r('app.string.tab_handled'), 1)
    }
    .width('100%')
    .padding({ left: 2, right: 2, top: 2, bottom: 2 })
  }

  @Builder
  tab(label: ResourceStr, index: number) {
    Text(label)
      .fontSize(15)
      .fontWeight(this.activeTab === index ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.activeTab === index ? $r('app.color.primary') : $r('app.color.text_secondary'))
      .textAlign(TextAlign.Center)
      .padding({ left: Space.lg, right: Space.lg, top: Space.sm, bottom: Space.sm })
      .borderRadius(Radius.pill)
      .backgroundColor(this.activeTab === index ? $r('app.color.bg_card') : Color.Transparent)
      .onClick(() => {
        this.activeTab = index;
      })
  }

  @Builder
  unhandledList() {
    List({ space: Space.sm }) {
      this.section($r('app.string.expiring_count_label'), MedicineStatus.EXPIRING)
      this.section($r('app.string.expired_count_label'), MedicineStatus.EXPIRED)
      this.section($r('app.string.normal_label'), MedicineStatus.NORMAL)
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: Space.pageMargin, right: Space.pageMargin, top: Space.sm, bottom: Space.sm })
    .scrollBar(BarState.Off)
  }

  @Builder
  section(label: ResourceStr, status: MedicineStatus) {
    if (this.byStatus(status).length > 0) {
      ListItemGroup({ header: this.sectionHeader(label, status) }) {
        ForEach(this.byStatus(status), (item: Medicine) => {
          ListItem() {
            this.itemRow(item, true)
          }
        }, (item: Medicine) => this.rowKey(item))
      }
    }
  }

  @Builder
  sectionHeader(label: ResourceStr, status: MedicineStatus) {
    Row({ space: Space.xs }) {
      Text(label)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
      Text(this.byStatus(status).length.toString())
        .fontSize(13)
        .fontColor($r('app.color.text_tertiary'))
    }
    .width('100%')
    .padding({ top: Space.sm, bottom: Space.xs })
  }

  @Builder
  handledList() {
    List({ space: Space.sm }) {
      ForEach(this.handled, (item: Medicine) => {
        ListItem() {
          this.itemRow(item, false)
        }
      }, (item: Medicine) => this.rowKey(item))
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: Space.pageMargin, right: Space.pageMargin, top: Space.sm, bottom: Space.sm })
    .scrollBar(BarState.Off)
  }

  @Builder
  itemRow(item: Medicine, isUnhandled: boolean) {
    Row({ space: Space.md }) {
      Circle({ width: 10, height: 10 })
        .fill(this.statusColor(statusOf(item.expiryDay)))
      Column({ space: 4 }) {
        Row({ space: Space.sm }) {
          Text(item.name)
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
          if (item.spec.length > 0) {
            Text(item.spec)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
          }
          Blank()
          if (this.missingReminder(item)) {
            Text($r('app.string.not_built_warning'))
              .fontSize(11)
              .fontColor($r('app.color.status_warning'))
              .padding({ left: Space.sm, right: Space.sm, top: 2, bottom: 2 })
              .borderRadius(Radius.pill)
              .backgroundColor($r('app.color.status_warning_bg'))
              .flexShrink(0)
          }
        }
        .width('100%')
        Text(`${formatEpochDay(item.expiryDay)} · ${countdownText(diffDays(item.expiryDay))}`)
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      if (isUnhandled) {
        Button($r('app.string.buy_new'))
          .fontSize(13)
          .fontColor($r('app.color.primary'))
          .height(32)
          .padding({ left: Space.md, right: Space.md })
          .borderRadius(Radius.pill)
          .backgroundColor($r('app.color.primary_subtle'))
          .onClick(() => {
            this.markHandled(item);
          })
      }
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.card)
    .backgroundColor(this.selectedId === item.id ? $r('app.color.primary_subtle') : $r('app.color.bg_card'))
    .onClick(() => {
      this.openEdit(item.id);
    })
  }

  @Builder
  emptyState(message: ResourceStr) {
    Column({ space: Space.sm }) {
      Text(message)
        .fontSize(14)
        .fontColor($r('app.color.text_tertiary'))
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding(Space.xl)
    .transition(TransitionEffect.OPACITY.animation({ duration: MotionDuration.short }))
  }

  build() {
    Navigation(this.pathStack) {
      this.homeContent()
    }
    .mode(NavigationMode.Auto)
    .navBarWidth('360vp')
    .hideTitleBar(true)
    .navDestination(this.PageMap)
  }
}
