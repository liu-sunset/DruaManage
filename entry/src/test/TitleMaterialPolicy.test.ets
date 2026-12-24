import { describe, it, expect } from '@ohos/hypium';
import { titleMaterialPolicy } from '../main/ets/common/TitleMaterialPolicy';

export default function titleMaterialPolicyTest() {
  describe('TitleMaterialPolicyTest', () => {
    it('keeps_the_title_in_flow_when_native_material_is_supported', 0, () => {
      const policy = titleMaterialPolicy(true);
      expect(policy.useSystemMaterial).assertTrue();
      expect(policy.keepTitleInFlow).assertTrue();
    });
    it('uses_the_same_non_overlapping_layout_on_fallback_devices', 0, () => {
      const policy = titleMaterialPolicy(false);
      expect(policy.useSystemMaterial).assertFalse();
      expect(policy.keepTitleInFlow).assertTrue();
    });
  });
}
