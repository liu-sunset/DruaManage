/**
 * 为异步状态读取分配代次，较早发起但较晚返回的结果不能覆盖较新的读取结果。
 */
export class LatestRead {
  private generation: number = 0;

  begin(): number {
    this.generation += 1;
    return this.generation;
  }

  isCurrent(generation: number): boolean {
    return generation === this.generation;
  }
}
