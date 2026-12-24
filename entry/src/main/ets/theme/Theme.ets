export class Space {
  static readonly xxs: number = 4;
  static readonly xs: number = 8;
  static readonly sm: number = 12;
  static readonly md: number = 16;
  static readonly lg: number = 24;
  static readonly xl: number = 32;
  static readonly xxl: number = 40;
  static readonly xxxl: number = 48;
  static readonly xxxxl: number = 64;
  // Compatibility aliases for pages still being migrated; new UI uses the scale above.
  static readonly pageMargin: number = 16;
}

export class Radius {
  static readonly xs: number = 8;
  static readonly sm: number = 12;
  static readonly md: number = 16;
  static readonly lg: number = 20;
  static readonly xl: number = 28;
  static readonly full: number = 999;
  // Compatibility aliases for pages still being migrated.
  static readonly card: number = 20;
  static readonly input: number = 12;
  static readonly pill: number = 16;
}

/** Semantic type scale, in fp; line heights stay paired with their size. */
export class TypeSize {
  static readonly display: number = 44;
  static readonly pageTitleWide: number = 32;
  static readonly pageTitleCompact: number = 28;
  static readonly section: number = 22;
  static readonly cardTitle: number = 18;
  static readonly body: number = 16;
  static readonly meta: number = 14;
  static readonly caption: number = 12;
}

export class TypeLine {
  static readonly display: number = 52;
  static readonly pageTitleWide: number = 40;
  static readonly pageTitleCompact: number = 36;
  static readonly section: number = 30;
  static readonly cardTitle: number = 26;
  static readonly body: number = 24;
  static readonly meta: number = 22;
  static readonly caption: number = 18;
}

/** Layout metrics are in vp and driven by available width, never device names. */
export class LayoutSize {
  static readonly compactBreakpoint: number = 600;
  static readonly wideBreakpoint: number = 840;
  static readonly extraWideBreakpoint: number = 1440;
  static readonly shellMax: number = 1440;
  static readonly sidebar: number = 344;
  static readonly formMax: number = 720;
  static readonly readingMax: number = 640;
  static readonly mediumContentMax: number = 680;
  static readonly minTouch: number = 48;
  static readonly minSmallTarget: number = 40;
}

export class MotionDuration {
  static readonly instant: number = 100;
  static readonly short: number = 150;
  static readonly local: number = 200;
  static readonly full: number = 300;
}
