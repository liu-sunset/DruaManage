/**
 * Window-width layout decisions for the adaptive shell. Kept free of ArkUI types
 * so every boundary and margin can be verified by local unit tests.
 */
export enum LayoutClass {
  XS = 0,
  SM = 1,
  MD = 2,
  LG = 3,
  XL = 4
}

export function layoutClassForWidth(width: number): LayoutClass {
  if (width < 320) {
    return LayoutClass.XS;
  }
  if (width < 600) {
    return LayoutClass.SM;
  }
  if (width < 840) {
    return LayoutClass.MD;
  }
  if (width < 1440) {
    return LayoutClass.LG;
  }
  return LayoutClass.XL;
}

export function usesWideShell(width: number): boolean {
  const layout = layoutClassForWidth(width);
  return layout === LayoutClass.LG || layout === LayoutClass.XL;
}

export function pageMarginForWidth(width: number): number {
  const layout = layoutClassForWidth(width);
  if (layout === LayoutClass.XL) {
    return 40;
  }
  if (layout === LayoutClass.LG) {
    return 32;
  }
  if (layout === LayoutClass.MD) {
    return 24;
  }
  return 16;
}

export function contentMaxWidthForWidth(width: number): number {
  const layout = layoutClassForWidth(width);
  if (layout === LayoutClass.MD) {
    return 680;
  }
  if (layout === LayoutClass.LG || layout === LayoutClass.XL) {
    return 720;
  }
  return width;
}
