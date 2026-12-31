import { describe, it, expect } from '@ohos/hypium';
import { atRoot, journalButtonWidth } from '../main/ets/common/AppNavigation';

export default function appNavigationTest() {
  describe('AppNavigationTest', () => {
    it('recognizes_only_visible_root_pages', 0, () => {
      expect(atRoot(0, [])).assertTrue();
      expect(atRoot(1, ['TodayMedication'])).assertTrue();
      expect(atRoot(2, ['Cabinet'])).assertTrue();
      expect(atRoot(3, ['Settings'])).assertTrue();
      expect(atRoot(0, ['Settings'])).assertFalse();
      expect(atRoot(3, ['Settings', 'EditMedicine'])).assertFalse();
      expect(atRoot(3, ['EditMedicine'])).assertFalse();
    });

    it('allows_returning_to_the_tab_from_detail_and_editors', 0, () => {
      expect(atRoot(2, ['Cabinet', 'MedicineDetail'])).assertFalse();
      expect(atRoot(2, ['Cabinet', 'MedicineDetail', 'EditMedicine'])).assertFalse();
      expect(atRoot(1, ['TodayMedication', 'EditMedication'])).assertFalse();
      expect(atRoot(1, ['EditMedication'])).assertFalse();
    });

    it('keeps_four_columns_compact_with_safe_gutters', 0, () => {
      for (const width of [288, 320, 400, 540]) {
        const cell = journalButtonWidth(width);
        expect(cell >= 48 && cell <= 84).assertTrue();
        expect((width - 4 * cell) / 2 >= 16).assertTrue();
      }
    });
  });
}
