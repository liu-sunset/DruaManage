import { describe, it, expect } from '@ohos/hypium';
import { LatestRead } from '../main/ets/common/LatestRead';

class Deferred<T> {
  readonly promise: Promise<T>;
  resolve: (value: T) => void = () => {};

  constructor() {
    this.promise = new Promise<T>((resolve) => {
      this.resolve = resolve;
    });
  }
}

export default function latestReadTest() {
  describe('LatestReadTest', () => {
    it('only_latest_generation_is_current', 0, () => {
      const reads = new LatestRead();
      const first = reads.begin();
      const second = reads.begin();

      expect(reads.isCurrent(first)).assertFalse();
      expect(reads.isCurrent(second)).assertTrue();
    });

    it('older_check_returning_after_grant_cannot_restore_missing_permission', 0, async () => {
      const reads = new LatestRead();
      const beforeGrant = new Deferred<boolean>();
      let bannerVisible = true;

      // 弹窗出现前首页发起的读取，用户同意时仍未返回。
      const firstRead = reads.begin();
      const firstResult = beforeGrant.promise.then((enabled: boolean) => {
        if (reads.isCurrent(firstRead)) {
          bannerVisible = !enabled;
        }
      });

      // 授权结果返回后重新读取，确认权限已开启并隐藏横幅。
      const afterGrant = reads.begin();
      if (reads.isCurrent(afterGrant)) {
        bannerVisible = !(await Promise.resolve(true));
      }
      expect(bannerVisible).assertFalse();

      // 更早发起、更晚返回的 false 不能覆盖已经更新的结果。
      beforeGrant.resolve(false);
      await firstResult;
      expect(bannerVisible).assertFalse();
    });

    it('newer_check_after_grant_replaces_earlier_missing_permission', 0, async () => {
      const reads = new LatestRead();
      let bannerVisible = false;

      const beforeGrant = reads.begin();
      if (reads.isCurrent(beforeGrant)) {
        bannerVisible = !(await Promise.resolve(false));
      }
      expect(bannerVisible).assertTrue();

      const afterGrant = reads.begin();
      if (reads.isCurrent(afterGrant)) {
        bannerVisible = !(await Promise.resolve(true));
      }
      expect(bannerVisible).assertFalse();
    });
  });
}
