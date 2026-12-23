import { promptAction } from '@kit.ArkUI';
import { MedicationPlan, MedicationPlanItem } from '../model/Medication';
import { MedicationService } from '../service/MedicationService';
import { MedicationReminderService } from '../service/MedicationReminderService';
import { MedicationRouteParam } from '../common/RouteParams';
import { formatMedicationTime, parseMedicationLines } from '../common/MedicationRules';
import { Space, Radius } from '../theme/Theme';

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
  private original: MedicationPlan | null = null;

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
        promptAction.showToast({ message: '用药计划不存在' });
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
        promptAction.showToast({ message: '计划已保存，提醒暂未生效：' + MedicationReminderService.lastError, duration: 3500 });
      } else {
        promptAction.showToast({ message: '用药计划已保存' });
      }
      this.pathStack.pop();
    } catch (err) {
      const message = (err as Error).message;
      this.errorText = message.length > 0 ? message : '保存失败，请重试';
    } finally {
      this.saving = false;
    }
  }

  private confirmDelete(): void {
    promptAction.showDialog({
      title: '删除用药计划',
      message: '删除后今日打卡记录和后续提醒会一并取消，此操作不可恢复。',
      buttons: [
        { text: '取消', color: $r('app.color.text_primary') },
        { text: '删除', color: $r('app.color.status_danger') }
      ]
    }).then((result) => {
      if (result.index === 1) {
        this.deletePlan();
      }
    }).catch((err: Error) => {
      console.error(`delete medication dialog failed: ${err.message}`);
    });
  }

  private async deletePlan(): Promise<void> {
    try {
      await MedicationService.deletePlan(this.planId);
      await MedicationReminderService.reconcile();
      this.notifyDataChanged();
      promptAction.showToast({ message: '用药计划已删除' });
      this.pathStack.pop();
    } catch (err) {
      promptAction.showToast({ message: '删除失败，请重试' });
    }
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column({ space: Space.lg }) {
            Column({ space: Space.xs }) {
              Text('计划名称')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
              TextInput({ text: this.planName, placeholder: '例如：早餐后用药（留空自动生成）' })
                .fontSize(16)
                .height(48)
                .borderRadius(Radius.input)
                .backgroundColor($r('app.color.bg_card'))
                .onChange((value: string) => {
                  this.planName = value;
                  this.errorText = '';
                })
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')

            Column({ space: Space.xs }) {
              Text('每天提醒时间')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
              Row() {
                Text('从 ' + formatMedicationTime(this.hour * 60 + this.minute) + ' 开始')
                  .fontSize(16)
                  .fontColor($r('app.color.text_primary'))
                Blank()
                Text('每 30 分钟检查一次')
                  .fontSize(13)
                  .fontColor($r('app.color.primary'))
              }
              .width('100%')
              .padding(Space.md)
              .borderRadius(Radius.input)
              .backgroundColor($r('app.color.primary_subtle'))

              TimePicker({ selected: this.pickerDate() })
                .useMilitaryTime(true)
                .borderRadius(Radius.input)
                .backgroundColor($r('app.color.bg_card'))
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
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
              Text('每行一种药，每种药会成为一个可打卡的清单条目。')
                .fontSize(13)
                .fontColor($r('app.color.text_tertiary'))
              TextArea({
                text: this.itemText,
                placeholder: '例如：\n阿莫西林 2 粒\n维生素 C 1 片\n降压药 1 片'
              })
                .fontSize(16)
                .height(180)
                .borderRadius(Radius.input)
                .backgroundColor($r('app.color.bg_card'))
                .onChange((value: string) => {
                  this.itemText = value;
                  this.errorText = '';
                })
              if (this.previewItems().length > 0) {
                Row() {
                  Text('今日清单预览')
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                  Blank()
                  Text(this.previewItems().length.toString() + ' 项待办')
                    .fontSize(13)
                    .fontColor($r('app.color.primary'))
                }
                .width('100%')
                .padding({ top: Space.xs })
                Column({ space: Space.sm }) {
                  ForEach(this.previewItems(), (item: string, index: number) => {
                    Row({ space: Space.sm }) {
                      Text('○')
                        .fontSize(20)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.status_warning'))
                        .width(28)
                        .textAlign(TextAlign.Center)
                      Text(item)
                        .fontSize(16)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)
                    }
                    .width('100%')
                    .padding({ left: Space.sm, right: Space.sm, top: Space.sm, bottom: Space.sm })
                    .borderRadius(Radius.input)
                    .backgroundColor($r('app.color.bg_page'))
                  }, (item: string, index: number) => index.toString() + '_' + item)
                }
                .width('100%')
              }
              Text('到达提醒时间后，只要今天还有未完成的条目，每 30 分钟提醒一次，直到全部打卡或手动跳过。')
                .fontSize(13)
                .fontColor($r('app.color.text_tertiary'))
                .lineHeight(20)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')

            if (this.errorText.length > 0) {
              Text(this.errorText)
                .fontSize(14)
                .fontColor($r('app.color.status_danger'))
                .width('100%')
            }
          }
          .width('100%')
          .padding({ left: Space.pageMargin, right: Space.pageMargin, top: Space.md, bottom: Space.xl })
        }
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)

        Row({ space: Space.md }) {
          if (this.planId > 0) {
            Button('删除')
              .fontSize(15)
              .fontColor($r('app.color.status_danger'))
              .height(48)
              .padding({ left: Space.lg, right: Space.lg })
              .borderRadius(Radius.input)
              .backgroundColor($r('app.color.status_danger_bg'))
              .onClick(() => {
                this.confirmDelete();
              })
          }
          Button(this.saving ? '保存中…' : '保存计划')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.on_primary'))
            .height(48)
            .layoutWeight(1)
            .borderRadius(Radius.input)
            .backgroundColor($r('app.color.primary'))
            .enabled(!this.saving && !this.loading)
            .onClick(() => {
              this.save();
            })
        }
        .width('100%')
        .padding({ left: Space.pageMargin, right: Space.pageMargin, top: Space.sm, bottom: Space.md })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_page'))
    }
    .title(this.planId > 0 ? '编辑用药计划' : '新增用药计划')
  }
}
