export class MedicineRouteParam {
  medicineId: number = 0;

  constructor(medicineId: number) {
    this.medicineId = medicineId;
  }
}

export class EmptyRouteParam {
}

export class MedicationRouteParam {
  planId: number = 0;

  constructor(planId: number) {
    this.planId = planId;
  }
}
