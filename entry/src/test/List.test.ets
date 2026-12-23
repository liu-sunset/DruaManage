import localUnitTest from './LocalUnit.test';
import dateUtilsTest from './DateUtils.test';
import statusUtilsTest from './StatusUtils.test';
import reminderPlanTest from './ReminderPlan.test';
import asyncSingletonTest from './AsyncSingleton.test';
import medicineFormUtilsTest from './MedicineFormUtils.test';

export default function testsuite() {
  localUnitTest();
  dateUtilsTest();
  statusUtilsTest();
  reminderPlanTest();
  asyncSingletonTest();
  medicineFormUtilsTest();
}
