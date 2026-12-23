/**
 * 管理异步创建且只创建一次的资源。
 * 初始化期间到达的读取会等待同一个 Promise，初始化失败后允许再次尝试。
 */
export class AsyncSingleton<T> {
  private readonly name: string;
  private value: T | null = null;
  private pending: Promise<T> | null = null;

  constructor(name: string) {
    this.name = name;
  }

  getOrInit(loader: () => Promise<T>): Promise<T> {
    if (this.value !== null) {
      return Promise.resolve(this.value);
    }
    if (this.pending !== null) {
      return this.pending;
    }
    const pending = this.load(loader);
    this.pending = pending;
    pending.catch(() => {
      if (this.pending === pending) {
        this.pending = null;
      }
    });
    return pending;
  }

  get(): Promise<T> {
    if (this.value !== null) {
      return Promise.resolve(this.value);
    }
    const pending = this.pending;
    if (pending === null) {
      return Promise.reject(new Error(`${this.name} has not been initialized`));
    }
    return pending;
  }

  private async load(loader: () => Promise<T>): Promise<T> {
    const value = await loader();
    this.value = value;
    return value;
  }
}
