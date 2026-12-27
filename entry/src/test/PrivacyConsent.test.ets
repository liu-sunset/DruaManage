import { describe, it, expect } from '@ohos/hypium';
import { isPrivacyConsentAgreed } from '../main/ets/common/PrivacyConsent';

export default function privacyConsentTest() {
  describe('PrivacyConsentTest', () => {
    it('accepts_agreed_event_for_current_app', 0, () => {
      expect(isPrivacyConsentAgreed('{"resultType":1,"appIndex":0}', 0)).assertTrue();
    });
    it('accepts_agreed_event_without_app_index', 0, () => {
      expect(isPrivacyConsentAgreed('{"resultType":1}', 0)).assertTrue();
    });
    it('ignores_disagreed_event', 0, () => {
      expect(isPrivacyConsentAgreed('{"resultType":0,"appIndex":0}', 0)).assertFalse();
    });
    it('ignores_event_for_another_app_clone', 0, () => {
      expect(isPrivacyConsentAgreed('{"resultType":1,"appIndex":1}', 0)).assertFalse();
    });
    it('ignores_empty_or_invalid_event_data', 0, () => {
      expect(isPrivacyConsentAgreed(undefined, 0)).assertFalse();
      expect(isPrivacyConsentAgreed('', 0)).assertFalse();
      expect(isPrivacyConsentAgreed('not-json', 0)).assertFalse();
    });
  });
}
