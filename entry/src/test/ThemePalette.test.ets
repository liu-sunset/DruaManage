import { describe, it, expect } from '@ohos/hypium';

type Palette = Record<string, string>;

// These are the approved 晴空云纱 light / 烟蓝石墨 dark values. Keep them in sync with
// resources/base/element/color.json and resources/dark/element/color.json.
const LIGHT: Palette = {
  'canvas': '#F8F7F1',
  'surface': '#FFFEFB',
  'surface_muted': '#ECF1F5',
  'divider': '#D6DEE3',
  'control_border': '#6C7F8E',
  'text_primary': '#1B2A33',
  'text_secondary': '#3F5260',
  'text_tertiary': '#566A77',
  'brand': '#A8C7E8',
  'on_brand': '#193245',
  'brand_ink': '#23597E',
  'brand_subtle': '#E1EEF8',
  'on_brand_subtle': '#1A4B6C',
  'secondary': '#F3E1A0',
  'on_secondary': '#4A3A12',
  'warning': '#735000',
  'warning_bg': '#FFF1C7',
  'warning_border': '#D6AE55',
  'danger': '#9B3A32',
  'danger_bg': '#FBE6E0',
  'danger_border': '#E3A69D',
  'success': '#1B6B58',
  'success_bg': '#DFF1EA',
  'start_window_background': '#F8F7F1'
};

const DARK_SMOKE_BLUE: Palette = {
  'canvas': '#14181B',
  'surface': '#1D2429',
  'surface_muted': '#222B32',
  'divider': '#303B44',
  'control_border': '#899BA8',
  'text_primary': '#F2F4F5',
  'text_secondary': '#CED7DD',
  'text_tertiary': '#A0AEB8',
  'brand': '#53798D',
  'on_brand': '#FFFFFF',
  'brand_ink': '#A5C0CD',
  'brand_subtle': '#263B48',
  'on_brand_subtle': '#C8DBE5',
  'secondary': '#53798D',
  'on_secondary': '#FFFFFF',
  'warning': '#D0DDE4',
  'warning_bg': '#303E47',
  'warning_border': '#526C7B',
  'danger': '#E2AAA3',
  'danger_bg': '#3B2525',
  'danger_border': '#6D4844',
  'success': '#A9C7D3',
  'success_bg': '#263B45',
  'start_window_background': '#14181B'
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
    it('uses_approved_qingkong_yunsha_light_palette', 0, () => {
      expect(LIGHT['canvas']).assertEqual('#F8F7F1');
      expect(LIGHT['brand']).assertEqual('#A8C7E8');
      expect(LIGHT['secondary']).assertEqual('#F3E1A0');
      expect(LIGHT['brand_ink']).assertEqual('#23597E');
      expect(LIGHT['on_brand']).assertEqual('#193245');
      expect(LIGHT['on_secondary']).assertEqual('#4A3A12');
      expect(LIGHT['start_window_background']).assertEqual(LIGHT['canvas']);
    });

    it('uses_only_smoke_blue_accents_on_deep_graphite_for_dark', 0, () => {
      expect(DARK_SMOKE_BLUE['canvas']).assertEqual('#14181B');
      expect(DARK_SMOKE_BLUE['surface']).assertEqual('#1D2429');
      expect(DARK_SMOKE_BLUE['brand']).assertEqual('#53798D');
      expect(DARK_SMOKE_BLUE['secondary']).assertEqual(DARK_SMOKE_BLUE['brand']);
      expect(DARK_SMOKE_BLUE['on_secondary']).assertEqual(DARK_SMOKE_BLUE['on_brand']);
      expect(DARK_SMOKE_BLUE['brand_ink']).assertEqual('#A5C0CD');
      expect(DARK_SMOKE_BLUE['warning']).assertEqual('#D0DDE4');
      expect(DARK_SMOKE_BLUE['success']).assertEqual('#A9C7D3');
      expect(DARK_SMOKE_BLUE['start_window_background']).assertEqual(DARK_SMOKE_BLUE['canvas']);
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

    it('keeps_smoke_blue_dark_text_and_control_boundaries_readable', 0, () => {
      expectReadable(DARK_SMOKE_BLUE, 'text_primary', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'text_secondary', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'text_tertiary', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'text_tertiary', 'surface_muted');
      expectReadable(DARK_SMOKE_BLUE, 'text_secondary', 'divider');
      expectReadable(DARK_SMOKE_BLUE, 'on_brand', 'brand');
      expectReadable(DARK_SMOKE_BLUE, 'brand_ink', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'brand_ink', 'surface_muted');
      expectReadable(DARK_SMOKE_BLUE, 'on_brand_subtle', 'brand_subtle');
      expectReadable(DARK_SMOKE_BLUE, 'on_secondary', 'secondary');
      expectReadable(DARK_SMOKE_BLUE, 'warning', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'warning', 'surface_muted');
      expectReadable(DARK_SMOKE_BLUE, 'warning', 'warning_bg');
      expectReadable(DARK_SMOKE_BLUE, 'danger', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'danger', 'danger_bg');
      expectReadable(DARK_SMOKE_BLUE, 'success', 'canvas');
      expectReadable(DARK_SMOKE_BLUE, 'success', 'success_bg');
      expect(contrast(DARK_SMOKE_BLUE['control_border'], DARK_SMOKE_BLUE['surface']) >= 3).assertTrue();
      // The muted action fill must also stay distinguishable on nested muted rows.
      expect(contrast(DARK_SMOKE_BLUE['brand'], DARK_SMOKE_BLUE['surface']) >= 3).assertTrue();
      expect(contrast(DARK_SMOKE_BLUE['brand'], DARK_SMOKE_BLUE['surface_muted']) >= 3).assertTrue();
    });

    it('keeps_dark_secondary_actions_in_the_same_low_saturation_smoke_blue_family', 0, () => {
      // No bright sky-blue or warm-yellow fill survives from the rejected dark draft.
      expect(DARK_SMOKE_BLUE['brand']).assertEqual('#53798D');
      expect(DARK_SMOKE_BLUE['secondary']).assertEqual('#53798D');
      expect(DARK_SMOKE_BLUE['warning']).assertEqual('#D0DDE4');
      expect(DARK_SMOKE_BLUE['success']).assertEqual('#A9C7D3');
      expect(luminance(DARK_SMOKE_BLUE['brand']) < 0.2).assertTrue();
      expect(contrast(DARK_SMOKE_BLUE['brand'], DARK_SMOKE_BLUE['canvas']) < 4.5).assertTrue();
      expect(contrast(DARK_SMOKE_BLUE['on_brand'], DARK_SMOKE_BLUE['brand']) >= 4.5).assertTrue();
    });

    it('never_uses_pastel_brand_as_small_text_on_light_surfaces', 0, () => {
      expect(contrast(LIGHT['brand'], LIGHT['canvas']) < 3).assertTrue();
      expect(contrast(LIGHT['brand_ink'], LIGHT['canvas']) >= 4.5).assertTrue();
      expect(contrast(LIGHT['text_tertiary'], LIGHT['divider']) < 4.5).assertTrue();
      expect(contrast(LIGHT['text_secondary'], LIGHT['divider']) >= 4.5).assertTrue();
    });
  });
}
