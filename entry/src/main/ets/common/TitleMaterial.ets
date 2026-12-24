import { uiMaterial } from '@kit.ArkUI';

/**
 * Opt a system title bar into the platform's adaptive material when available.
 * Unsupported devices keep the opaque paper header. Never replaces content surfaces.
 */
export function createImmersiveTitleOptions(): NavigationTitleOptions {
  const options: NavigationTitleOptions = {};
  try {
    if (uiMaterial.isImmersiveMaterialSupported()) {
      options.systemMaterial = new uiMaterial.ImmersiveMaterial();
      options.barStyle = BarStyle.STACK;
    }
  } catch (err) {
    console.warn(`immersive title unavailable: ${(err as Error).message}`);
  }
  return options;
}
