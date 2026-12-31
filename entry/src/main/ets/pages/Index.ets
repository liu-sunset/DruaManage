import { atRoot, journalButtonWidth } from '../common/AppNavigation';
import { InkHeader } from '../components/InkHeader';
import { createImmersiveTitleOptions } from '../common/TitleMaterial';
import { notificationManager } from '@kit.NotificationKit';
import { Medicine, MedicineStatus } from '../model/Medicine';
import { MedicineService } from '../service/MedicineService';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import { MedicationService } from '../service/MedicationService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { INK, packageArt, showNote } from '../theme/Ink';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { MedicationDayItem, MedicationCheckStatus, MedicationDayPlan, MedicationToday } from '../model/Medication';
import { diffDays, formatEpochDay, minutesOfDay, todayEpochDay } from '../common/DateUtils';
import { countdownDisplay, statusText } from '../common/StatusUtils';
import { buildReminderPlan } from '../common/ReminderPlan';
import { MedicineRouteParam, EmptyRouteParam, MedicationRouteParam } from '../common/RouteParams';
import { formatMedicationTime, localDayKey } from '../common/MedicationRules';
import { LatestRead } from '../common/LatestRead';
import { EditMedicinePage } from './EditMedicine';
import { EditMedicationPage } from './EditMedication';
import { TodayMedicationPage } from './TodayMedication';
import { SettingsPage } from './Settings';

@Entry
@Component
struct Index {
  @State unhandled: Medicine[] = [];
  @State handled: Medicine[] = [];
  @State activeTab: number = 0;
  @State notificationEnabled: boolean = true;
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

  @State nowMinutes: number = minutesOfDay();
  private timeRefresh: number = -1;

  aboutToAppear(): void {
    this.getUIContext().getFont().registerFont({
      familyName: INK, familySrc: $rawfile('MaShanZheng.ttf')
    });
    this.loadData();
    this.loadMedicationToday();
    this.checkNotification();
  }

  onPageHide(): void {
    clearInterval(this.timeRefresh);
  }

