import { describe, it, expect } from '@ohos/hypium';
import { ReminderMutationLock } from '../main/ets/common/ReminderMutationLock';

function delay(ms: number): Promise<void> {
  return new Promise<void>((resolve) => {
    setTimeout(() => resolve(), ms);
  });
}

export default function reminderMutationLockTest() {
  describe('ReminderMutationLockTest', () => {
    it('runs_reminder_mutations_one_at_a_time', 0, async () => {
      const events: string[] = [];
      let active = 0;
      let maxActive = 0;
      let sequence = 0;
      const mutate = async (name: string): Promise<void> => {
        sequence += 1;
        const ticket = sequence;
        active += 1;
        maxActive = Math.max(maxActive, active);
        events.push(`start-${name}`);
        await delay(ticket === 1 ? 20 : 1);
        events.push(`end-${name}`);
        active -= 1;
      };

      const first = ReminderMutationLock.run(() => mutate('expiry'));
      const second = ReminderMutationLock.run(() => mutate('medication'));
      await Promise.all([first, second]);

      expect(maxActive).assertEqual(1);
      expect(events[0]).assertEqual('start-expiry');
      expect(events[1]).assertEqual('end-expiry');
      expect(events[2]).assertEqual('start-medication');
      expect(events[3]).assertEqual('end-medication');
    });

    it('continues_after_a_failed_mutation_and_preserves_its_error', 0, async () => {
      const events: string[] = [];
      const failed = ReminderMutationLock.run(async () => {
        events.push('failed-start');
        await Promise.resolve();
        throw new Error('publish failed');
      });
      const after = ReminderMutationLock.run(async () => {
        events.push('next');
      });

      let message = '';
      try {
        await failed;
      } catch (error) {
        message = (error as Error).message;
      }
      await after;

      expect(message).assertEqual('publish failed');
      expect(events[0]).assertEqual('failed-start');
      expect(events[1]).assertEqual('next');
    });
  });
}
