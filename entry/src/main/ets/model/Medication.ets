export enum MedicationCheckStatus {
  PENDING = 0,
  TAKEN = 1,
  SKIPPED = 2
}

export class MedicationPlan {
  id: number = 0;
  name: string = '';
  timeMinutes: number = 0;
  createdAt: number = 0;
  updatedAt: number = 0;
}

export class MedicationPlanItem {
  id: number = 0;
  planId: number = 0;
  text: string = '';
  position: number = 0;
  createdAt: number = 0;
  updatedAt: number = 0;
}

export class MedicationCheckIn {
  planId: number = 0;
  itemId: number = 0;
  dayKey: string = '';
  status: MedicationCheckStatus = MedicationCheckStatus.PENDING;
  updatedAt: number = 0;
}

export class MedicationReminderSlot {
  id: number = 0;
  planId: number = 0;
  slotMinutes: number = 0;
  notificationId: number = 0;
  systemReminderId: number = 0;
}

export class MedicationDayItem {
  id: number = 0;
  planId: number = 0;
  text: string = '';
  position: number = 0;
  status: MedicationCheckStatus = MedicationCheckStatus.PENDING;
}

export class MedicationDayPlan {
  id: number = 0;
  name: string = '';
  timeMinutes: number = 0;
  items: MedicationDayItem[] = [];
  takenCount: number = 0;
  skippedCount: number = 0;
  pendingCount: number = 0;
  completed: boolean = false;
}

export class MedicationToday {
  dayKey: string = '';
  plans: MedicationDayPlan[] = [];
  totalCount: number = 0;
  pendingCount: number = 0;
  completedCount: number = 0;
}
