import { describe, it, expect } from '@ohos/hypium';
import { diffDays, epochDayFromYmd, formatEpochDay, minutesOfDay } from '../main/ets/common/DateUtils';

export default function dateUtilsTest() {
  describe('DateUtilsTest', () => {
    it('diffDays_sameDay', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      expect(diffDays(today, today)).assertEqual(0);
    });
    it('diffDays_boundary_6_7_8', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      expect(diffDays(epochDayFromYmd(2026, 12, 28), today)).assertEqual(6);
      expect(diffDays(epochDayFromYmd(2026, 12, 29), today)).assertEqual(7);
      expect(diffDays(epochDayFromYmd(2026, 12, 30), today)).assertEqual(8);
    });
    it('diffDays_newYear', 0, () => {
      expect(diffDays(epochDayFromYmd(2027, 1, 1), epochDayFromYmd(2026, 12, 31))).assertEqual(1);
    });
    it('diffDays_leapDay', 0, () => {
      expect(diffDays(epochDayFromYmd(2028, 3, 1), epochDayFromYmd(2028, 2, 29))).assertEqual(1);
    });
    it('formatEpochDay_standard', 0, () => {
      expect(formatEpochDay(epochDayFromYmd(2026, 12, 29))).assertEqual('2026-12-29');
    });
    it('minutesOfDay_boundaries', 0, () => {
      expect(minutesOfDay(new Date(2026, 11, 22, 0, 0))).assertEqual(0);
      expect(minutesOfDay(new Date(2026, 11, 22, 9, 30))).assertEqual(570);
      expect(minutesOfDay(new Date(2026, 11, 22, 23, 59))).assertEqual(1439);
    });
  });
}
