import { Medicine } from '../model/Medicine';

const MS_PER_DAY = 24 * 60 * 60 * 1000;

export class MedicineFormValues {
  name: string = '';
  spec: string = '';
  quantityText: string = '';
  batchNo: string = '';
  expiryDate: Date = new Date();
}

export function medicineFormValues(medicine: Medicine): MedicineFormValues {
  const values = new MedicineFormValues();
  values.name = medicine.name;
  values.spec = medicine.spec;
  values.quantityText = medicine.quantity === 0 ? '' : `${medicine.quantity}`;
  values.batchNo = medicine.batchNo;
  values.expiryDate = new Date(medicine.expiryDay * MS_PER_DAY);
  return values;
}
