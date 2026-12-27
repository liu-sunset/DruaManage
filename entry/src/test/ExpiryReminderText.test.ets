import { describe, it, expect } from '@ohos/hypium';
import { buildExpiryReminderText } from '../main/ets/common/ExpiryReminderText';

export default function expiryReminderTextTest() {
  describe('ExpiryReminderTextTest', () => {
    it('includes_medicine_name_for_upcoming_expiry', 0, () => {
      const text = buildExpiryReminderText('阿司匹林', 7);
      expect(text.title).assertEqual('阿司匹林 即将过期');
      expect(text.content).assertEqual('阿司匹林 还有 7 天到期，请及时购买新药');
    });
    it('includes_medicine_name_for_one_day_left', 0, () => {
      const text = buildExpiryReminderText('布洛芬', 1);
      expect(text.title).assertEqual('布洛芬 即将过期');
      expect(text.content).assertEqual('布洛芬 还有 1 天到期，请及时购买新药');
    });
    it('includes_medicine_name_when_expiring_today', 0, () => {
      const today = buildExpiryReminderText('降压药', 0);
      expect(today.title).assertEqual('降压药 今天到期');
      expect(today.content).assertEqual('降压药 今天到期，请检查是否已购新药');
      const past = buildExpiryReminderText('降压药', -1);
      expect(past.title).assertEqual('降压药 今天到期');
    });
    it('trims_name_and_falls_back_when_blank', 0, () => {
      const trimmed = buildExpiryReminderText(' 维生素C ', 3);
      expect(trimmed.title).assertEqual('维生素C 即将过期');
      const blank = buildExpiryReminderText('   ', 3);
      expect(blank.title).assertEqual('药品 即将过期');
    });
  });
}
