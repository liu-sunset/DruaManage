export const PRIVACY_STATE_CHANGED_EVENT: string = 'usual.event.PRIVACY_STATE_CHANGED';
export const PRIVACY_CONSENT_AGREED: number = 1;

interface PrivacyStateEvent {
  resultType?: number;
  appIndex?: number;
}

export function isPrivacyConsentAgreed(data: string | undefined, appIndex: number): boolean {
  if (data === undefined || data.length === 0) {
    return false;
  }
  try {
    const event = JSON.parse(data) as PrivacyStateEvent;
    if (event.resultType !== PRIVACY_CONSENT_AGREED) {
      return false;
    }
    return event.appIndex === undefined || event.appIndex === appIndex;
  } catch (error) {
    return false;
  }
}
