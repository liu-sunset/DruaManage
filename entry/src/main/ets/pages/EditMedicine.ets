import { InkHeader } from '../components/InkHeader';
import { INK, packageArt, showNote } from '../theme/Ink';
import { Medicine } from '../model/Medicine';
import { MedicineService } from '../service/MedicineService';
import { ReminderService } from '../service/ReminderService';
import { ReminderSettingsService } from '../service/ReminderSettingsService';
import { dateToEpochDay, diffDays } from '../common/DateUtils';
import { MedicineRouteParam } from '../common/RouteParams';
import { medicineFormValues } from '../common/MedicineFormUtils';
import { createImmersiveTitleOptions } from '../common/TitleMaterial';
import { pageMarginForWidth } from '../common/ResponsiveLayout';
import { LayoutSize, Radius, Space, TypeLine, TypeSize } from '../theme/Theme';

@Component
export struct EditMedicinePage {
  pathStack: NavPathStack = new NavPathStack();
  @State medicineId: number = 0;
  @State packageType: number = 0;
  @State name: string = '';
  @State spec: string = '';
  @State quantityText: string = '';
  @State batchNo: string = '';
  @State expiryDate: Date = new Date();
  @State isEdit: boolean = false;
  @State nameError: string = '';
  @State saving: boolean = false;
  @State titleText: string = '新增药品';
  @State viewportWidth: number = 0;
  private original: Medicine | null = null;
  private readonly titleOptions: NavigationTitleOptions = createImmersiveTitleOptions($r('app.color.canvas'));

  aboutToAppear(): void {
    this.readParams();
  }

  private readParams(): void {
    const arr = this.pathStack.getParamByName('EditMedicine') as MedicineRouteParam[];
    let id = 0;
    if (arr !== undefined && arr.length > 0) {
      const param = arr[arr.length - 1];
      id = param.medicineId;
    }
    this.medicineId = id;
    this.isEdit = id > 0;
    this.titleText = this.isEdit ? '编辑药品' : '新增药品';
    this.nameError = '';
    if (this.isEdit) {
      this.loadMedicine();
    } else {
      this.resetForm();
    }
  }

  private resetForm(): void {
    this.original = null;
    this.name = '';
    this.spec = '';
    this.quantityText = '';
    this.batchNo = '';
    this.expiryDate = new Date();
  }

  async loadMedicine(): Promise<void> {
    const m = await MedicineService.get(this.medicineId);
    if (m === null) {
      showNote($r('app.string.medicine_not_found'));
      this.pathStack.pop();
      return;
    }
    this.original = m;
    this.packageType = m.packageType;
    const values = medicineFormValues(m);
    this.name = values.name;
    this.spec = values.spec;
    this.quantityText = values.quantityText;
    this.batchNo = values.batchNo;
    this.expiryDate = values.expiryDate;
  }

  @Builder
  fieldLabel(label: Resource, required: boolean) {
    Row({ space: Space.xxs }) {
      Text(label)
        .fontFamily(INK)
        .fontSize(TypeSize.body)
        .lineHeight(TypeLine.body)
        .fontWeight(FontWeight.Regular)
        .fontColor($r('app.color.text_secondary'))
      if (required) {
        Text('*')
          .fontFamily(INK)
          .fontSize(TypeSize.body)
          .lineHeight(TypeLine.body)
          .fontColor($r('app.color.danger'))
      }
    }
  }

