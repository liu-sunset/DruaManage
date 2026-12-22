import router from '@ohos.router';
import { promptAction } from '@kit.ArkUI';
import { Medicine } from '../model/Medicine';
import { MedicineService } from '../service/MedicineService';
import { ReminderService } from '../service/ReminderService';
import { dateToEpochDay } from '../common/DateUtils';

const MS_PER_DAY = 24 * 60 * 60 * 1000;

@Entry
@Component
struct EditMedicine {
  @State medicineId: number = 0;
  @State name: string = '';
  @State spec: string = '';
  @State quantityText: string = '';
  @State batchNo: string = '';
  @State expiryDate: Date = new Date();
  @State isEdit: boolean = false;
  private original: Medicine | null = null;

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, Object>;
    if (params !== undefined && params['medicineId'] !== undefined) {
      this.medicineId = Number(params['medicineId'] as number);
    }
    if (this.medicineId > 0) {
      this.isEdit = true;
      this.loadMedicine();
    }
  }

  async loadMedicine(): Promise<void> {
    const m = await MedicineService.get(this.medicineId);
    if (m === null) {
      promptAction.showToast({ message: $r('app.string.medicine_not_found') });
      router.back();
      return;
    }
    this.original = m;
    this.name = m.name;
    this.spec = m.spec;
    this.batchNo = m.batchNo;
    this.quantityText = m.quantity === 0 ? '' : `${m.quantity}`;
    this.expiryDate = new Date(m.expiryDay * MS_PER_DAY);
  }

  private async save(): Promise<void> {
    if (this.name.trim().length === 0) {
      promptAction.showToast({ message: $r('app.string.name_required') });
      return;
    }
    const expiryDay = dateToEpochDay(this.expiryDate);
    const m = new Medicine();
    m.id = this.medicineId;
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
      m.createdAt = this.original.createdAt;
    }

    let toSave = m;
    const expiryChanged = this.original === null || this.original.expiryDay !== expiryDay;
    if (expiryChanged && !m.handled) {
      toSave = await ReminderService.applyFor(m);
    }
    await MedicineService.save(toSave);
    promptAction.showToast({ message: $r('app.string.saved') });
    router.back();
  }

  private async deleteMedicine(): Promise<void> {
    if (this.original !== null) {
      await ReminderService.cancelFor(this.original);
    }
    await MedicineService.delete(this.medicineId);
    promptAction.showToast({ message: $r('app.string.deleted') });
    router.back();
  }

  private confirmDelete(): void {
    promptAction.showDialog({
      title: $r('app.string.delete_confirm_title'),
      message: $r('app.string.delete_confirm_message'),
      buttons: [
        { text: $r('app.string.cancel'), color: '#182431' },
        { text: $r('app.string.delete'), color: '#E84026' }
      ]
    }).then((result) => {
      if (result.index === 1) {
        this.deleteMedicine();
      }
    }).catch((err: Error) => {
      console.error(`delete dialog failed: ${err.message}`);
    });
  }

  @Builder
  private titleBar() {
    Row() {
      Text($r('app.string.back'))
        .fontSize(16)
        .fontColor($r('app.color.primary'))
        .onClick(() => {
          router.back();
        })
      Blank()
      Text(this.isEdit ? $r('app.string.edit_medicine') : $r('app.string.add_medicine'))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Blank()
      Text($r('app.string.save'))
        .fontSize(16)
        .fontColor($r('app.color.primary'))
        .onClick(() => {
          this.save();
        })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }

  @Builder
  private field(label: ResourceStr, value: string, hint: ResourceStr, onChange: (text: string) => void) {
    Column({ space: 6 }) {
      Text(label)
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
      TextInput({ text: value, placeholder: hint })
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
        .backgroundColor($r('app.color.bg_card'))
        .onChange((text: string) => {
          onChange(text);
        })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
  }

  build() {
    Column() {
      this.titleBar()
      Scroll() {
        Column({ space: 16 }) {
          this.field($r('app.string.name_label'), this.name, $r('app.string.name_label'), (text: string) => {
            this.name = text;
          })
          this.field($r('app.string.spec_label'), this.spec, $r('app.string.spec_label'), (text: string) => {
            this.spec = text;
          })
          this.field($r('app.string.quantity_label'), this.quantityText, $r('app.string.quantity_label'), (text: string) => {
            this.quantityText = text;
          })
          this.field($r('app.string.batch_label'), this.batchNo, $r('app.string.batch_label'), (text: string) => {
            this.batchNo = text;
          })
          Column({ space: 6 }) {
            Text($r('app.string.expiry_label'))
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
            DatePicker({
              start: new Date('1900-01-31'),
              end: new Date('2100-12-31'),
              selected: this.expiryDate
            })
              .onDateChange((value: Date) => {
                this.expiryDate = value;
              })
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          if (this.isEdit) {
            Button($r('app.string.delete_medicine'))
              .width('100%')
              .backgroundColor($r('app.color.bg_card'))
              .fontColor($r('app.color.status_danger'))
              .onClick(() => {
                this.confirmDelete();
              })
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: 24 })
      }
      .layoutWeight(1)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_page'))
  }
}
