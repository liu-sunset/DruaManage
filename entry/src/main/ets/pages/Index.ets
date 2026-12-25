import { notificationManager } from '@kit.NotificationKit';
import { Medicine, MedicineStatus } from '../model/Medicine';
import { MedicineService } from '../service/MedicineService';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import { MedicationService } from '../service/MedicationService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { MedicationDayPlan, MedicationToday } from '../model/Medication';
import { diffDays, formatEpochDay, minutesOfDay, todayEpochDay } from '../common/DateUtils';
import { countdownDisplay, statusOf, statusText } from '../common/StatusUtils';
import { buildReminderPlan } from '../common/ReminderPlan';
import { MedicineRouteParam, EmptyRouteParam, MedicationRouteParam } from '../common/RouteParams';
import { formatMedicationTime, localDayKey } from '../common/MedicationRules';
import { LayoutClass, layoutClassForWidth, pageMarginForWidth, usesWideShell } from '../common/ResponsiveLayout';
import { LatestRead } from '../common/LatestRead';
import { EditMedicinePage } from './EditMedicine';
import { EditMedicationPage } from './EditMedication';
import { TodayMedicationPage } from './TodayMedication';
import { SettingsPage } from './Settings';
import { LayoutSize, MotionDuration, Radius, Space, TypeLine, TypeSize } from '../theme/Theme';

const HOME_OVERVIEW: string = 'HomeOverview';

@Entry
@Component
struct Index {
  @State unhandled: Medicine[] = [];
  @State handled: Medicine[] = [];
  @State activeTab: number = 0;
  @State notificationEnabled: boolean = true;
  @State selectedId: number = 0;
  @State pressedId: number = 0;
  @State focusMedicationPlanId: number = 0;
  @State medicationToday: MedicationToday = new MedicationToday();
  @State medicationLoaded: boolean = false;
  @State medicationLoadFailed: boolean = false;
  @State viewportWidth: number = 0;
  @StorageLink('pendingMedicineId') @Watch('onPendingMedicine') pendingMedicineId: number = -1;
  @StorageLink('medicineDataVersion') @Watch('onMedicineDataChanged') medicineDataVersion: number = 0;
  @StorageLink('pendingMedicationPlanId') @Watch('onPendingMedication') pendingMedicationPlanId: number = -1;
  @StorageLink('medicationDataVersion') @Watch('onMedicationDataChanged') medicationDataVersion: number = 0;
  @StorageLink('notificationPermissionVersion') @Watch('onNotificationPermissionChanged')
  notificationPermissionVersion: number = 0;
  pathStack: NavPathStack = new NavPathStack();
  private viewportReady: boolean = false;
  private notificationRead: LatestRead = new LatestRead();

