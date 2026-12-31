import { InkHeader } from '../components/InkHeader';
import { INK, showNote } from '../theme/Ink';
import { MedicationPlan, MedicationPlanItem } from '../model/Medication';
import { MedicationService } from '../service/MedicationService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { MedicationRouteParam } from '../common/RouteParams';
import { formatMedicationTime, parseMedicationLines } from '../common/MedicationRules';
import { createImmersiveTitleOptions } from '../common/TitleMaterial';
import { pageMarginForWidth } from '../common/ResponsiveLayout';
import { LayoutSize, Radius, Space, TypeLine, TypeSize } from '../theme/Theme';

@Component
export struct EditMedicationPage {
  pathStack: NavPathStack = new NavPathStack();
  @State planId: number = 0;
  @State planName: string = '';
  @State hour: number = 8;
  @State minute: number = 0;
  @State itemText: string = '';
  @State errorText: string = '';
  @State loading: boolean = false;
  @State saving: boolean = false;
  @State viewportWidth: number = 0;
  private original: MedicationPlan | null = null;
  private readonly titleOptions: NavigationTitleOptions = createImmersiveTitleOptions($r('app.color.canvas'));

  aboutToAppear(): void {
    this.readParams();
  }

  private readParams(): void {
    const arr = this.pathStack.getParamByName('EditMedication') as MedicationRouteParam[];
    let id = 0;
    if (arr !== undefined && arr.length > 0) {
      id = arr[arr.length - 1].planId;
    }
    this.planId = id;
    this.errorText = '';
    if (id > 0) {
      this.loadPlan();
    } else {
      const now = new Date();
      this.hour = now.getHours();
      this.minute = now.getMinutes();
      this.planName = '';
      this.itemText = '';
      this.original = null;
    }
  }

  private async loadPlan(): Promise<void> {
    this.loading = true;
    try {
      const plan: MedicationPlan | null = await MedicationService.getPlan(this.planId);
      if (plan === null) {
        showNote('用药计划不存在');
        this.pathStack.pop();
        return;
      }
      const items: MedicationPlanItem[] = await MedicationService.getPlanItems(this.planId);
      this.original = plan;
      this.planName = plan.name;
      this.hour = Math.floor(plan.timeMinutes / 60);
      this.minute = plan.timeMinutes % 60;
      const lines: string[] = [];
      for (const item of items) {
        lines.push(item.text);
      }
      this.itemText = lines.join('\n');
    } catch (err) {
      this.errorText = '加载计划失败，请重试';
    } finally {
      this.loading = false;
    }
  }

  private pickerDate(): Date {
    return new Date(1970, 0, 1, this.hour, this.minute, 0);
  }

  private previewItems(): string[] {
    return parseMedicationLines(this.itemText).items;
  }

  private notifyDataChanged(): void {
    AppStorage.setOrCreate<number>('medicationDataVersion', Date.now());
    AppStorage.setOrCreate<number>('medicineDataVersion', Date.now());
  }

  private async save(): Promise<void> {
    if (this.saving) {
      return;
    }
    const parsed = parseMedicationLines(this.itemText);
    if (parsed.error.length > 0) {
      this.errorText = parsed.error;
      return;
    }
    if (this.planName.trim().length > 30) {
      this.errorText = '计划名称最多 30 个字符';
      return;
    }
    this.errorText = '';
    this.saving = true;
    try {
      const timeMinutes = this.hour * 60 + this.minute;
      await MedicationReminderService.checkCapacity(this.planId, timeMinutes, new Date());
      await MedicationService.savePlan(this.planId, this.planName, timeMinutes, parsed.items);
      await MedicationReminderService.reconcile();
      this.notifyDataChanged();
      if (MedicationReminderService.lastError.length > 0) {
        showNote('计划已保存，提醒暂未生效：' + MedicationReminderService.lastError, 3500);
      } else {
        showNote('用药计划已保存');
      }
      this.pathStack.pop();
    } catch (err) {
      const message = (err as Error).message;
      this.errorText = message.length > 0 ? message : '保存失败，请重试';
    } finally {
      this.saving = false;
    }
  }

  @State confirming: boolean = false;

  @Builder
  deletion() {
    Column({ space: 16 }) {
      Text('删除用药计划')
        .fontFamily(INK)
        .fontSize(27)
        .fontColor($r('app.color.text_primary'))
      Text('删除后今日打卡记录和后续提醒会一并取消，此操作不可恢复。')
        .fontFamily(INK)
        .fontSize(18)
        .fontColor($r('app.color.text_secondary'))
      Row({ space: 20 }) {
        Button('取消')
          .fontFamily(INK)
          .backgroundColor($r('app.color.surface_muted'))
          .fontColor($r('app.color.text_primary'))
          .onClick(() => { this.confirming = false; })
        Button('确认删除')
          .fontFamily(INK)
          .backgroundColor($r('app.color.danger'))
          .fontColor($r('app.color.canvas'))
          .onClick(() => {
            this.confirming = false;
            this.deletePlan();
          })
      }
    }
    .padding(24)
  }

