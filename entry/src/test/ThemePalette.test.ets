import { describe, it, expect } from '@ohos/hypium';

type Palette = Record<string, string>;

// These are the approved paper light / walnut dark values. Keep them in sync with
// resources/base/element/color.json and resources/dark/element/color.json.
const LIGHT: Palette = {
  'canvas': '#FCF8F1',
  'surface': '#FCF8F1',
  'surface_muted': '#F3EAE0',
  'divider': '#C9C6C1',
  'control_border': '#877563',
  'text_primary': '#402F26',
  'text_secondary': '#4C392E',
  'text_tertiary': '#70584B',
  'brand': '#70584B',
  'on_brand': '#FCF8F1',
  'brand_ink': '#70584B',
  'brand_subtle': '#E8D9C8',
  'on_brand_subtle': '#493629',
  'secondary': '#E8D9C8',
  'on_secondary': '#493629',
  'warning': '#80431F',
  'warning_bg': '#F8E6CE',
  'warning_border': '#A56537',
  'danger': '#96392E',
  'danger_bg': '#FBE6E0',
  'danger_border': '#B56A5D',
  'success': '#53412E',
  'success_bg': '#EBE0D2',
  'start_window_background': '#FCF8F1'
};

const DARK_WALNUT: Palette = {
  'canvas': '#26211E',
  'surface': '#26211E',
  'surface_muted': '#352C26',
  'divider': '#65574F',
  'control_border': '#B9A38D',
  'text_primary': '#FFF3E4',
  'text_secondary': '#FBEFE2',
  'text_tertiary': '#D4BEA8',
  'brand': '#E8D9C8',
  'on_brand': '#33271F',
  'brand_ink': '#E8D9C8',
  'brand_subtle': '#40352E',
  'on_brand_subtle': '#FFF3E4',
  'secondary': '#E8D9C8',
  'on_secondary': '#33271F',
  'warning': '#FFC392',
  'warning_bg': '#493428',
  'warning_border': '#B58965',
  'danger': '#FFBAA7',
  'danger_bg': '#482B26',
  'danger_border': '#BD8070',
  'success': '#E3CFB6',
  'success_bg': '#40352E',
  'start_window_background': '#26211E'
};

function channel(hex: string, offset: number): number {
  const value = parseInt(hex.substring(offset, offset + 2), 16) / 255;
  return value <= 0.04045 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
}

function luminance(hex: string): number {
  return channel(hex, 1) * 0.2126 + channel(hex, 3) * 0.7152 + channel(hex, 5) * 0.0722;
}

function contrast(foreground: string, background: string): number {
  const a = luminance(foreground);
  const b = luminance(background);
  return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
}

function expectReadable(palette: Palette, fg: string, bg: string): void {
  expect(contrast(palette[fg], palette[bg]) >= 4.5).assertTrue();
}

