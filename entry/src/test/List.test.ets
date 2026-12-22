import localUnitTest from './LocalUnit.test';
import dateUtilsTest from './DateUtils.test';
import statusUtilsTest from './StatusUtils.test';
import reminderPlanTest from './ReminderPlan.test';

export default function testsuite() {
  localUnitTest();
  dateUtilsTest();
  statusUtilsTest();
  reminderPlanTest();
}
