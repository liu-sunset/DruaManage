import { describe, it, expect } from '@ohos/hypium';
import { openRootDestination, RootNavigationStack } from '../main/ets/common/AppNavigation';

class RecordingNavigationStack implements RootNavigationStack {
  names: string[] = [];
  events: string[] = [];

  clear(animated?: boolean): void {
    this.events.push('clear:' + (animated === false ? 'immediate' : 'animated'));
    this.names = [];
  }

  pushPathByName(name: string, param: Object): void {
    this.events.push('push:' + name);
    this.names.push(name);
  }
}

export default function appNavigationTest() {
  describe('AppNavigationTest', () => {
    it('reopens_settings_after_switching_back_to_new_medicine', 0, () => {
      const stack = new RecordingNavigationStack();

      openRootDestination(stack, 'EditMedicine', new Object());
      openRootDestination(stack, 'Settings', new Object());
      openRootDestination(stack, 'EditMedicine', new Object());
      openRootDestination(stack, 'Settings', new Object());

      expect(stack.names.length).assertEqual(1);
      expect(stack.names[0]).assertEqual('Settings');
      expect(stack.events[6]).assertEqual('clear:immediate');
      expect(stack.events[7]).assertEqual('push:Settings');
    });

    it('does_not_stack_root_pages_or_reuse_hidden_destinations', 0, () => {
      const stack = new RecordingNavigationStack();

      openRootDestination(stack, 'EditMedicine', new Object());
      openRootDestination(stack, 'TodayMedication', new Object());
      openRootDestination(stack, 'EditMedicine', new Object());

      expect(stack.names.length).assertEqual(1);
      expect(stack.names[0]).assertEqual('EditMedicine');
      expect(stack.events.join('|')).assertEqual(
        'clear:immediate|push:EditMedicine|clear:immediate|push:TodayMedication|clear:immediate|push:EditMedicine');
    });
  });
}