  onPageShow(): void {
    clearInterval(this.timeRefresh);
    this.nowMinutes = minutesOfDay();
    this.timeRefresh = setInterval(() => {
      const now = new Date();
      this.nowMinutes = minutesOfDay(now);
      if (this.medicationToday.dayKey && this.medicationToday.dayKey !== localDayKey(now)) {
        this.selectedPlan = 0;
        this.loadData();
        this.loadMedicationToday();
      }
    }, 15000);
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
      this.consumePendingMedicine();
      this.consumePendingMedication();
    }
  }

  private openRoot(name: string, param: Object): void {
    if (!this.viewportReady) {
      return;
    }
    this.destination = name === 'Settings' ? 3 : (name === 'EditMedicine' || name === 'Cabinet' ? 2 : 1);
    // Replace the entire branch in one animated navigation operation.
    this.pathStack.setPathStack([new NavPathInfo(name, param)], true);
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
    if (this.pathStack.getAllPathName()[0] === 'Cabinet') {
      this.pathStack.pushPathByName('EditMedicine', new MedicineRouteParam(id), true);
    } else {
      this.openRoot('EditMedicine', new MedicineRouteParam(id));
    }
  }

  private openSettings(): void {
    this.openRoot('Settings', new EmptyRouteParam());
  }

  async loadData(): Promise<void> {
    const active = await MedicineService.list(false);
    const done = await MedicineService.list(true);
    this.applyUnhandled(active);
    this.handled = this.sorted(done);
    if (this.pathStack.getAllPathName().pop() === 'MedicineDetail' &&
      !active.concat(done).some((item: Medicine) => item.id === this.detailId)) {
      this.pathStack.pop(true);
    }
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
    const status = this.shelfStatus(m, today);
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

  private statusColor(status: MedicineStatus): ResourceColor {
    if (status === MedicineStatus.EXPIRED) {
      return $r('app.color.danger');
    }
    if (status === MedicineStatus.EXPIRING) {
      return $r('app.color.warning');
    }
    return $r('app.color.success');
  }

  private missingReminder(m: Medicine): boolean {
    const settings = ReminderSettingsService.get();
    const plan = buildReminderPlan(m.expiryDay, todayEpochDay(), settings, minutesOfDay(), m.firstReminded);
    return (plan.first && m.reminderT7 === 0) || (plan.expiry && m.reminderT0 === 0);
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
      SettingsPage({ pathStack: this.pathStack })
    } else if (name === 'Cabinet') {
      NavDestination() {
        this.cabinet()
      }
      .hideBackButton(true)
      .systemTransition(NavigationSystemTransitionType.FADE)
      .title(this.cabinetTitle, this.titleOptions)
      .backgroundColor($r('app.color.canvas'))
    } else if (name === 'MedicineDetail') {
      NavDestination() {
        Scroll() {
          Column() {
            ForEach(this.unhandled.concat(this.handled).filter((m: Medicine) => m.id === this.detailId),
              (m: Medicine) => {
                this.medicineDetails(m)
              }, (m: Medicine) => JSON.stringify(m))
          }.width('100%')
        }.width('100%').height('100%')
      }
      .hideBackButton(true)
      .systemTransition(NavigationSystemTransitionType.SLIDE_RIGHT)
      .title(this.detailTitle, this.titleOptions)
      .backgroundColor($r('app.color.canvas'))
    }
  }

  @StorageLink('inkNote') note: ResourceStr = '';
  private readonly titleOptions: NavigationTitleOptions = createImmersiveTitleOptions($r('app.color.canvas'));

  @Builder
  cabinetTitle() {
    Row() {
      InkHeader({ label: '我的药箱', pathStack: this.pathStack })
      Blank()
      this.action('新增药品', () => { this.openEdit(0); })
    }.width('100%').padding({ right: 20 })
  }

  @Builder
  detailTitle() {
    InkHeader({ label: '药品详情', pathStack: this.pathStack })
  }

  @State destination: number = 0;
  @State collapsed: boolean = false;
  @State selectedPlan: number = 0;
  @State busy: boolean = false;
  @State skipId: number = -1;
  @State detailId: number = -1;
  private readonly labels: string[] = ['今日', '计划', '药箱', '设置'];
  private readonly icons: Resource[] = [$r('app.media.ink_nav0'), $r('app.media.ink_nav1'),
    $r('app.media.ink_nav2'), $r('app.media.ink_nav3')];
  private readonly filters: string[] = ['全部', '即将过期', '已过期', '正常', '已处理'];

  private navigate(index: number): void {
    const paths = this.pathStack.getAllPathName();
    if (atRoot(index, paths)) {
      return;
    }
    this.skipId = -1;
    if (index === 1) {
      this.openMedicationToday(0);
    } else if (index === 2) {
      if (paths[0] === 'Cabinet') {
        this.pathStack.popToIndex(0, true);
      } else {
        this.openRoot('Cabinet', new EmptyRouteParam());
      }
      this.loadData();
    } else if (index === 3) {
      this.openSettings();
    } else {
      this.pathStack.clear(true);
    }
  }

  private expanded(): boolean {
    return this.destination === 0 && !this.collapsed && this.viewportWidth >= 720;
  }

  private currentPlan(): MedicationDayPlan {
    const list = this.medicationToday.plans;
    return list.find((p: MedicationDayPlan) => p.id === this.selectedPlan) ??
      list.find((p: MedicationDayPlan) => p.pendingCount > 0) ?? list[0] ?? new MedicationDayPlan();
  }

  private async checkIn(item: MedicationDayItem, state: MedicationCheckStatus): Promise<void> {
    if (this.busy) {
      return;
    }
    this.skipId = -1;
    this.busy = true;
    try {
      const day = localDayKey(new Date());
      if (day !== this.medicationToday.dayKey) {
        await this.loadMedicationToday();
        showNote('日期已更新，请重新确认');
        return;
      }
      this.selectedPlan = item.planId;
      if (state === MedicationCheckStatus.PENDING) {
        await MedicationService.clearCheckin(item.planId, item.id, day);
      } else {
        await MedicationService.setCheckin(item.planId, item.id, day, state);
      }
      this.medicationDataVersion = Date.now();
      await MedicationReminderService.reconcile();
      if (MedicationReminderService.lastError) {
        showNote('提醒暂未生效：' + MedicationReminderService.lastError);
      }
    } catch (err) {
      showNote((err as Error).message);
    } finally {
      this.busy = false;
    }
  }

  private sidebarWidth(): number {
    return this.expanded() ? Math.min(this.viewportWidth * 0.4, 540) : 68;
  }

  @Builder
  navButtons() {
    ForEach(this.labels, (label: string, i: number) => {
      Column({ space: 5 }) {
        Image(this.icons[i]).width(25).height(25)
        Text(label)
          .fontFamily(INK)
          .fontSize(18)
          .fontColor($r('app.color.brand_ink'))
        Row().width(28).height(2).borderRadius(2)
          .backgroundColor(i === this.destination ? $r('app.color.brand_ink') : Color.Transparent)
      }
      .width(this.expanded() ? journalButtonWidth(this.sidebarWidth()) : 68)
      .height(64).justifyContent(FlexAlign.Center)
      .accessibilityText(label)
      .onClick(() => { this.navigate(i); })
    }, (label: string) => label)
  }

  @Builder
  themeButton() {
    Image($r('app.media.ink_theme')).width(48).height(48).padding(12)
      .accessibilityText('切换深浅主题')
      .onClick(() => {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        if (context) {
          context.getApplicationContext().setColorMode(
            context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ?
              ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT : ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
        }
      })
  }

  @Builder
  foldButton() {
    Image($r('app.media.ink_fold')).width(48).height(48).padding(12)
      .scale({ x: this.collapsed ? -1 : 1 })
      .accessibilityText(this.collapsed ? '展开今日用药' : '收起今日用药')
      .onClick(() => {
        this.getUIContext().animateTo({ duration: 260 }, () => { this.collapsed = !this.collapsed; });
      })
  }

  @Builder
  sidebar() {
    Stack() {
      // Extend only the paper into system bars. Keep controls inside the safe area.
      Column()
        .width('100%').height('100%')
        .linearGradient({ direction: GradientDirection.Right, colors: [
          [$r('app.color.brand_subtle'), 0], [$r('app.color.brand_subtle'), 0.68],
          [this.expanded() ? $r('app.color.canvas') : $r('app.color.brand_subtle'), 1]
        ] })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      this.journalContent()
    }
    .height('100%').width(this.sidebarWidth())
    .animation({ duration: 260, curve: Curve.EaseInOut })
  }

  @Builder
  journalContent() {
    Column() {
      if (this.expanded()) {
        Row() {
          this.foldButton()
          Blank()
          this.themeButton()
        }.width('88%')
        Blank()
        Text(this.medicationToday.dayKey)
          .fontFamily(INK)
          .fontSize(21).fontColor($r('app.color.text_secondary'))
        Text('今日用药')
          .fontFamily(INK)
          .fontSize(Math.min(this.viewportWidth * 0.061, 82)).fontColor($r('app.color.brand_ink'))
          .margin({ top: 12, bottom: 12 })
        Text(this.medicationToday.pendingCount > 0 ? '还有 ' + this.medicationToday.pendingCount + ' 项待打卡' :
          (this.medicationToday.totalCount ? '今天的清单已处理' : '记录每天的用药'))
          .fontFamily(INK)
          .fontSize(20).fontColor($r('app.color.text_secondary'))
        Image($r('app.media.ink_scene')).width('72%').height('32%').objectFit(ImageFit.Contain)
          .margin({ top: 18 })
        Blank()
        Row() {
          this.navButtons()
        }.width('100%').justifyContent(FlexAlign.Center)
      } else {
        if (this.destination === 0 && this.viewportWidth >= 720) {
          this.foldButton()
        } else {
          Row().height(48)
        }
        Blank()
        this.navButtons()
        Blank()
        this.themeButton()
      }
    }
    .height('100%').width('100%')
    .padding({ top: 14, bottom: 14 })
  }

  @Builder
  action(label: string, run: () => void, primary: boolean = true) {
    Button(label)
      .fontFamily(INK)
      .fontSize(19)
      .height(48).padding({ left: 22, right: 22 })
      .backgroundColor(primary ? $r('app.color.brand') : Color.Transparent)
      .fontColor(primary ? $r('app.color.on_brand') : $r('app.color.brand_ink'))
      .onClick(run)
  }

  @Builder
  dose(item: MedicationDayItem) {
    Column({ space: 10 }) {
      Text(item.text)
        .fontFamily(INK)
        .fontSize(26).fontColor($r('app.color.text_primary')).textAlign(TextAlign.Center)
      Row() {
        if (item.status === MedicationCheckStatus.PENDING) {
          if (this.skipId !== item.id) {
            Row().width(48)
          }
          this.action('完成打卡', () => { this.checkIn(item, MedicationCheckStatus.TAKEN); })
          if (this.skipId === item.id) {
            this.action('今日跳过', () => { this.checkIn(item, MedicationCheckStatus.SKIPPED); }, false)
          } else {
            Button('…')
              .fontFamily(INK)
              .fontSize(24).width(48).height(48).fontColor($r('app.color.brand_ink'))
              .backgroundColor(Color.Transparent).accessibilityText('更多操作')
              .onClick(() => { this.skipId = item.id; })
          }
        } else {
          Text(item.status === MedicationCheckStatus.TAKEN ? '已打卡' : '今日已跳过')
            .fontFamily(INK)
            .fontSize(19).fontColor($r('app.color.text_secondary'))
          this.action('撤销', () => { this.checkIn(item, MedicationCheckStatus.PENDING); }, false)
        }
      }.enabled(!this.busy)
    }
  }

  private clockSize(): number {
    return Math.min(390, this.viewportWidth * (this.expanded() ? 0.43 : 0.67));
  }

  private displayedMinutes(): number {
    return this.medicationToday.plans.length && !this.medicationLoadFailed ?
      this.currentPlan().timeMinutes : this.nowMinutes;
  }

  @Builder
  face() {
    Stack() {
      Image(this.displayedMinutes() < 360 || this.displayedMinutes() >= 1080 ? $r('app.media.ink_20') :
        (this.displayedMinutes() < 660 ? $r('app.media.ink_08') : $r('app.media.ink_12')))
        .width('100%').height('100%').objectFit(ImageFit.Contain)
      Text(formatMedicationTime(this.displayedMinutes()))
        .fontFamily(INK)
        .fontSize(this.clockSize() * 0.166).fontColor($r('app.color.brand_ink'))
        .offset({ y: this.clockSize() * 0.04 }).maxLines(1)
    }.width(this.clockSize()).height(this.clockSize() * 0.9)
  }

  @Builder
  todayPage() {
    Scroll() {
      Column({ space: 12 }) {
        if (!this.notificationEnabled) {
          this.action('通知未开启，去设置', () => { this.openSettings(); }, false)
        }
        if (this.medicationLoadFailed || !this.medicationLoaded || !this.medicationToday.plans.length) {
          Text(this.medicationLoadFailed ? '暂时无法读取计划' : '还没有用药计划')
            .fontFamily(INK)
            .fontSize(36).fontColor($r('app.color.brand_ink'))
          this.face()
          if (!this.medicationLoaded) {
            Text('读取中')
              .fontFamily(INK)
              .fontColor($r('app.color.text_secondary'))
          } else if (this.medicationLoadFailed) {
            this.action('重新读取', () => { this.loadMedicationToday(); })
          } else {
            this.action('制定计划', () => { this.openRoot('EditMedication', new MedicationRouteParam(0)); })
          }
        } else {
          Text(this.currentPlan().name)
            .fontFamily(INK)
            .fontSize(30).fontColor($r('app.color.brand_ink'))
          this.face()
          ForEach(this.currentPlan().items, (item: MedicationDayItem) => {
            this.dose(item)
          }, (item: MedicationDayItem) => JSON.stringify(item))
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(this.medicationToday.plans, (plan: MedicationDayPlan) => {
              Button(formatMedicationTime(plan.timeMinutes) + (plan.completed ? ' 已处理' : ''))
                .fontFamily(INK)
                .fontSize(18).height(48).fontColor($r('app.color.brand_ink'))
                .backgroundColor(plan.id === this.currentPlan().id ? $r('app.color.brand_subtle') : Color.Transparent)
                .onClick(() => {
                  this.skipId = -1;
                  this.selectedPlan = plan.id;
                })
            }, (plan: MedicationDayPlan) => plan.id + ':' + plan.timeMinutes + ':' + plan.completed)
          }.width('100%')
        }
      }.width('100%').padding(20)
    }.width('100%').height('100%').scrollBar(BarState.Off)
  }

  private visibleMedicines(): Medicine[] {
    if (this.activeTab === 4) {
      return this.handled;
    }
    if (this.activeTab === 0) {
      return this.unhandled.concat(this.handled);
    }
    return this.unhandled.filter((m: Medicine) =>
      statusText(this.shelfStatus(m)) === this.filters[this.activeTab]);
  }

  private shelfStatus(m: Medicine, today: number = todayEpochDay()): MedicineStatus {
    const left = diffDays(m.expiryDay, today);
    return left < 0 ? MedicineStatus.EXPIRED :
      (left <= ReminderSettingsService.get().advanceDays ? MedicineStatus.EXPIRING : MedicineStatus.NORMAL);
  }

  private async changeHandled(m: Medicine): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      if (!m.handled) {
        await ReminderService.cancelFor(m);
      }
      await MedicineService.setHandled(m.id, !m.handled);
      if (this.detailId === m.id && this.pathStack.getAllPathName().pop() === 'MedicineDetail') {
        this.pathStack.pop(true);
      }
      await this.loadData();
      showNote('状态已更新');
    } catch (err) {
      showNote('未能更新，请重试');
    } finally {
      this.busy = false;
    }
  }

  @Builder
  medicineCard(m: Medicine) {
    Column({ space: 10 }) {
      Image(packageArt(m.packageType)).width('100%').height(184).padding(18)
        .objectFit(ImageFit.Contain)
        .backgroundColor($r('app.color.brand_subtle'))
        .borderRadius({ topLeft: 140, topRight: 140 })
      Text(m.name)
        .fontFamily(INK)
        .fontSize(27).fontColor($r('app.color.brand_ink')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text((m.handled ? '已处理' : countdownDisplay(diffDays(m.expiryDay))) + '　' + formatEpochDay(m.expiryDay))
        .fontFamily(INK)
        .fontSize(17).fontColor(m.handled ? $r('app.color.text_secondary') : this.statusColor(this.shelfStatus(m)))
      if (!m.handled && this.missingReminder(m)) {
        Text('未建提醒')
          .fontFamily(INK)
          .fontSize(16).fontColor($r('app.color.warning'))
      }
    }
    .width('100%').padding(10)
    .onClick(() => {
      this.detailId = m.id;
      this.pathStack.pushPathByName('MedicineDetail', new MedicineRouteParam(m.id), true);
    })
  }

  @Builder
  medicineDetails(m: Medicine) {
    Column({ space: 16 }) {
      Image(packageArt(m.packageType)).width(180).height(170).objectFit(ImageFit.Contain)
      Text(m.name)
        .fontFamily(INK)
        .fontSize(32).fontColor($r('app.color.brand_ink'))
      Text('有效期至　' + formatEpochDay(m.expiryDay))
        .fontFamily(INK)
        .fontSize(21).fontColor($r('app.color.text_primary'))
      Text('规格　' + (m.spec || '—') + '　数量　' + m.quantity + '\n批号　' + (m.batchNo || '—'))
        .fontFamily(INK)
        .fontSize(19).fontColor($r('app.color.text_secondary'))
      this.action('编辑药品', () => { this.openEdit(m.id); })
      this.action(m.handled ? '恢复为未处理' : '标记已购新药', () => { this.changeHandled(m); }, false)
    }.width('100%')
  }

  @Builder
  cabinet() {
    Scroll() {
      Column({ space: 18 }) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.filters, (name: string, i: number) => {
            Button(name)
              .fontFamily(INK)
              .fontSize(18).fontColor($r('app.color.brand_ink')).height(46)
              .backgroundColor(i === this.activeTab ? $r('app.color.brand_subtle') : Color.Transparent)
              .onClick(() => { this.activeTab = i; })
          }, (label: string) => label)
        }
        if (this.visibleMedicines().length === 0) {
          Image($r('app.media.ink_scene')).width('50%').height(210).objectFit(ImageFit.Contain)
          Text('这里暂无药品')
            .fontFamily(INK)
            .fontSize(24).fontColor($r('app.color.text_secondary'))
        }
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.visibleMedicines(), (m: Medicine) => {
            Column() {
              this.medicineCard(m)
            }.width(this.viewportWidth >= 900 ? '33.33%' : (this.viewportWidth >= 630 ? '50%' : '100%'))
          }, (m: Medicine) => JSON.stringify(m) + ReminderSettingsService.get().advanceDays)
        }
      }.width('100%').padding(this.viewportWidth > 800 ? 44 : 18)
    }.width('100%').height('100%').align(Alignment.Top)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Row() {
        this.sidebar()
        Navigation(this.pathStack) {
          this.todayPage()
        }
        .mode(NavigationMode.Stack)
        .hideTitleBar(true)
        .navDestination(this.PageMap)
        .onNavBarStateChange((shown: boolean) => {
          if (shown && this.pathStack.size() === 0) {
            this.destination = 0;
          }
        })
        .layoutWeight(1)
        .height('100%')
        .backgroundColor($r('app.color.canvas'))
      }
      .width('100%').height('100%')
      .backgroundColor($r('app.color.canvas'))
      .onAreaChange((_oldValue: Area, value: Area) => { this.onViewportWidth(Number(value.width)); })
      if (this.note !== '') {
        Text(this.note)
          .fontFamily(INK)
          .fontSize(18).fontColor($r('app.color.on_brand')).backgroundColor($r('app.color.brand'))
          .padding(14).borderRadius(20).margin({ bottom: 24 }).hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height('100%')
  }
}
