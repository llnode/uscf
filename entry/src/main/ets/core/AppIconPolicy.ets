export type UscfIconPairId = 'b4' | 'b1' | 'b2' | 'b3';
export type UscfIconMode = 'system' | 'light' | 'dark';

export interface UscfIconPairMeta {
  id: UscfIconPairId;
  code: string;
  zhName: string;
  enName: string;
  subtitle: string;
  badge: string;
  lightIconName: string; // '' means AppScope/app.json5 packaged default app_icon (B4 Light)
  darkIconName: string;
}

export const DEFAULT_USCF_ICON_PAIR: UscfIconPairId = 'b4';
export const DEFAULT_USCF_ICON_MODE: UscfIconMode = 'system';

// Four paired Light + Dark Bauhaus card icon sets (8 icons total).
// Default packaged app_icon is B4 Light (''), switching automatically with device light/dark mode.
export const USCF_ICON_PAIRS: UscfIconPairMeta[] = [
  {
    id: 'b4',
    code: 'B4',
    zhName: '经典航旅',
    enName: 'Heritage Aero',
    subtitle: '经典蓝底 · 航旅纸飞机徽标',
    badge: '默认',
    lightIconName: '',
    darkIconName: 'uscf_b4_dark'
  },
  {
    id: 'b1',
    code: 'B1',
    zhName: '包豪斯卡片',
    enName: 'Bauhaus Card',
    subtitle: '极简磁条 + 切角蓝圆点',
    badge: '极简',
    lightIconName: 'uscf_b1_light',
    darkIconName: 'uscf_b1_dark'
  },
  {
    id: 'b2',
    code: 'B2',
    zhName: '极简双卡',
    enName: 'Twin Cards',
    subtitle: '极简双卡叠层 · 玩卡社区',
    badge: '玩卡',
    lightIconName: 'uscf_b2_light',
    darkIconName: 'uscf_b2_dark'
  },
  {
    id: 'b3',
    code: 'B3',
    zhName: '博朗蓝条',
    enName: 'Rams Stripe',
    subtitle: '博朗蓝条 · 经典工业设计',
    badge: '工业',
    lightIconName: 'uscf_b3_light',
    darkIconName: 'uscf_b3_dark'
  }
];

export function normalizeIconPairId(id?: string): UscfIconPairId {
  if (id === 'b4' || id === 'b1' || id === 'b2' || id === 'b3') {
    return id;
  }
  return DEFAULT_USCF_ICON_PAIR;
}

export function normalizeIconMode(mode?: string): UscfIconMode {
  if (mode === 'light' || mode === 'dark' || mode === 'system') {
    return mode;
  }
  return DEFAULT_USCF_ICON_MODE;
}

export function findIconPairMeta(id?: string): UscfIconPairMeta {
  const safe = normalizeIconPairId(id);
  for (let i = 0; i < USCF_ICON_PAIRS.length; i++) {
    if (USCF_ICON_PAIRS[i].id === safe) {
      return USCF_ICON_PAIRS[i];
    }
  }
  return USCF_ICON_PAIRS[0];
}

export function resolveEffectiveIconDark(mode: UscfIconMode, deviceIsDark: boolean): boolean {
  if (mode === 'dark') {
    return true;
  }
  if (mode === 'light') {
    return false;
  }
  return deviceIsDark;
}

export function resolveTargetAlternateIconName(
  pairId: string | undefined,
  mode: UscfIconMode,
  deviceIsDark: boolean
): string {
  const pair = findIconPairMeta(pairId);
  const useDark = resolveEffectiveIconDark(mode, deviceIsDark);
  return useDark ? pair.darkIconName : pair.lightIconName;
}