  @Builder
  // Each input reads @State directly so values loaded asynchronously still refresh the TextInput.
  nameField() {
    Column({ space: Space.xs }) {
      this.fieldLabel($r('app.string.name_label'), true)
      TextInput({ text: this.name })
        .fontFamily(INK)
        .placeholderFont({ family: INK })
        .accessibilityText($r('app.string.name_label'))
        .fontSize(TypeSize.body)
        .fontColor($r('app.color.text_primary'))
        .caretColor($r('app.color.brand_ink'))
        .height(56)
        .padding({ left: Space.md, right: Space.md })
        .borderRadius(Radius.sm)
        .border({ width: 1.5, color: this.nameError.length > 0 ? $r('app.color.danger') : $r('app.color.control_border') })
        .backgroundColor($r('app.color.surface'))
        .onChange((text: string) => {
          this.name = text;
          if (this.nameError.length > 0) {
            this.nameError = '';
          }
        })
      if (this.nameError.length > 0) {
        Text(this.nameError)
          .fontFamily(INK)
          .fontSize(TypeSize.meta)
          .lineHeight(TypeLine.meta)
          .fontColor($r('app.color.danger'))
          .width('100%')
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  specField() {
    Column({ space: Space.xs }) {
      this.fieldLabel($r('app.string.spec_label'), false)
      TextInput({ text: this.spec })
        .fontFamily(INK)
        .placeholderFont({ family: INK })
        .accessibilityText($r('app.string.spec_label'))
        .fontSize(TypeSize.body)
        .fontColor($r('app.color.text_primary'))
        .caretColor($r('app.color.brand_ink'))
        .height(56)
        .padding({ left: Space.md, right: Space.md })
        .borderRadius(Radius.sm)
        .border({ width: 1.5, color: $r('app.color.control_border') })
        .backgroundColor($r('app.color.surface'))
        .onChange((text: string) => {
          this.spec = text;
        })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  quantityField() {
    Column({ space: Space.xs }) {
      this.fieldLabel($r('app.string.quantity_label'), false)
      TextInput({ text: this.quantityText })
        .fontFamily(INK)
        .placeholderFont({ family: INK })
        .accessibilityText($r('app.string.quantity_label'))
        .fontSize(TypeSize.body)
        .fontColor($r('app.color.text_primary'))
        .caretColor($r('app.color.brand_ink'))
        .height(56)
        .padding({ left: Space.md, right: Space.md })
        .borderRadius(Radius.sm)
        .border({ width: 1.5, color: $r('app.color.control_border') })
        .backgroundColor($r('app.color.surface'))
        .onChange((text: string) => {
          this.quantityText = text;
        })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  batchField() {
    Column({ space: Space.xs }) {
      this.fieldLabel($r('app.string.batch_label'), false)
      TextInput({ text: this.batchNo })
        .fontFamily(INK)
        .placeholderFont({ family: INK })
        .accessibilityText($r('app.string.batch_label'))
        .fontSize(TypeSize.body)
        .fontColor($r('app.color.text_primary'))
        .caretColor($r('app.color.brand_ink'))
        .height(56)
        .padding({ left: Space.md, right: Space.md })
        .borderRadius(Radius.sm)
        .border({ width: 1.5, color: $r('app.color.control_border') })
        .backgroundColor($r('app.color.surface'))
        .onChange((text: string) => {
          this.batchNo = text;
        })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  private expiryHint(): ResourceStr {
    const d = diffDays(dateToEpochDay(this.expiryDate));
    const settings = ReminderSettingsService.get();
    if (d < 0) {
      return $r('app.string.expiry_hint_expired');
    }
    if (d <= settings.advanceDays) {
      return $r('app.string.expiry_hint_soon');
    }
    return '';
  }

  private showExpiryHint(): boolean {
    const d = diffDays(dateToEpochDay(this.expiryDate));
    return d <= ReminderSettingsService.get().advanceDays;
  }

  private async save(): Promise<void> {
    if (this.saving) {
      return;
    }
    if (this.name.trim().length === 0) {
      this.nameError = '请输入药品名称';
      return;
    }
    this.saving = true;
    try {
      const expiryDay = dateToEpochDay(this.expiryDate);
      const m = new Medicine();
      m.id = this.medicineId;
      m.packageType = this.packageType;
      m.name = this.name.trim();
      m.spec = this.spec.trim();
      m.batchNo = this.batchNo.trim();
      const quantity = Number(this.quantityText.trim());
      m.quantity = this.quantityText.trim().length === 0 ? 0 : Math.floor(quantity);
      m.expiryDay = expiryDay;
      if (this.original !== null) {
        m.handled = this.original.handled;
        m.reminderT7 = this.original.reminderT7;
        m.reminderT0 = this.original.reminderT0;
        m.firstReminded = this.original.firstReminded;
        m.firstDueAt = this.original.firstDueAt;
        m.createdAt = this.original.createdAt;
      }

      const expiryChanged = this.original === null || this.original.expiryDay !== expiryDay;
      if (expiryChanged) {
        m.firstReminded = false;
      }
      if (this.medicineId === 0) {
        m.id = 0;
        const newId = await MedicineService.save(m);
        m.id = newId;
        if (expiryChanged && !m.handled) {
          await ReminderService.applyFor(m);
          await MedicineService.save(m);
        }
      } else {
        if (expiryChanged && !m.handled) {
          await ReminderService.applyFor(m);
        }
        await MedicineService.save(m);
      }
      this.notifyDataChanged();
      showNote($r('app.string.saved'));
      this.pathStack.pop();
    } catch (err) {
      console.error(`save failed: ${(err as Error).message}`);
      showNote('保存失败，请重试');
    } finally {
      this.saving = false;
    }
  }

  private async deleteMedicine(): Promise<void> {
    if (this.original !== null) {
      await ReminderService.cancelFor(this.original);
    }
    await MedicineService.delete(this.medicineId);
    this.notifyDataChanged();
    showNote($r('app.string.deleted'));
    this.pathStack.pop();
  }

  private notifyDataChanged(): void {
    AppStorage.setOrCreate<number>('medicineDataVersion', Date.now());
  }

  @State confirming: boolean = false;

  @Builder
  deletion() {
    Column({ space: 16 }) {
      Text($r('app.string.delete_confirm_title'))
        .fontFamily(INK)
        .fontSize(27)
        .fontColor($r('app.color.text_primary'))
      Text($r('app.string.delete_confirm_message'))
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
            this.deleteMedicine();
          })
      }
    }
    .padding(24)
  }

  @Builder
  expiryField() {
    Column({ space: Space.xs }) {
      Row({ space: 2 }) {
        Text($r('app.string.expiry_label'))
          .fontFamily(INK)
          .fontSize(TypeSize.body)
          .lineHeight(TypeLine.body)
          .fontWeight(FontWeight.Regular)
          .fontColor($r('app.color.text_secondary'))
        Text('*')
          .fontFamily(INK)
          .fontSize(TypeSize.body)
          .lineHeight(TypeLine.body)
          .fontColor($r('app.color.danger'))
      }
      DatePicker({
        start: new Date('1900-01-31'),
        end: new Date('2100-12-31'),
        selected: this.expiryDate
      })
        .accessibilityText($r('app.string.expiry_label'))
        .borderRadius(Radius.sm)
        .border({ width: 1.5, color: $r('app.color.control_border') })
        .backgroundColor($r('app.color.surface'))
        .selectedTextStyle({ font: { family: INK }, color: $r('app.color.brand_ink') })
        .textStyle({ font: { family: INK }, color: $r('app.color.text_primary') })
        .disappearTextStyle({ font: { family: INK }, color: $r('app.color.text_tertiary') })
        .onDateChange((value: Date) => {
          this.expiryDate = value;
        })
      if (this.showExpiryHint()) {
        Text(this.expiryHint())
          .fontFamily(INK)
          .fontSize(TypeSize.meta)
          .lineHeight(TypeLine.meta)
          .fontColor($r('app.color.warning'))
          .width('100%')
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  @Builder
  inkTitle() {
    InkHeader({ label: this.titleText, pathStack: this.pathStack })
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Row() {
            Column({ space: Space.lg }) {
              Row({ space: 10 }) {
                ForEach(['瓶装', '滴剂', '软管'], (label: string, i: number) => {
                  Column() {
                    Image(packageArt(i)).width(76).height(72).objectFit(ImageFit.Contain)
                    Text(label)
                      .fontFamily(INK)
                      .fontColor($r('app.color.brand_ink')).fontSize(18)
                  }
                  .padding(8).borderRadius(18)
                  .backgroundColor(this.packageType === i ? $r('app.color.brand_subtle') : Color.Transparent)
                  .onClick(() => { this.packageType = i; })
                }, (label: string) => label)
              }
              this.nameField()
              this.specField()
              this.quantityField()
              this.batchField()
              this.expiryField()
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
            if (this.isEdit) {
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
            Button(this.saving ? $r('app.string.save_pending') : $r('app.string.save'))
              .fontFamily(INK)
              .fontSize(TypeSize.body)
              .fontWeight(FontWeight.Regular)
              .fontColor($r('app.color.on_brand'))
              .height(52)
              .layoutWeight(1)
              .borderRadius(Radius.md)
              .backgroundColor($r('app.color.brand'))
              .enabled(!this.saving)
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
    .onShown(() => {
      this.readParams();
    })
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const width = Number(newValue.width);
      if (Number.isFinite(width) && width > 0) {
        this.viewportWidth = width;
      }
    })
  }
}
