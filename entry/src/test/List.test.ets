import localUnitTest from './LocalUnit.test';
import dateUtilsTest from './DateUtils.test';
import statusUtilsTest from './StatusUtils.test';
import reminderPlanTest from './ReminderPlan.test';
import asyncSingletonTest from './AsyncSingleton.test';
import medicineFormUtilsTest from './MedicineFormUtils.test';
import medicationRulesTest from './MedicationRules.test';
import reminderMutationLockTest from './ReminderMutationLock.test';
import appNavigationTest from './AppNavigation.test';
import responsiveLayoutTest from './ResponsiveLayout.test';
import titleMaterialPolicyTest from './TitleMaterialPolicy.test';
import themePaletteTest from './ThemePalette.test';
import latestReadTest from './LatestRead.test';
import expiryReminderTextTest from './ExpiryReminderText.test';
import privacyConsentTest from './PrivacyConsent.test';

export default function testsuite() {
  localUnitTest();
  dateUtilsTest();
  statusUtilsTest();
  reminderPlanTest();
  asyncSingletonTest();
  medicineFormUtilsTest();
  medicationRulesTest();
  reminderMutationLockTest();
  appNavigationTest();
  responsiveLayoutTest();
  titleMaterialPolicyTest();
  themePaletteTest();
  latestReadTest();
  expiryReminderTextTest();
  privacyConsentTest();
}
