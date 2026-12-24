import { describe, it, expect } from '@ohos/hypium';
import { epochDayFromYmd } from '../main/ets/common/DateUtils';
import { countdownDisplay, countdownText, statusOf, statusText } from '../main/ets/common/StatusUtils';
import { MedicineStatus } from '../main/ets/model/Medicine';

export default function statusUtilsTest() {
  describe('StatusUtilsTest', () => {
    it('statusOf_mapping', 0, () => {
      const today = epochDayFromYmd(2026, 12, 22);
      expect(statusOf(epochDayFromYmd(2026, 12, 21), today)).assertEqual(MedicineStatus.EXPIRED);
      expect(statusOf(epochDayFromYmd(2026, 12, 22), today)).assertEqual(MedicineStatus.EXPIRING);
      expect(statusOf(epochDayFromYmd(2026, 12, 29), today)).assertEqual(MedicineStatus.EXPIRING);
      expect(statusOf(epochDayFromYmd(2026, 12, 30), today)).assertEqual(MedicineStatus.NORMAL);
    });
    it('statusText_known', 0, () => {
      expect(statusText(MedicineStatus.EXPIRED)).assertEqual('已过期');
      expect(statusText(MedicineStatus.EXPIRING)).assertEqual('即将过期');
      expect(statusText(MedicineStatus.NORMAL)).assertEqual('正常');
    });
    it('countdownText_concise', 0, () => {
      expect(countdownText(-27)).assertEqual('已过期27天');
      expect(countdownText(0)).assertEqual('今天到期');
      expect(countdownText(4)).assertEqual('剩余4天');
    });
    it('countdownDisplay_keeps_amounts_separated_and_readable', 0, () => {
      expect(countdownDisplay(-27)).assertEqual('已过期 27 天');
      expect(countdownDisplay(0)).assertEqual('今天到期');
      expect(countdownDisplay(4)).assertEqual('剩余 4 天');
    });
  });
}
