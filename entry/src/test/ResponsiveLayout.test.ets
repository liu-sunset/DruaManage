import { describe, it, expect } from '@ohos/hypium';
import {
  contentMaxWidthForWidth,
  LayoutClass,
  layoutClassForWidth,
  pageMarginForWidth,
  usesWideShell
} from '../main/ets/common/ResponsiveLayout';
import { LayoutSize, Radius, Space, TypeLine, TypeSize } from '../main/ets/theme/Theme';

export default function responsiveLayoutTest() {
  describe('ResponsiveLayoutTest', () => {
    it('classifies_width_at_approved_breakpoints', 0, () => {
      expect(layoutClassForWidth(0)).assertEqual(LayoutClass.XS);
      expect(layoutClassForWidth(319)).assertEqual(LayoutClass.XS);
      expect(layoutClassForWidth(320)).assertEqual(LayoutClass.SM);
      expect(layoutClassForWidth(599)).assertEqual(LayoutClass.SM);
      expect(layoutClassForWidth(600)).assertEqual(LayoutClass.MD);
      expect(layoutClassForWidth(839)).assertEqual(LayoutClass.MD);
      expect(layoutClassForWidth(840)).assertEqual(LayoutClass.LG);
      expect(layoutClassForWidth(1439)).assertEqual(LayoutClass.LG);
      expect(layoutClassForWidth(1440)).assertEqual(LayoutClass.XL);
    });
    it('wide_shell_is_decided_by_available_width_not_device_name', 0, () => {
      expect(usesWideShell(839)).assertFalse();
      expect(usesWideShell(840)).assertTrue();
      expect(usesWideShell(1439)).assertTrue();
      expect(usesWideShell(1920)).assertTrue();
    });
    it('page_margins_follow_four_approved_steps', 0, () => {
      expect(pageMarginForWidth(280)).assertEqual(16);
      expect(pageMarginForWidth(600)).assertEqual(24);
      expect(pageMarginForWidth(840)).assertEqual(32);
      expect(pageMarginForWidth(1440)).assertEqual(40);
    });
    it('reading_and_form_width_are_bounded', 0, () => {
      expect(contentMaxWidthForWidth(390)).assertEqual(390);
      expect(contentMaxWidthForWidth(700)).assertEqual(680);
      expect(contentMaxWidthForWidth(1100)).assertEqual(720);
      expect(contentMaxWidthForWidth(1800)).assertEqual(720);
      expect(LayoutSize.shellMax).assertEqual(1440);
      expect(LayoutSize.mediumContentMax).assertEqual(680);
    });
    it('tokens_match_morning_mist_notes', 0, () => {
      expect(Space.xxs).assertEqual(4);
      expect(Space.xs).assertEqual(8);
      expect(Space.sm).assertEqual(12);
      expect(Space.md).assertEqual(16);
      expect(Space.lg).assertEqual(24);
      expect(Space.xl).assertEqual(32);
      expect(Space.xxl).assertEqual(40);
      expect(Space.xxxl).assertEqual(48);
      expect(Space.xxxxl).assertEqual(64);
      expect(TypeSize.pageTitleWide).assertEqual(32);
      expect(TypeLine.pageTitleWide).assertEqual(40);
      expect(TypeSize.display).assertEqual(44);
      expect(TypeLine.display).assertEqual(52);
      expect(TypeSize.body).assertEqual(16);
      expect(TypeLine.body).assertEqual(24);
      expect(Radius.sm).assertEqual(12);
      expect(Radius.md).assertEqual(16);
      expect(Radius.lg).assertEqual(20);
      expect(LayoutSize.formMax).assertEqual(720);
      expect(LayoutSize.mediumContentMax).assertEqual(680);
    });
  });
}
