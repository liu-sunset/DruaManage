import { describe, it, expect } from '@ohos/hypium';
import { AsyncSingleton } from '../main/ets/common/AsyncSingleton';

class Deferred<T> {
  readonly promise: Promise<T>;
  resolve: (value: T) => void = () => {};

  constructor() {
    this.promise = new Promise<T>((resolve) => {
      this.resolve = resolve;
    });
  }
}

export default function asyncSingletonTest() {
  describe('AsyncSingletonTest', () => {
    it('get_waits_for_in_flight_initialization', 0, async () => {
      const database = new Deferred<string>();
      const resource = new AsyncSingleton<string>('TestStore');
      let loads = 0;
      const init = resource.getOrInit(() => {
        loads += 1;
        return database.promise;
      });
      let observed = '';
      const read = resource.get().then((value: string) => {
        observed = value;
        return value;
      });

      await Promise.resolve();
      expect(loads).assertEqual(1);
      expect(observed).assertEqual('');

      database.resolve('ready');
      expect(await init).assertEqual('ready');
      expect(await read).assertEqual('ready');
      expect(observed).assertEqual('ready');
      expect(await resource.get()).assertEqual('ready');
    });

    it('concurrent_init_calls_share_one_load', 0, async () => {
      const database = new Deferred<string>();
      const resource = new AsyncSingleton<string>('TestStore');
      let firstLoads = 0;
      let secondLoads = 0;
      const first = resource.getOrInit(() => {
        firstLoads += 1;
        return database.promise;
      });
      const second = resource.getOrInit(() => {
        secondLoads += 1;
        return Promise.resolve('other');
      });

      expect(firstLoads).assertEqual(1);
      expect(secondLoads).assertEqual(0);
      database.resolve('database');
      expect(await first).assertEqual('database');
      expect(await second).assertEqual('database');

      let cachedLoads = 0;
      const cached = resource.getOrInit(() => {
        cachedLoads += 1;
        return Promise.resolve('other');
      });
      expect(cachedLoads).assertEqual(0);
      expect(await cached).assertEqual('database');
      expect(firstLoads).assertEqual(1);
      expect(secondLoads).assertEqual(0);
    });

    it('failed_initialization_rejects_waiters_and_allows_retry', 0, async () => {
      const resource = new AsyncSingleton<string>('TestStore');
      let attempts = 0;
      const first = resource.getOrInit(() => {
        attempts += 1;
        return Promise.reject(new Error('disk busy'));
      });
      let readError = '';
      const read = resource.get().catch((err: Error) => {
        readError = err.message;
      });

      const initError = await first.catch((err: Error): string => err.message);
      expect(initError).assertEqual('disk busy');
      await read;
      expect(readError).assertEqual('disk busy');

      const retry = resource.getOrInit(() => {
        attempts += 1;
        return Promise.resolve('ready');
      });
      expect(attempts).assertEqual(2);
      expect(await retry).assertEqual('ready');
      expect(await resource.get()).assertEqual('ready');
    });

    it('get_without_initialization_reports_error', 0, async () => {
      const resource = new AsyncSingleton<string>('TestStore');
      let message = '';
      try {
        await resource.get();
      } catch (err) {
        message = (err as Error).message;
      }
      expect(message).assertEqual('TestStore has not been initialized');
    });
  });
}
