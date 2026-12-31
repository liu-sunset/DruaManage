export enum MedicineStatus {
  EXPIRED = 'EXPIRED',
  EXPIRING = 'EXPIRING',
  NORMAL = 'NORMAL'
}

export interface ReminderPlan {
  first: boolean;
  firstImmediate: boolean;
  expiry: boolean;
}

export class Medicine {
  id: number = 0;
  name: string = '';
  packageType: number = 0;
  spec: string = '';
  quantity: number = 0;
  batchNo: string = '';
  expiryDay: number = 0;
  handled: boolean = false;
  reminderT7: number = 0;
  reminderT0: number = 0;
  firstReminded: boolean = false;
  firstDueAt: number = 0;
  createdAt: number = 0;
  updatedAt: number = 0;
}
