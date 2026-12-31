import { InkHeader } from '../components/InkHeader';
import { common } from '@kit.AbilityKit';
import { INK, showNote } from '../theme/Ink';
import { notificationManager } from '@kit.NotificationKit';
import {
  MedicationCheckStatus,
  MedicationDayItem,
  MedicationDayPlan,
  MedicationToday
} from '../model/Medication';
import { MedicationService } from '../service/MedicationService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { formatMedicationTime, localDayKey } from '../common/MedicationRules';
import { MedicationRouteParam } from '../common/RouteParams';
import { createImmersiveTitleOptions } from '../common/TitleMaterial';
import { pageMarginForWidth } from '../common/ResponsiveLayout';
import { LayoutSize, Radius, Space, TypeLine, TypeSize } from '../theme/Theme';

@Component
export struct TodayMedicationPage {
  pathStack: NavPathStack = new NavPathStack();
  @Prop focusPlanId: number = 0;
  @State today: MedicationToday = new MedicationToday();
  @State loading: boolean = true;
  @State errorText: string = '';
  @State reminderError: string = '';
  @State notifyEnabled: boolean = true;
  @State busyKey: string = '';
  @State viewportWidth: number = 0;
  @StorageLink('medicationDataVersion') @Watch('onDataChanged') medicationDataVersion: number = 0;
  private activeDay: string = '';
  private dayTimer: number = -1;
  private readonly titleOptions: NavigationTitleOptions = createImmersiveTitleOptions($r('app.color.canvas'));

  aboutToAppear(): void {
    this.loadToday();
    this.refreshNotification();
    if (this.dayTimer < 0) {
      this.dayTimer = setInterval(() => {
        if (localDayKey(new Date()) !== this.activeDay) {
          this.loadToday();
        }
      }, 30000);
    }
  }

  aboutToDisappear(): void {
    if (this.dayTimer >= 0) {
      clearInterval(this.dayTimer);
      this.dayTimer = -1;
    }
  }

  onPageShow(): void {
    this.loadToday();
    this.refreshNotification();
    this.openFocusedPlan();
  }

  onDataChanged(): void {
    this.loadToday();
  }

  private openFocusedPlan(): void {
    if (this.focusPlanId <= 0 || this.loading) {
      return;
    }
    const exists = this.today.plans.some((plan: MedicationDayPlan) => plan.id === this.focusPlanId);
    if (!exists) {
      this.focusPlanId = 0;
    }
  }

  private async refreshNotification(): Promise<void> {
    try {
      this.notifyEnabled = await notificationManager.isNotificationEnabled();
    } catch (err) {
      this.notifyEnabled = false;
    }
  }

  private async loadToday(): Promise<void> {
    try {
      const day = localDayKey(new Date());
      this.activeDay = day;
      this.today = await MedicationService.getToday(day);
      this.errorText = '';
      this.reminderError = MedicationReminderService.lastError;
    } catch (err) {
      this.errorText = '今日用药加载失败，请下拉或稍后重试';
    } finally {
      this.loading = false;
    }
  }

  private async reconcileReminders(): Promise<void> {
    await MedicationReminderService.reconcile();
    this.reminderError = MedicationReminderService.lastError;
    await this.loadToday();
  }

