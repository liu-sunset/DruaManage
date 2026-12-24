/**
 * Native title materials are an enhancement, not a reason to overlap content.
 * Standard placement lets the system bar take its own layout space. Keeping
 * this decision pure makes the safe fallback easy to regression-test.
 */
export class TitleMaterialPolicy {
  useSystemMaterial: boolean = false;
  keepTitleInFlow: boolean = true;
}

export function titleMaterialPolicy(immersiveSupported: boolean): TitleMaterialPolicy {
  const policy = new TitleMaterialPolicy();
  policy.useSystemMaterial = immersiveSupported;
  return policy;
}
