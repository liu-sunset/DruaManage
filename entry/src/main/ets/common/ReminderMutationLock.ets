/**
 * Serializes expiry and medication reminder reconciliation so their shared 64-slot quota is read consistently.
 */
export class ReminderMutationLock {
  private static queue: Promise<void> = Promise.resolve();

  static run(task: () => Promise<void>): Promise<void> {
    const next = ReminderMutationLock.queue.then(task, task);
    ReminderMutationLock.queue = next.then((): void => {}, (): void => {});
    return next;
  }
}
