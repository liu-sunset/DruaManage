import { describe, it, expect } from '@ohos/hypium';
import { epochDayFromYmd } from '../main/ets/common/DateUtils';
import { medicineFormValues } from '../main/ets/common/MedicineFormUtils';
import { Medicine } from '../main/ets/model/Medicine';

const MS_PER_DAY = 24 * 60 * 60 * 1000;

export default function medicineFormUtilsTest() {
  describe('MedicineFormUtilsTest', () => {
    it('medicineFormValues_maps_existing_medicine', 0, () => {
      const medicine = new Medicine();
      medicine.name = '阿莫西林';
      medicine.spec = '0.25g';
      medicine.quantity = 24;
      medicine.batchNo = 'A20261126';
      medicine.expiryDay = epochDayFromYmd(2026, 11, 26);

      const values = medicineFormValues(medicine);
      expect(values.name).assertEqual('阿莫西林');
      expect(values.spec).assertEqual('0.25g');
      expect(values.quantityText).assertEqual('24');
      expect(values.batchNo).assertEqual('A20261126');
      expect(values.expiryDate.getTime()).assertEqual(medicine.expiryDay * MS_PER_DAY);
    });

    it('medicineFormValues_keeps_blank_optional_fields', 0, () => {
      const medicine = new Medicine();
      medicine.name = '布洛芬';
      medicine.expiryDay = epochDayFromYmd(2026, 12, 29);

      const values = medicineFormValues(medicine);
      expect(values.name).assertEqual('布洛芬');
      expect(values.spec).assertEqual('');
      expect(values.quantityText).assertEqual('');
      expect(values.batchNo).assertEqual('');
      expect(values.expiryDate.getTime()).assertEqual(medicine.expiryDay * MS_PER_DAY);
    });
  });
}
