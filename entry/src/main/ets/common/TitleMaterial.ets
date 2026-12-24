import { uiMaterial } from '@kit.ArkUI';
import { titleMaterialPolicy } from './TitleMaterialPolicy';

/**
 * Opt a system title bar into the platform's adaptive material when available.
 * Unsupported devices keep the opaque paper header. Never replaces content surfaces.
 */
export function createImmersiveTitleOptions(backgroundColor: ResourceColor): NavigationTitleOptions {
  const options: NavigationTitleOptions = { backgroundColor };
  try {
    const policy = titleMaterialPolicy(uiMaterial.isImmersiveMaterialSupported());
    if (policy.useSystemMaterial) {
      options.systemMaterial = new uiMaterial.ImmersiveMaterial();
    }
    if (policy.keepTitleInFlow) {
      // Keep the system title bar in flow so scrolled form content never runs
      // underneath its text. The native material still supplies its surface.
      options.barStyle = BarStyle.STANDARD;
    }
  } catch (err) {
    console.warn(`immersive title unavailable: ${(err as Error).message}`);
  }
  return options;
}