  aboutToAppear(): void {
    this.loadData();
    this.loadMedicationToday();
    this.checkNotification();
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

  onNotificationPermissionChanged(): void {
    this.checkNotification();
  }

  onMedicineDataChanged(): void {
    this.selectedId = 0;
    this.pressedId = 0;
    this.checkNotification();
    this.loadData();
  }

  private onViewportWidth(width: number): void {
    if (!Number.isFinite(width) || width <= 0) {
      return;
    }
    this.viewportWidth = width;
    if (!this.viewportReady) {
      this.viewportReady = true;
      this.ensureLanding();
      this.consumePendingMedicine();
      this.consumePendingMedication();
    } else if (usesWideShell(width) && this.pathStack.getAllPathName().length === 0) {
      this.ensureLanding();
    }
  }

  private pushLanding(): void {
    this.pathStack.pushPathByName(HOME_OVERVIEW, new EmptyRouteParam(), false);
  }

  private ensureLanding(): void {
    if (this.pathStack.getAllPathName().length === 0) {
      this.pushLanding();
    }
  }

  /**
   * Root entries keep the overview beneath them, so a wide back gesture never
   * reveals an unhandled black pane. On compact widths the overview renders home.
   */
  private openRoot(name: string, param: Object): void {
    if (!this.viewportReady) {
      return;
    }
    this.pressedId = 0;
    this.pathStack.clear(false);
    this.pushLanding();
    if (name !== HOME_OVERVIEW) {
      this.pathStack.pushPathByName(name, param, false);
    }
  }

  private consumePendingMedicine(): void {
    if (!this.viewportReady) {
      return;
    }
    if (this.pendingMedicineId > 0) {
      const id = this.pendingMedicineId;
      this.pendingMedicineId = -1;
      this.openEdit(id);
    }
  }

  private consumePendingMedication(): void {
    if (!this.viewportReady) {
      return;
    }
    if (this.pendingMedicationPlanId > 0) {
      const id = this.pendingMedicationPlanId;
      this.pendingMedicationPlanId = -1;
      this.openMedicationToday(id);
    }
  }

  private openMedicationToday(planId: number): void {
    this.selectedId = 0;
    this.focusMedicationPlanId = planId;
    this.openRoot('TodayMedication', new MedicationRouteParam(planId));
  }

  private async loadMedicationToday(): Promise<void> {
    try {
      this.medicationToday = await MedicationService.getToday(localDayKey(new Date()));
      this.medicationLoadFailed = false;
    } catch (err) {
      this.medicationLoadFailed = true;
      console.error(`load medication today failed: ${(err as Error).message}`);
    } finally {
      this.medicationLoaded = true;
    }
  }

  private openEdit(id: number): void {
    this.selectedId = id;
    this.openRoot('EditMedicine', new MedicineRouteParam(id));
  }

  private openSettings(): void {
    this.selectedId = 0;
    this.openRoot('Settings', new EmptyRouteParam());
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
      this.medicationLoadFailed = false;
      this.medicationLoaded = true;
    }).catch((err: Error) => {
      this.medicationLoadFailed = true;
      this.medicationLoaded = true;
      console.error(`medication reconcile failed: ${err.message}`);
    });
  }

  async checkNotification(): Promise<void> {
    const read = this.notificationRead.begin();
    let enabled = false;
    try {
      enabled = await notificationManager.isNotificationEnabled();
    } catch (err) {
      enabled = false;
    }
    if (!this.notificationRead.isCurrent(read)) {
      return;
    }
    this.notificationEnabled = enabled;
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
      return $r('app.color.danger');
    }
    if (status === MedicineStatus.EXPIRING) {
      return $r('app.color.warning');
    }
    return $r('app.color.success');
  }

  private statusBackground(status: MedicineStatus): ResourceColor {
    if (status === MedicineStatus.EXPIRED) {
      return $r('app.color.danger_bg');
    }
    if (status === MedicineStatus.EXPIRING) {
      return $r('app.color.warning_bg');
    }
    return $r('app.color.success_bg');
  }

  private statusMark(status: MedicineStatus): string {
    return status === MedicineStatus.NORMAL ? '✓' : '!';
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
    this.pressedId = 0;
    await this.loadData();
  }

  private homeMargin(): number {
    if (usesWideShell(this.viewportWidth)) {
      return pageMarginForWidth(344);
    }
    return pageMarginForWidth(this.viewportWidth);
  }

  private landingMargin(): number {
    return pageMarginForWidth(this.viewportWidth);
  }

  private titleSize(): number {
    return usesWideShell(this.viewportWidth) ? TypeSize.pageTitleWide : TypeSize.pageTitleCompact;
  }

  private titleLine(): number {
    return usesWideShell(this.viewportWidth) ? TypeLine.pageTitleWide : TypeLine.pageTitleCompact;
  }

  private summaryActionLabel(): string {
    if (!this.medicationLoaded) {
      return '读取中';
    }
    if (this.medicationLoadFailed) {
      return '重新读取';
    }
    if (this.medicationToday.plans.length === 0) {
      return '制定计划';
    }
    return this.medicationToday.pendingCount > 0 ? '去打卡' : '查看计划';
  }

  private summaryAction(): void {
    if (!this.medicationLoaded) {
      return;
    }
    if (this.medicationLoadFailed) {
      this.loadMedicationToday();
      return;
    }
    if (this.medicationToday.plans.length === 0) {
      this.openRoot('EditMedication', new MedicationRouteParam(0));
      return;
    }
    this.openMedicationToday(0);
  }

  private landingHeadline(): string {
    if (!this.medicationLoaded) {
      return '正在读取今天的计划…';
    }
    if (this.medicationLoadFailed) {
      return '今天的计划暂时没读出来。';
    }
    if (this.medicationToday.plans.length === 0) {
      return '把每天的用药，\n安排得从容一些。';
    }
    if (this.medicationToday.pendingCount > 0) {
      return `今天还有 ${this.medicationToday.pendingCount} 项待打卡。`;
    }
    return '今天的用药已完成。';
  }

  private landingBody(): string {
    if (!this.medicationLoaded) {
      return '稍等一下，正在同步今天的清单。';
    }
    if (this.medicationLoadFailed) {
      return '请重新读取，已有的用药记录不会丢失。';
    }
    if (this.medicationToday.plans.length === 0) {
      return '制定一份每日计划，到点提醒，吃完一项就打卡一项。';
    }
    if (this.medicationToday.pendingCount > 0) {
      return `已服 ${this.medicationToday.completedCount} 项，共 ${this.medicationToday.totalCount} 项。完成一项，记下一项。`;
    }
    return `共 ${this.medicationToday.totalCount} 项，都已好好记录。`;
  }

  private landingActionLabel(): string {
    if (!this.medicationLoaded) {
      return '读取中';
    }
    if (this.medicationLoadFailed) {
      return '重新读取';
    }
    if (this.medicationToday.plans.length === 0) {
      return '新增用药计划';
    }
    return this.medicationToday.pendingCount > 0 ? '去打卡' : '查看今日计划';
  }

  private landingAction(): void {
    if (!this.medicationLoaded) {
      return;
    }
    if (this.medicationLoadFailed) {
      this.loadMedicationToday();
      return;
    }
    if (this.medicationToday.plans.length === 0) {
      this.openRoot('EditMedication', new MedicationRouteParam(0));
      return;
    }
    this.openMedicationToday(0);
  }

  private planKey(plan: MedicationDayPlan): string {
    return `${plan.id}_${plan.takenCount}_${plan.skippedCount}_${plan.pendingCount}_${plan.completed}`;
  }

  @Builder
  PageMap(name: string) {
    if (name === HOME_OVERVIEW) {
      this.landingDestination()
    } else if (name === 'EditMedicine') {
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
  landingDestination() {
    NavDestination() {
      if (usesWideShell(this.viewportWidth)) {
        this.wideLanding()
      } else {
        this.homeContent()
      }
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.canvas'))
    .onBackPressed(() => {
      // Wide screens keep the meaningful landing visible; compact screens pop
      // back to the Navigation home bar, whose content is identical.
      return usesWideShell(this.viewportWidth);
    })
  }

  @Builder
  wideLanding() {
    Scroll() {
      Row() {
        Column({ space: Space.xxl }) {
          Column({ space: Space.sm }) {
            Text(this.medicationToday.dayKey.length > 0 ? `今日用药 · ${this.medicationToday.dayKey}` : '今日用药')
              .fontSize(TypeSize.meta)
              .lineHeight(TypeLine.meta)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            Text(this.landingHeadline())
              .fontSize(TypeSize.display)
              .lineHeight(TypeLine.display)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
            Text(this.landingBody())
              .fontSize(TypeSize.body)
              .lineHeight(TypeLine.body)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
            Button(this.landingActionLabel())
              .fontSize(TypeSize.body)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.on_brand'))
              .height(52)
              .padding({ left: Space.lg, right: Space.lg })
              .borderRadius(Radius.md)
              .backgroundColor($r('app.color.brand'))
              .margin({ top: Space.md })
              .enabled(this.medicationLoaded)
              .onClick(() => {
                this.landingAction();
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          if (this.medicationToday.plans.length > 0) {
            Column({ space: Space.sm }) {
              Text('今天的计划')
                .fontSize(TypeSize.cardTitle)
                .lineHeight(TypeLine.cardTitle)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              ForEach(this.medicationToday.plans, (plan: MedicationDayPlan) => {
                Row({ space: Space.md }) {
                  Column({ space: Space.xxs }) {
                    Text(plan.name)
                      .fontSize(TypeSize.body)
                      .lineHeight(TypeLine.body)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                    Text(`${formatMedicationTime(plan.timeMinutes)} · 已服 ${plan.takenCount}/${plan.items.length}`)
                      .fontSize(TypeSize.meta)
                      .lineHeight(TypeLine.meta)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  Text(plan.completed ? '已完成' : `还有 ${plan.pendingCount} 项`)
                    .fontSize(TypeSize.label)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(plan.completed ? $r('app.color.success') : $r('app.color.on_brand_subtle'))
                    .padding({ left: Space.sm, right: Space.sm, top: Space.xxs, bottom: Space.xxs })
                    .borderRadius(Radius.xs)
                    .backgroundColor(plan.completed ? $r('app.color.success_bg') : $r('app.color.brand_subtle'))
                }
                .width('100%')
                .padding({ left: Space.md, right: Space.md, top: Space.md, bottom: Space.md })
                .borderRadius(Radius.md)
                .backgroundColor($r('app.color.surface'))
              }, (plan: MedicationDayPlan) => this.planKey(plan))
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (this.unhandled.length > 0) {
            Column({ space: Space.sm }) {
              Text('药箱里，最近要留意的')
                .fontSize(TypeSize.cardTitle)
                .lineHeight(TypeLine.cardTitle)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              ForEach(this.unhandled.slice(0, 2), (item: Medicine) => {
                Row({ space: Space.md }) {
                  Column({ space: Space.xxs }) {
                    Text(item.name)
                      .fontSize(TypeSize.body)
                      .lineHeight(TypeLine.body)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                    Text(`到期 ${formatEpochDay(item.expiryDay)} · ${countdownDisplay(diffDays(item.expiryDay))}`)
                      .fontSize(TypeSize.meta)
                      .lineHeight(TypeLine.meta)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  Text(statusText(statusOf(item.expiryDay)))
                    .fontSize(TypeSize.label)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.statusColor(statusOf(item.expiryDay)))
                }
                .width('100%')
                .padding({ left: Space.md, right: Space.md, top: Space.md, bottom: Space.md })
                .borderRadius(Radius.md)
                .backgroundColor($r('app.color.surface'))
              }, (item: Medicine) => this.rowKey(item))
              if (this.unhandled.length > 2) {
                Text(`还有 ${this.unhandled.length - 2} 件在左侧药箱里。`)
                  .fontSize(TypeSize.meta)
                  .lineHeight(TypeLine.meta)
                  .fontColor($r('app.color.text_secondary'))
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: 640 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({
        left: this.landingMargin(),
        right: this.landingMargin(),
        top: Space.xxxxl,
        bottom: Space.xxxxl
      })
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.canvas'))
    .scrollBar(BarState.Off)
  }

  @Builder
  homeContent() {
    Column() {
      this.header()
      Column({ space: Space.md }) {
        this.medicationSummary()
        if (!this.notificationEnabled) {
          this.notifyBanner()
        }
        this.tabs()
      }
      .width('100%')
      .padding({ left: this.homeMargin(), right: this.homeMargin() })

      if (this.activeTab === 0) {
        if (this.unhandled.length === 0) {
          this.emptyState(true)
        } else {
          this.unhandledList()
        }
      } else {
        if (this.handled.length === 0) {
          this.emptyState(false)
        } else {
          this.handledList()
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.canvas'))
  }

  @Builder
  header() {
    Row({ space: Space.xs }) {
      Text($r('app.string.home_title'))
        .fontSize(this.titleSize())
        .lineHeight(this.titleLine())
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Button($r('app.string.settings_title'))
        .fontSize(TypeSize.body)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_secondary'))
        .height(LayoutSize.minTouch)
        .padding({ left: Space.sm, right: Space.sm })
        .borderRadius(Radius.sm)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.openSettings();
        })
      Button($r('app.string.new_medicine'))
        .fontSize(TypeSize.body)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.on_brand'))
        .height(LayoutSize.minTouch)
        .padding({ left: Space.md, right: Space.md })
        .borderRadius(Radius.md)
        .backgroundColor($r('app.color.brand'))
        .onClick(() => {
          this.openEdit(0);
        })
    }
    .width('100%')
    .padding({ left: this.homeMargin(), right: this.homeMargin(), top: Space.lg, bottom: Space.md })
  }

  @Builder
  medicationSummary() {
    Row({ space: Space.md }) {
      Column({ space: Space.xxs }) {
        Text('今日用药')
          .fontSize(TypeSize.meta)
          .lineHeight(TypeLine.meta)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
        if (!this.medicationLoaded) {
          Text('正在读取今天的计划…')
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
        } else if (this.medicationLoadFailed) {
          Text('暂时没有读到今日用药')
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('已有记录不会丢失，请重新读取。')
            .fontSize(TypeSize.meta)
            .lineHeight(TypeLine.meta)
            .fontColor($r('app.color.text_secondary'))
        } else if (this.medicationToday.plans.length === 0) {
          Text('还没有用药计划')
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('每天要吃的药，\n先写下来。')
            .fontSize(TypeSize.meta)
            .lineHeight(TypeLine.meta)
            .fontColor($r('app.color.text_secondary'))
        } else if (this.medicationToday.pendingCount > 0) {
          Text(`还有 ${this.medicationToday.pendingCount} 项待打卡`)
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(`今日共 ${this.medicationToday.totalCount} 项，已服 ${this.medicationToday.completedCount} 项。`)
            .fontSize(TypeSize.meta)
            .lineHeight(TypeLine.meta)
            .fontColor($r('app.color.text_secondary'))
        } else {
          Text('今天的用药已完成')
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.success'))
          Text(`今日 ${this.medicationToday.totalCount} 项，\n都已好好记录。`)
            .fontSize(TypeSize.meta)
            .lineHeight(TypeLine.meta)
            .fontColor($r('app.color.text_secondary'))
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button(this.summaryActionLabel())
        .fontSize(TypeSize.body)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.on_secondary'))
        .height(LayoutSize.minTouch)
        .padding({ left: Space.md, right: Space.md })
        .borderRadius(Radius.md)
        .backgroundColor($r('app.color.secondary'))
        .enabled(this.medicationLoaded)
        .onClick(() => {
          this.summaryAction();
        })
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.lg)
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  notifyBanner() {
    Row({ space: Space.xs }) {
      Text('通知未开启，到期提醒暂时不会响起。')
        .fontSize(TypeSize.meta)
        .lineHeight(TypeLine.meta)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      Button($r('app.string.go_enable'))
        .fontSize(TypeSize.body)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.on_brand'))
        .height(LayoutSize.minTouch)
        .padding({ left: Space.sm, right: Space.sm })
        .borderRadius(Radius.sm)
        .backgroundColor($r('app.color.brand'))
        .onClick(() => {
          this.openSettings();
        })
    }
    .width('100%')
    .padding({ left: Space.md, right: Space.xs, top: Space.xs, bottom: Space.xs })
    .borderRadius(Radius.md)
    .border({ width: 1, color: $r('app.color.warning_border') })
    .backgroundColor($r('app.color.warning_bg'))
    .transition(TransitionEffect.OPACITY.animation({ duration: MotionDuration.short }))
  }

  @Builder
  tabs() {
    Row({ space: Space.xs }) {
      this.tab($r('app.string.tab_unhandled'), 0)
      this.tab($r('app.string.tab_handled'), 1)
    }
    .width('100%')
    .border({ width: { bottom: 1 }, color: $r('app.color.divider') })
  }

  @Builder
  tab(label: ResourceStr, index: number) {
    Column({ space: Space.xs }) {
      Text(label)
        .fontSize(TypeSize.body)
        .lineHeight(TypeLine.body)
        .fontWeight(this.activeTab === index ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.activeTab === index ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
      Row()
        .width(this.activeTab === index ? 28 : 0)
        .height(3)
        .borderRadius(2)
        .backgroundColor($r('app.color.brand_ink'))
    }
    .height(LayoutSize.minTouch)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Space.md, right: Space.md })
    .onClick(() => {
      this.activeTab = index;
    })
  }

  @Builder
  unhandledList() {
    List({ space: Space.lg }) {
      this.section($r('app.string.expiring_count_label'), MedicineStatus.EXPIRING)
      this.section($r('app.string.expired_count_label'), MedicineStatus.EXPIRED)
      this.section($r('app.string.normal_label'), MedicineStatus.NORMAL)
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: this.homeMargin(), right: this.homeMargin(), top: Space.lg, bottom: Space.xl })
    .scrollBar(BarState.Off)
  }

  @Builder
  section(label: ResourceStr, status: MedicineStatus) {
    if (this.byStatus(status).length > 0) {
      ListItem() {
        Column({ space: Space.sm }) {
          Row({ space: Space.xs }) {
            Text(label)
              .fontSize(TypeSize.section)
              .lineHeight(TypeLine.section)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
            Text('· ' + this.byStatus(status).length.toString())
              .fontSize(TypeSize.meta)
              .lineHeight(TypeLine.meta)
              .fontColor($r('app.color.text_secondary'))
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Column() {
            ForEach(this.byStatus(status), (item: Medicine, index: number) => {
              this.itemRow(item, true)
              if (index < this.byStatus(status).length - 1) {
                Divider()
                  .strokeWidth(1)
                  .color($r('app.color.divider'))
                  .margin({ left: Space.md, right: Space.md })
              }
            }, (item: Medicine) => this.rowKey(item))
          }
          .width('100%')
          .borderRadius(Radius.lg)
          .backgroundColor($r('app.color.surface'))
          .clip(true)
        }
        .width('100%')
      }
    }
  }

  @Builder
  handledList() {
    List() {
      ListItem() {
        Column() {
          ForEach(this.handled, (item: Medicine, index: number) => {
            this.itemRow(item, false)
            if (index < this.handled.length - 1) {
              Divider()
                .strokeWidth(1)
                .color($r('app.color.divider'))
                .margin({ left: Space.md, right: Space.md })
            }
          }, (item: Medicine) => this.rowKey(item))
        }
        .width('100%')
        .borderRadius(Radius.lg)
        .backgroundColor($r('app.color.surface'))
        .clip(true)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: this.homeMargin(), right: this.homeMargin(), top: Space.lg, bottom: Space.xl })
    .scrollBar(BarState.Off)
  }

  @Builder
  itemRow(item: Medicine, isUnhandled: boolean) {
    Row({ space: Space.sm }) {
      Column({ space: Space.xs }) {
        Text(item.name)
          .fontSize(TypeSize.cardTitle)
          .lineHeight(TypeLine.cardTitle)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .width('100%')
        if (item.spec.length > 0) {
          Text('规格 ' + item.spec)
            .fontSize(TypeSize.meta)
            .lineHeight(TypeLine.meta)
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
        }
        Row({ space: Space.xs }) {
          Row({ space: 3 }) {
            Text(this.statusMark(statusOf(item.expiryDay)))
              .fontSize(TypeSize.caption)
              .lineHeight(TypeLine.caption)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.statusColor(statusOf(item.expiryDay)))
            Text(statusText(statusOf(item.expiryDay)))
              .fontSize(TypeSize.label)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.statusColor(statusOf(item.expiryDay)))
          }
          .padding({ left: Space.xs, right: Space.xs, top: 3, bottom: 3 })
          .borderRadius(Radius.xs)
          .backgroundColor(this.statusBackground(statusOf(item.expiryDay)))

          if (this.missingReminder(item)) {
            Text($r('app.string.not_built_warning'))
              .fontSize(TypeSize.caption)
              .lineHeight(TypeLine.caption)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.warning'))
              .padding({ left: Space.xs, right: Space.xs, top: 3, bottom: 3 })
              .borderRadius(Radius.xs)
              .border({ width: 1, color: $r('app.color.warning_border') })
          }
        }
        Text(`到期 ${formatEpochDay(item.expiryDay)} · ${countdownDisplay(diffDays(item.expiryDay))}`)
          .fontSize(TypeSize.meta)
          .lineHeight(TypeLine.meta)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (isUnhandled) {
        Button($r('app.string.buy_new'))
          .fontSize(TypeSize.meta)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.on_secondary'))
          .height(LayoutSize.minSmallTarget)
          .padding({ left: Space.sm, right: Space.sm })
          .borderRadius(Radius.sm)
          .backgroundColor($r('app.color.secondary'))
          .onClick(() => {
            this.markHandled(item);
          })
      }
    }
    .width('100%')
    .padding({ left: Space.md, right: Space.md, top: Space.lg, bottom: Space.lg })
    .backgroundColor(this.selectedId === item.id ? $r('app.color.brand_subtle') :
      (this.pressedId === item.id ? $r('app.color.surface_muted') : Color.Transparent))
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressedId = item.id;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        if (this.pressedId === item.id) {
          this.pressedId = 0;
        }
      }
    })
    .onClick(() => {
      this.openEdit(item.id);
    })
  }

  @Builder
  emptyState(isUnhandled: boolean) {
    Column({ space: Space.sm }) {
      Text(isUnhandled ? '还没有要处理的药品' : '还没有已处理的药品')
        .fontSize(TypeSize.section)
        .lineHeight(TypeLine.section)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
      Text(isUnhandled ? '记录家里的药品和到期日，快到期的会放在这里提醒你。' :
        '把已经买好新药的药品标记为「已购新药」，它们会收在这里。')
        .fontSize(TypeSize.body)
        .lineHeight(TypeLine.body)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
      if (isUnhandled) {
        Button($r('app.string.new_medicine'))
          .fontSize(TypeSize.body)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.on_brand'))
          .height(52)
          .padding({ left: Space.lg, right: Space.lg })
          .borderRadius(Radius.md)
          .backgroundColor($r('app.color.brand'))
          .margin({ top: Space.sm })
          .onClick(() => {
            this.openEdit(0);
          })
      }
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding({ left: Space.xl, right: Space.xl, bottom: Space.xxxxl })
    .transition(TransitionEffect.OPACITY.animation({ duration: MotionDuration.short }))
  }

  build() {
    Row() {
      Navigation(this.pathStack) {
        this.homeContent()
      }
      .mode(NavigationMode.Auto)
      .navBarWidth('344vp')
      .hideTitleBar(true)
      .navDestination(this.PageMap)
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 1440 })
      .backgroundColor($r('app.color.canvas'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.canvas'))
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      this.onViewportWidth(Number(newValue.width));
    })
  }
}