  private async openNotificationSettings(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await notificationManager.openNotificationSettingsWithResult(context);
    } catch (err) {
      console.error('open notification settings failed: ' + JSON.stringify(err));
    }
    await this.refreshNotification();
    await this.reconcileReminders();
  }

  private async setStatus(planId: number, item: MedicationDayItem, status: MedicationCheckStatus): Promise<void> {
    if (this.busyKey.length > 0) {
      return;
    }
    this.busyKey = planId.toString() + '_' + item.id.toString();
    try {
      await MedicationService.setCheckin(planId, item.id, localDayKey(new Date()), status);
      AppStorage.setOrCreate<number>('medicationDataVersion', Date.now());
      await this.reconcileReminders();
      if (status === MedicationCheckStatus.SKIPPED) {
        showNote('今天已跳过这一项，提醒已更新');
      } else {
        showNote('打卡成功');
      }
    } catch (err) {
      showNote((err as Error).message);
    } finally {
      this.busyKey = '';
    }
  }

  private async undo(planId: number, item: MedicationDayItem): Promise<void> {
    if (this.busyKey.length > 0) {
      return;
    }
    this.busyKey = planId.toString() + '_' + item.id.toString();
    try {
      await MedicationService.clearCheckin(planId, item.id, localDayKey(new Date()));
      AppStorage.setOrCreate<number>('medicationDataVersion', Date.now());
      await this.reconcileReminders();
      showNote('已撤销打卡');
    } catch (err) {
      showNote('撤销失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private openEditPlan(planId: number): void {
    this.pathStack.removeByName('EditMedication');
    this.pathStack.pushPathByName('EditMedication', new MedicationRouteParam(planId));
  }

  private progressText(plan: MedicationDayPlan): string {
    if (plan.completed) {
      return '今日已全部完成';
    }
    return '已服 ' + plan.takenCount + '/' + plan.items.length +
      (plan.skippedCount > 0 ? '　跳过 ' + plan.skippedCount : '');
  }

  private itemKey(plan: MedicationDayPlan, item: MedicationDayItem): string {
    return plan.id.toString() + '_' + item.id.toString() + '_' + item.status.toString() + '_' + this.busyKey;
  }

  private planKey(plan: MedicationDayPlan): string {
    return plan.id.toString() + '_' + plan.takenCount.toString() + '_' + plan.skippedCount.toString() + '_' +
      plan.completed.toString() + '_' + (this.focusPlanId === plan.id).toString();
  }

  @Builder
  statusBanner() {
    if (!this.notifyEnabled || this.reminderError.length > 0) {
      Column({ space: Space.sm }) {
        if (!this.notifyEnabled) {
          Row({ space: Space.sm }) {
            Text('系统通知未开启，到点后无法收到用药提醒。')
              .fontFamily(INK)
              .fontSize(TypeSize.meta)
              .lineHeight(TypeLine.meta)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            Button('去开启')
              .fontFamily(INK)
              .fontSize(TypeSize.label)
              .fontWeight(FontWeight.Regular)
              .height(40)
              .padding({ left: Space.md, right: Space.md })
              .fontColor($r('app.color.warning'))
              .backgroundColor($r('app.color.surface'))
              .borderRadius(Radius.sm)
              .border({ width: 1, color: $r('app.color.warning_border') })
              .onClick(() => {
                this.openNotificationSettings();
              })
          }
          .width('100%')
        }
        if (this.reminderError.length > 0) {
          Row({ space: Space.sm }) {
            Text('提醒暂未生效：' + this.reminderError)
              .fontFamily(INK)
              .fontSize(TypeSize.meta)
              .lineHeight(TypeLine.meta)
              .fontColor($r('app.color.danger'))
              .layoutWeight(1)
            Button('重试')
              .fontFamily(INK)
              .fontSize(TypeSize.label)
              .fontWeight(FontWeight.Regular)
              .height(40)
              .padding({ left: Space.md, right: Space.md })
              .fontColor($r('app.color.danger'))
              .backgroundColor($r('app.color.surface'))
              .borderRadius(Radius.sm)
              .border({ width: 1, color: $r('app.color.danger_border') })
              .onClick(() => {
                this.reconcileReminders();
              })
          }
          .width('100%')
        }
      }
      .width('100%')
      .padding(Space.md)
      .borderRadius(Radius.md)
      .backgroundColor($r('app.color.warning_bg'))
      .border({ width: 1, color: $r('app.color.warning_border') })
    }
  }

  @Builder
  actionButton(label: string, primary: boolean, action: () => void) {
    Button(label)
      .fontFamily(INK)
      .fontSize(TypeSize.label)
      .fontWeight(FontWeight.Regular)
      .fontColor(primary ? $r('app.color.on_brand') : $r('app.color.text_secondary'))
      .height(48)
      .padding({ left: Space.sm, right: Space.sm })
      .borderRadius(Radius.sm)
      .backgroundColor(primary ? $r('app.color.brand') : $r('app.color.surface'))
      .border({ width: primary ? 0 : 1, color: $r('app.color.divider') })
      .onClick(action)
  }

  @Builder
  planCard(plan: MedicationDayPlan) {
    Column({ space: Space.md }) {
      Row({ space: Space.sm }) {
        Column({ space: Space.xxs }) {
          Text(plan.name)
            .fontFamily(INK)
            .fontSize(TypeSize.cardTitle)
            .lineHeight(TypeLine.cardTitle)
            .fontWeight(FontWeight.Regular)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('每天 ' + formatMedicationTime(plan.timeMinutes) + '　' + this.progressText(plan))
            .fontFamily(INK)
            .fontSize(TypeSize.meta)
            .lineHeight(TypeLine.meta)
            .fontColor(plan.completed ? $r('app.color.success') : $r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        Button('编辑')
          .fontFamily(INK)
          .fontSize(TypeSize.label)
          .fontWeight(FontWeight.Regular)
          .height(40)
          .padding({ left: Space.md, right: Space.md })
          .fontColor($r('app.color.on_secondary'))
          .backgroundColor($r('app.color.secondary'))
          .borderRadius(Radius.sm)
          .onClick(() => {
            this.openEditPlan(plan.id);
          })
      }
      .width('100%')

      ForEach(plan.items, (item: MedicationDayItem) => {
        Row({ space: Space.sm }) {
          Text(item.status === MedicationCheckStatus.TAKEN ? '服' : (item.status === MedicationCheckStatus.SKIPPED ? '—' : '待'))
            .fontFamily(INK)
            .fontSize(20)
            .fontWeight(FontWeight.Regular)
            .fontColor(item.status === MedicationCheckStatus.TAKEN ? $r('app.color.success') :
              (item.status === MedicationCheckStatus.SKIPPED ? $r('app.color.text_tertiary') : $r('app.color.warning')))
            .width(28)
            .textAlign(TextAlign.Center)
          Text(item.text)
            .fontFamily(INK)
            .fontSize(TypeSize.body)
            .lineHeight(TypeLine.body)
            .fontColor(item.status === MedicationCheckStatus.PENDING ? $r('app.color.text_primary') :
              $r('app.color.text_secondary'))
            .decoration({
              type: item.status === MedicationCheckStatus.PENDING ? TextDecorationType.None : TextDecorationType.LineThrough
            })
            .layoutWeight(1)
          if (item.status === MedicationCheckStatus.PENDING) {
            this.actionButton('已服', true, () => {
              this.setStatus(plan.id, item, MedicationCheckStatus.TAKEN);
            })
            this.actionButton('跳过', false, () => {
              this.setStatus(plan.id, item, MedicationCheckStatus.SKIPPED);
            })
          } else {
            Text(item.status === MedicationCheckStatus.TAKEN ? '已服' : '今日跳过')
              .fontFamily(INK)
              .fontSize(TypeSize.caption)
              .lineHeight(TypeLine.caption)
              .fontWeight(FontWeight.Regular)
              .fontColor(item.status === MedicationCheckStatus.TAKEN ? $r('app.color.success') : $r('app.color.text_secondary'))
              .padding({ left: Space.sm, right: Space.sm, top: Space.xxs, bottom: Space.xxs })
              .borderRadius(Radius.full)
              .backgroundColor(item.status === MedicationCheckStatus.TAKEN ? $r('app.color.success_bg') : $r('app.color.divider'))
            Button('撤销')
              .fontFamily(INK)
              .fontSize(TypeSize.label)
              .height(40)
              .padding({ left: Space.xs, right: Space.xs })
              .fontColor($r('app.color.text_secondary'))
              .backgroundColor(Color.Transparent)
              .enabled(this.busyKey.length === 0)
              .onClick(() => {
                this.undo(plan.id, item);
              })
          }
        }
        .width('100%')
        .padding({ left: Space.sm, right: Space.xs, top: Space.sm, bottom: Space.sm })
        .borderRadius(Radius.sm)
        .backgroundColor($r('app.color.surface_muted'))
      }, (item: MedicationDayItem) => this.itemKey(plan, item))
    }
    .width('100%')
    .padding(Space.lg)
    .borderRadius(Radius.lg)
    .backgroundColor($r('app.color.surface'))
    .border({
      width: this.focusPlanId === plan.id ? 1.5 : 0,
      color: $r('app.color.brand_ink')
    })
  }

  @Builder
  emptyState() {
    Column({ space: Space.md }) {
      Text('还没有用药计划')
        .fontFamily(INK)
        .fontSize(TypeSize.section)
        .lineHeight(TypeLine.section)
        .fontWeight(FontWeight.Regular)
        .fontColor($r('app.color.text_primary'))
      Text('把每天要吃的药列成清单，到点后每 30 分钟提醒一次，\n吃完一项就打卡一项。')
        .fontFamily(INK)
        .fontSize(TypeSize.body)
        .lineHeight(TypeLine.body)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
      Button('新增用药计划')
        .fontFamily(INK)
        .fontSize(TypeSize.body)
        .fontWeight(FontWeight.Regular)
        .height(52)
        .padding({ left: Space.lg, right: Space.lg })
        .margin({ top: Space.xs })
        .fontColor($r('app.color.on_brand'))
        .backgroundColor($r('app.color.brand'))
        .borderRadius(Radius.md)
        .onClick(() => {
          this.openEditPlan(0);
        })
    }
    .width('100%')
    .padding({ top: Space.xxxl, bottom: Space.xxxl, left: Space.lg, right: Space.lg })
    .borderRadius(Radius.lg)
    .backgroundColor($r('app.color.surface'))
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  inkTitle() {
    InkHeader({ label: '每日计划', pathStack: this.pathStack })
  }

  build() {
    NavDestination() {
      Row() {
        Column({ space: Space.md }) {
          if (this.today.plans.length > 0) {
            Row({ space: Space.sm }) {
              Column({ space: Space.xxs }) {
                Text(this.today.dayKey)
                  .fontFamily(INK)
                  .fontSize(TypeSize.meta)
                  .lineHeight(TypeLine.meta)
                  .fontColor($r('app.color.text_secondary'))
                Text(this.today.completedCount === this.today.totalCount ? '今天全部完成，做得好！' :
                  '待完成 ' + this.today.pendingCount + ' 项')
                  .fontFamily(INK)
                  .fontSize(TypeSize.section)
                  .lineHeight(TypeLine.section)
                  .fontWeight(FontWeight.Regular)
                  .fontColor($r('app.color.text_primary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Button('新增计划')
                .fontFamily(INK)
                .fontSize(TypeSize.label)
                .fontWeight(FontWeight.Regular)
                .height(48)
                .padding({ left: Space.md, right: Space.md })
                .fontColor($r('app.color.on_brand'))
                .backgroundColor($r('app.color.brand'))
                .borderRadius(Radius.md)
                .onClick(() => {
                  this.openEditPlan(0);
                })
            }
            .width('100%')
          }
          this.statusBanner()
          if (this.errorText.length > 0) {
            Text(this.errorText)
              .fontFamily(INK)
              .fontSize(TypeSize.meta)
              .lineHeight(TypeLine.meta)
              .fontColor($r('app.color.danger'))
              .width('100%')
              .padding(Space.md)
              .borderRadius(Radius.md)
              .backgroundColor($r('app.color.danger_bg'))
              .border({ width: 1, color: $r('app.color.danger_border') })
          }
          if (this.loading) {
            Text('正在加载…')
              .fontFamily(INK)
              .fontSize(TypeSize.meta)
              .lineHeight(TypeLine.meta)
              .fontColor($r('app.color.text_secondary'))
              .padding({ top: Space.xl })
          } else if (this.today.plans.length === 0) {
            this.emptyState()
          } else {
            List({ space: Space.md }) {
              ForEach(this.today.plans, (plan: MedicationDayPlan) => {
                ListItem() {
                  this.planCard(plan)
                }
              }, (plan: MedicationDayPlan) => this.planKey(plan))
            }
            .width('100%')
            .layoutWeight(1)
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
          }
        }
        .width('100%')
        .height('100%')
        .constraintSize({ maxWidth: LayoutSize.mediumContentMax })
        .padding({
          left: pageMarginForWidth(this.viewportWidth),
          right: pageMarginForWidth(this.viewportWidth),
          top: Space.xl,
          bottom: Space.md
        })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.canvas'))
    }
    .hideBackButton(true)
    .systemTransition(NavigationSystemTransitionType.FADE)
    .title(this.inkTitle, this.titleOptions)
    .backgroundColor($r('app.color.canvas'))
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const width = Number(newValue.width);
      if (Number.isFinite(width) && width > 0) {
        this.viewportWidth = width;
      }
    })
  }
}