export default function themePaletteTest() {
  describe('ThemePaletteTest', () => {
    it('uses_approved_paper_light_palette', 0, () => {
      expect(LIGHT['canvas']).assertEqual('#FCF8F1');
      expect(LIGHT['brand']).assertEqual('#70584B');
      expect(LIGHT['secondary']).assertEqual('#E8D9C8');
      expect(LIGHT['brand_ink']).assertEqual('#70584B');
      expect(LIGHT['on_brand']).assertEqual('#FCF8F1');
      expect(LIGHT['on_secondary']).assertEqual('#493629');
      expect(LIGHT['start_window_background']).assertEqual(LIGHT['canvas']);
    });

    it('uses_only_warm_accents_on_walnut_for_dark', 0, () => {
      expect(DARK_WALNUT['canvas']).assertEqual('#26211E');
      expect(DARK_WALNUT['surface']).assertEqual('#26211E');
      expect(DARK_WALNUT['brand']).assertEqual('#E8D9C8');
      expect(DARK_WALNUT['secondary']).assertEqual(DARK_WALNUT['brand']);
      expect(DARK_WALNUT['on_secondary']).assertEqual(DARK_WALNUT['on_brand']);
      expect(DARK_WALNUT['brand_ink']).assertEqual('#E8D9C8');
      expect(DARK_WALNUT['warning']).assertEqual('#FFC392');
      expect(DARK_WALNUT['success']).assertEqual('#E3CFB6');
      expect(DARK_WALNUT['start_window_background']).assertEqual(DARK_WALNUT['canvas']);
    });

    it('keeps_light_text_and_control_boundaries_readable', 0, () => {
      expectReadable(LIGHT, 'text_primary', 'canvas');
      expectReadable(LIGHT, 'text_secondary', 'canvas');
      expectReadable(LIGHT, 'text_tertiary', 'canvas');
      expectReadable(LIGHT, 'text_tertiary', 'surface_muted');
      expectReadable(LIGHT, 'text_secondary', 'divider');
      expectReadable(LIGHT, 'on_brand', 'brand');
      expectReadable(LIGHT, 'brand_ink', 'canvas');
      expectReadable(LIGHT, 'on_brand_subtle', 'brand_subtle');
      expectReadable(LIGHT, 'on_secondary', 'secondary');
      expectReadable(LIGHT, 'warning', 'canvas');
      expectReadable(LIGHT, 'warning', 'surface_muted');
      expectReadable(LIGHT, 'warning', 'warning_bg');
      expectReadable(LIGHT, 'danger', 'canvas');
      expectReadable(LIGHT, 'danger', 'danger_bg');
      expectReadable(LIGHT, 'success', 'canvas');
      expectReadable(LIGHT, 'success', 'success_bg');
      expect(contrast(LIGHT['control_border'], LIGHT['surface']) >= 3).assertTrue();
    });

    it('keeps_warm_dark_text_and_control_boundaries_readable', 0, () => {
      expectReadable(DARK_WALNUT, 'text_primary', 'canvas');
      expectReadable(DARK_WALNUT, 'text_secondary', 'canvas');
      expectReadable(DARK_WALNUT, 'text_tertiary', 'canvas');
      expectReadable(DARK_WALNUT, 'text_tertiary', 'surface_muted');
      expectReadable(DARK_WALNUT, 'text_secondary', 'divider');
      expectReadable(DARK_WALNUT, 'on_brand', 'brand');
      expectReadable(DARK_WALNUT, 'brand_ink', 'canvas');
      expectReadable(DARK_WALNUT, 'brand_ink', 'surface_muted');
      expectReadable(DARK_WALNUT, 'on_brand_subtle', 'brand_subtle');
      expectReadable(DARK_WALNUT, 'on_secondary', 'secondary');
      expectReadable(DARK_WALNUT, 'warning', 'canvas');
      expectReadable(DARK_WALNUT, 'warning', 'surface_muted');
      expectReadable(DARK_WALNUT, 'warning', 'warning_bg');
      expectReadable(DARK_WALNUT, 'danger', 'canvas');
      expectReadable(DARK_WALNUT, 'danger', 'danger_bg');
      expectReadable(DARK_WALNUT, 'success', 'canvas');
      expectReadable(DARK_WALNUT, 'success', 'success_bg');
      expect(contrast(DARK_WALNUT['control_border'], DARK_WALNUT['surface']) >= 3).assertTrue();
      // The muted action fill must also stay distinguishable on nested muted rows.
      expect(contrast(DARK_WALNUT['brand'], DARK_WALNUT['surface']) >= 3).assertTrue();
      expect(contrast(DARK_WALNUT['brand'], DARK_WALNUT['surface_muted']) >= 3).assertTrue();
    });

    it('keeps_dark_secondary_actions_in_the_same_warm_family', 0, () => {
      // No bright sky-blue or warm-yellow fill survives from the rejected dark draft.
      expect(DARK_WALNUT['brand']).assertEqual('#E8D9C8');
      expect(DARK_WALNUT['secondary']).assertEqual('#E8D9C8');
      expect(DARK_WALNUT['warning']).assertEqual('#FFC392');
      expect(DARK_WALNUT['success']).assertEqual('#E3CFB6');
      expect(luminance(DARK_WALNUT['brand']) > 0.5).assertTrue();
      expect(contrast(DARK_WALNUT['brand'], DARK_WALNUT['canvas']) >= 4.5).assertTrue();
      expect(contrast(DARK_WALNUT['on_brand'], DARK_WALNUT['brand']) >= 4.5).assertTrue();
    });

    it('keeps_ink_readable_on_light_surfaces', 0, () => {
      expect(contrast(LIGHT['brand'], LIGHT['canvas']) >= 4.5).assertTrue();
      expect(contrast(LIGHT['brand_ink'], LIGHT['canvas']) >= 4.5).assertTrue();
      expect(contrast(LIGHT['text_tertiary'], LIGHT['divider']) < 4.5).assertTrue();
      expect(contrast(LIGHT['text_secondary'], LIGHT['divider']) >= 4.5).assertTrue();
    });
  });
}