  private async deletePlan(): Promise<void> {
    try {
      await MedicationService.deletePlan(this.planId);
      await MedicationReminderService.reconcile();
      this.notifyDataChanged();
      showNote('用药计划已删除');
      this.pathStack.pop();
    } catch (err) {
      showNote('删除失败，请重试');
    }
  }

  @Builder
  inkTitle() {
    InkHeader({ label: this.planId > 0 ? '编辑用药计划' : '新增用药计划', pathStack: this.pathStack })
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Row() {
            Column({ space: Space.lg }) {
              Column({ space: Space.xs }) {
                Text('计划名称')
                  .fontFamily(INK)
                  .fontSize(TypeSize.body)
                  .lineHeight(TypeLine.body)
                  .fontWeight(FontWeight.Regular)
                  .fontColor($r('app.color.text_secondary'))
                TextInput({ text: this.planName, placeholder: '例如：早餐后用药（留空自动生成）' })
                  .fontFamily(INK)
                  .placeholderFont({ family: INK })
                  .accessibilityText('计划名称')
                  .fontSize(TypeSize.body)
                  .fontColor($r('app.color.text_primary'))
                  .caretColor($r('app.color.brand_ink'))
                  .height(56)
                  .padding({ left: Space.md, right: Space.md })
                  .borderRadius(Radius.sm)
                  .border({ width: 1.5, color: $r('app.color.control_border') })
                  .backgroundColor($r('app.color.surface'))
                  .onChange((value: string) => {
                    this.planName = value;
                    this.errorText = '';
                  })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')

              Column({ space: Space.xs }) {
                Text('每天提醒时间')
                  .fontFamily(INK)
                  .fontSize(TypeSize.body)
                  .lineHeight(TypeLine.body)
                  .fontWeight(FontWeight.Regular)
                  .fontColor($r('app.color.text_secondary'))
                Row({ space: Space.sm }) {
                  Text('从 ' + formatMedicationTime(this.hour * 60 + this.minute) + ' 开始')
                    .fontFamily(INK)
                    .fontSize(TypeSize.body)
                    .lineHeight(TypeLine.body)
                    .fontWeight(FontWeight.Regular)
                    .fontColor($r('app.color.on_brand_subtle'))
                  Blank()
                  Text('每 30 分钟检查一次')
                    .fontFamily(INK)
                    .fontSize(TypeSize.label)
                    .lineHeight(TypeLine.meta)
                    .fontColor($r('app.color.on_brand_subtle'))
                    .textAlign(TextAlign.End)
                }
                .width('100%')
                .constraintSize({ minHeight: 56 })
                .padding({ left: Space.md, right: Space.md, top: Space.sm, bottom: Space.sm })
                .borderRadius(Radius.sm)
                .backgroundColor($r('app.color.brand_subtle'))

                TimePicker({ selected: this.pickerDate() })
                  .useMilitaryTime(true)
                  .borderRadius(Radius.sm)
                  .border({ width: 1.5, color: $r('app.color.control_border') })
                  .backgroundColor($r('app.color.surface'))
                  .selectedTextStyle({ font: { family: INK }, color: $r('app.color.brand_ink') })
                  .textStyle({ font: { family: INK }, color: $r('app.color.text_primary') })
                  .disappearTextStyle({ font: { family: INK }, color: $r('app.color.text_tertiary') })
                  .onChange((value: TimePickerResult) => {
                    this.hour = value.hour;
                    this.minute = value.minute;
                    this.errorText = '';
                  })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')

              Column({ space: Space.xs }) {
                Text('今天要吃哪些药')
                  .fontFamily(INK)
                  .fontSize(TypeSize.body)
                  .lineHeight(TypeLine.body)
                  .fontWeight(FontWeight.Regular)
                  .fontColor($r('app.color.text_secondary'))
                Text('每行一种药，每种药会成为一个可打卡的清单条目。')
                  .fontFamily(INK)
                  .fontSize(TypeSize.meta)
                  .lineHeight(TypeLine.meta)
                  .fontColor($r('app.color.text_secondary'))
                TextArea({
                  text: this.itemText,
                  placeholder: '例如：\n阿莫西林 2 粒\n维生素 C 1 片\n降压药 1 片'
                })
                  .fontFamily(INK)
                  .placeholderFont({ family: INK })
                  .accessibilityText('今天的用药清单，每行一种药')
                  .fontSize(TypeSize.body)
                  .fontColor($r('app.color.text_primary'))
                  .caretColor($r('app.color.brand_ink'))
                  .height(180)
                  .padding(Space.md)
                  .borderRadius(Radius.sm)
                  .border({ width: 1.5, color: $r('app.color.control_border') })
                  .backgroundColor($r('app.color.surface'))
                  .onChange((value: string) => {
                    this.itemText = value;
                    this.errorText = '';
                  })
                if (this.previewItems().length > 0) {
                  Row() {
                    Text('今日清单预览')
                      .fontFamily(INK)
                      .fontSize(TypeSize.meta)
                      .lineHeight(TypeLine.meta)
                      .fontWeight(FontWeight.Regular)
                      .fontColor($r('app.color.text_primary'))
                    Blank()
                    Text(this.previewItems().length.toString() + ' 项待办')
                      .fontFamily(INK)
                      .fontSize(TypeSize.label)
                      .lineHeight(TypeLine.meta)
                      .fontColor($r('app.color.brand_ink'))
                  }
                  .width('100%')
                  .padding({ top: Space.xs, bottom: Space.xxs })
                  Column({ space: Space.xs }) {
                    ForEach(this.previewItems(), (item: string, index: number) => {
                      Row({ space: Space.sm }) {
                        Text('待')
                          .fontFamily(INK)
                          .fontSize(20)
                          .fontWeight(FontWeight.Regular)
                          .fontColor($r('app.color.warning'))
                          .width(28)
                          .textAlign(TextAlign.Center)
                        Text(item)
                          .fontFamily(INK)
                          .fontSize(TypeSize.body)
                          .lineHeight(TypeLine.body)
                          .fontColor($r('app.color.text_primary'))
                          .layoutWeight(1)
                      }
                      .width('100%')
                      .constraintSize({ minHeight: 48 })
                      .padding({ left: Space.sm, right: Space.sm, top: Space.sm, bottom: Space.sm })
                      .borderRadius(Radius.sm)
                      .backgroundColor($r('app.color.surface_muted'))
                    }, (item: string, index: number) => index.toString() + '_' + item)
                  }
                  .width('100%')
                }
                Text('到达提醒时间后，只要今天还有未完成的条目，每 30 分钟提醒一次，直到全部打卡或手动跳过。')
                  .fontFamily(INK)
                  .fontSize(TypeSize.meta)
                  .fontColor($r('app.color.text_tertiary'))
                  .lineHeight(TypeLine.meta)
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')

              if (this.errorText.length > 0) {
                Text(this.errorText)
                  .fontFamily(INK)
                  .fontSize(TypeSize.meta)
                  .lineHeight(TypeLine.meta)
                  .fontColor($r('app.color.danger'))
                  .width('100%')
              }
            }
            .width('100%')
            .constraintSize({ maxWidth: LayoutSize.formMax })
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
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)

        Row() {
          Row({ space: Space.md }) {
            if (this.planId > 0) {
              Button('删除')
                .fontFamily(INK)
                .bindPopup(this.confirming, { builder: this.deletion, popupColor: $r('app.color.canvas'),
                  onStateChange: (event) => { this.confirming = event.isVisible; } })
                .fontSize(TypeSize.body)
                .fontWeight(FontWeight.Regular)
                .fontColor($r('app.color.danger'))
                .height(52)
                .padding({ left: Space.lg, right: Space.lg })
                .borderRadius(Radius.md)
                .backgroundColor($r('app.color.danger_bg'))
                .onClick(() => {
                  this.confirming = true;
                })
            }
            Button(this.saving ? '保存中…' : '保存计划')
              .fontFamily(INK)
              .fontSize(TypeSize.body)
              .fontWeight(FontWeight.Regular)
              .fontColor($r('app.color.on_brand'))
              .height(52)
              .layoutWeight(1)
              .borderRadius(Radius.md)
              .backgroundColor($r('app.color.brand'))
              .enabled(!this.saving && !this.loading)
              .onClick(() => {
                this.save();
              })
          }
          .width('100%')
          .constraintSize({ maxWidth: LayoutSize.formMax })
          .padding({
            left: pageMarginForWidth(this.viewportWidth),
            right: pageMarginForWidth(this.viewportWidth),
            top: Space.sm,
            bottom: Space.md
          })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.canvas'))
        .border({ width: { top: 1 }, color: $r('app.color.divider') })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.canvas'))
    }
    .hideBackButton(true)
    .systemTransition(NavigationSystemTransitionType.SLIDE_RIGHT)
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
