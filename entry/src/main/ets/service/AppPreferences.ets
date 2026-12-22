import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  DEFAULT_USCF_ICON_MODE,
  DEFAULT_USCF_ICON_PAIR,
  normalizeIconMode,
  normalizeIconPairId,
  UscfIconMode,
  UscfIconPairId
} from '../core/AppIconPolicy';
import {
  parseTopicFloorMap,
  serializeTopicFloorMap,
  TopicFloorEntry,
  upsertTopicFloor
} from '../core/TopicProgressStore';

const PREFS_NAME: string = 'uscf_harmony_prefs';
const KEY_SEARCH_HISTORY: string = 'search_history_v1';
const KEY_FONT_SCALE: string = 'font_scale_v1';
const KEY_ACCENT_COLOR: string = 'accent_color_v1';
const KEY_THEME_MODE: string = 'theme_mode_v1';
const KEY_GLASS_STYLE: string = 'glass_style_v1';
const KEY_TAB_HEIGHT: string = 'tab_height_v1';
const KEY_SHOW_TAB_LABELS: string = 'show_tab_labels_v1';
const KEY_TOPIC_FLOORS: string = 'topic_read_floors_v1';
const KEY_FEED_DENSITY: string = 'feed_density_v1';
const KEY_DEFAULT_HOME_MODE: string = 'default_home_mode_v1';
const KEY_REMEMBER_FLOOR: string = 'remember_floor_v1';
const KEY_UPLOAD_QUALITY: string = 'upload_quality_v1';
const KEY_APP_ICON_PAIR: string = 'app_icon_pair_v1';
const KEY_APP_ICON_MODE: string = 'app_icon_mode_v1';
const KEY_SPLIT_LIST_WIDTH: string = 'split_list_width_v1';
const MAX_HISTORY: number = 15;

export type ThemeModeType = 'system' | 'light' | 'dark';
export type FeedDensityType = 'compact' | 'standard' | 'comfortable';
export type DefaultHomeModeType = 'categories' | 'latest';
export type UploadQualityType = 'high' | 'standard' | 'saver';

export const STORAGE_ACCENT_COLOR: string = 'uscfAccentColor';
export const STORAGE_ACCENT_FG: string = 'uscfAccentFg';
export const STORAGE_THEME_MODE: string = 'uscfThemeMode';
export const STORAGE_GLASS_STYLE: string = 'uscfGlassStyle';
export const STORAGE_TAB_HEIGHT: string = 'uscfTabHeight';
export const STORAGE_SHOW_TAB_LABELS: string = 'uscfShowTabLabels';
export const STORAGE_FLOOR_REVISION: string = 'uscfFloorRevision';
export const STORAGE_FEED_DENSITY: string = 'uscfFeedDensity';
export const STORAGE_DEFAULT_HOME_MODE: string = 'uscfDefaultHomeMode';
export const STORAGE_REMEMBER_FLOOR: string = 'uscfRememberFloor';
export const STORAGE_UPLOAD_QUALITY: string = 'uscfUploadQuality';
export const STORAGE_APP_ICON_PAIR: string = 'uscfAppIconPair';
export const STORAGE_APP_ICON_MODE: string = 'uscfAppIconMode';
export const STORAGE_SPLIT_LIST_WIDTH: string = 'uscfSplitListWidth';

export interface AccentChoice {
  name: string;
  hex: string;
}

export const ACCENT_PALETTE: AccentChoice[] = [
  { name: '钴蓝', hex: '#1D4ED8' },
  { name: '天青', hex: '#0284C7' },
  { name: '黛青', hex: '#0F766E' },
  { name: '翡翠', hex: '#059669' },
  { name: '琥珀', hex: '#D97706' },
  { name: '珊瑚', hex: '#EA580C' },
  { name: '绯红', hex: '#E11D48' },
  { name: '靛紫', hex: '#7C3AED' },
  { name: '宝蓝', hex: '#4F46E5' },
  { name: '石墨', hex: '#334155' }
];

export const DEFAULT_ACCENT_HEX: string = '#1D4ED8';
export const DEFAULT_GLASS_STYLE_INDEX: number = 1; // THIN
export const DEFAULT_TAB_BAR_HEIGHT: number = 56;
export const TAB_HEIGHT_PRESETS: number[] = [44, 48, 56, 64];

export function accentForeground(hex: string): string {
  const clean = hex.trim().replace('#', '');
  if (!/^[0-9a-fA-F]{6}$/.test(clean)) {
    return '#FFFFFF';
  }
  const r = parseInt(clean.substring(0, 2), 16) / 255;
  const g = parseInt(clean.substring(2, 4), 16) / 255;
  const b = parseInt(clean.substring(4, 6), 16) / 255;
  const lin = (c: number): number => c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  const lum = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  const contrastWhite = 1.05 / (lum + 0.05);
  return contrastWhite >= 3.5 ? '#FFFFFF' : '#111418';
}

type ThemeModeHook = (mode: ThemeModeType) => void;

export class AppPreferences {
  private static store: preferences.Preferences | undefined = undefined;
  private static cachedHistory: string[] = [];
  private static cachedFontScale: number = 1.0;
  private static cachedAccent: string = DEFAULT_ACCENT_HEX;
  private static cachedThemeMode: ThemeModeType = 'system';
  private static cachedGlassStyle: number = DEFAULT_GLASS_STYLE_INDEX;
  private static cachedTabHeight: number = DEFAULT_TAB_BAR_HEIGHT;
  private static cachedShowTabLabels: boolean = true;
  private static cachedFeedDensity: FeedDensityType = 'compact';
  private static cachedDefaultHomeMode: DefaultHomeModeType = 'categories';
  private static cachedRememberFloor: boolean = true;
  private static cachedUploadQuality: UploadQualityType = 'high';
  private static cachedAppIconPair: UscfIconPairId = DEFAULT_USCF_ICON_PAIR;
  private static cachedAppIconMode: UscfIconMode = DEFAULT_USCF_ICON_MODE;
  private static cachedSplitListWidth: number = 0;
  private static topicFloorMap: Map<number, TopicFloorEntry> = new Map<number, TopicFloorEntry>();
  private static floorRevision: number = 0;
  private static themeModeHook: ThemeModeHook | undefined = undefined;

  public static registerThemeModeHook(hook: ThemeModeHook): void {
    AppPreferences.themeModeHook = hook;
  }

  public static init(context: common.UIAbilityContext): void {
    try {
      const store = preferences.getPreferencesSync(context, { name: PREFS_NAME });
      AppPreferences.store = store;

      const rawHistory = store.getSync(KEY_SEARCH_HISTORY, '[]') as string;
      try {
        const parsed = JSON.parse(rawHistory) as Object;
        if (Array.isArray(parsed)) {
          const out: string[] = [];
          for (let i = 0; i < parsed.length; i++) {
            if (typeof parsed[i] === 'string') {
              out.push(parsed[i] as string);
            }
          }
          AppPreferences.cachedHistory = out;
        }
      } catch (_) {
        AppPreferences.cachedHistory = [];
      }

      const scaleVal = store.getSync(KEY_FONT_SCALE, 1.0) as number;
      if (typeof scaleVal === 'number' && scaleVal >= 0.85 && scaleVal <= 1.35) {
        AppPreferences.cachedFontScale = scaleVal;
      }

      const accentVal = store.getSync(KEY_ACCENT_COLOR, DEFAULT_ACCENT_HEX) as string;
      if (typeof accentVal === 'string' && /^#[0-9a-fA-F]{6}$/.test(accentVal)) {
        AppPreferences.cachedAccent = accentVal;
      }

      const modeVal = store.getSync(KEY_THEME_MODE, 'system') as string;
      if (modeVal === 'light' || modeVal === 'dark' || modeVal === 'system') {
        AppPreferences.cachedThemeMode = modeVal;
      }

      const glassVal = store.getSync(KEY_GLASS_STYLE, DEFAULT_GLASS_STYLE_INDEX) as number;
      if (typeof glassVal === 'number' && glassVal >= 0 && glassVal <= 3) {
        AppPreferences.cachedGlassStyle = Math.floor(glassVal);
      }

      const tabH = store.getSync(KEY_TAB_HEIGHT, DEFAULT_TAB_BAR_HEIGHT) as number;
      if (typeof tabH === 'number' && TAB_HEIGHT_PRESETS.indexOf(tabH) >= 0) {
        AppPreferences.cachedTabHeight = tabH;
      }

      const showLabels = store.getSync(KEY_SHOW_TAB_LABELS, true) as boolean;
      if (typeof showLabels === 'boolean') {
        AppPreferences.cachedShowTabLabels = showLabels;
      }

      const densityVal = store.getSync(KEY_FEED_DENSITY, 'compact') as string;
      if (densityVal === 'compact' || densityVal === 'standard' || densityVal === 'comfortable') {
        AppPreferences.cachedFeedDensity = densityVal;
      }

      const homeModeVal = store.getSync(KEY_DEFAULT_HOME_MODE, 'categories') as string;
      if (homeModeVal === 'categories' || homeModeVal === 'latest') {
        AppPreferences.cachedDefaultHomeMode = homeModeVal;
      }

      const remFloor = store.getSync(KEY_REMEMBER_FLOOR, true) as boolean;
      if (typeof remFloor === 'boolean') {
        AppPreferences.cachedRememberFloor = remFloor;
      }

      const upQuality = store.getSync(KEY_UPLOAD_QUALITY, 'high') as string;
      if (upQuality === 'high' || upQuality === 'standard' || upQuality === 'saver') {
        AppPreferences.cachedUploadQuality = upQuality;
      }

      const iconPairVal = store.getSync(KEY_APP_ICON_PAIR, DEFAULT_USCF_ICON_PAIR) as string;
      AppPreferences.cachedAppIconPair = normalizeIconPairId(iconPairVal);

      const iconModeVal = store.getSync(KEY_APP_ICON_MODE, DEFAULT_USCF_ICON_MODE) as string;
      AppPreferences.cachedAppIconMode = normalizeIconMode(iconModeVal);

      const splitW = store.getSync(KEY_SPLIT_LIST_WIDTH, 0) as number;
      if (typeof splitW === 'number' && !isNaN(splitW) && splitW >= 0 && splitW <= 640) {
        AppPreferences.cachedSplitListWidth = Math.round(splitW);
      }

      const rawFloors = store.getSync(KEY_TOPIC_FLOORS, '[]') as string;
      AppPreferences.topicFloorMap = parseTopicFloorMap(rawFloors);
    } catch (_) {
      AppPreferences.store = undefined;
    }

    AppStorage.setOrCreate<string>(STORAGE_ACCENT_COLOR, AppPreferences.cachedAccent);
    AppStorage.setOrCreate<string>(STORAGE_ACCENT_FG, accentForeground(AppPreferences.cachedAccent));
    AppStorage.setOrCreate<string>(STORAGE_THEME_MODE, AppPreferences.cachedThemeMode);
    AppStorage.setOrCreate<number>(STORAGE_GLASS_STYLE, AppPreferences.cachedGlassStyle);
    AppStorage.setOrCreate<number>(STORAGE_TAB_HEIGHT, AppPreferences.cachedTabHeight);
    AppStorage.setOrCreate<boolean>(STORAGE_SHOW_TAB_LABELS, AppPreferences.cachedShowTabLabels);
    AppStorage.setOrCreate<number>(STORAGE_FLOOR_REVISION, AppPreferences.floorRevision);
    AppStorage.setOrCreate<string>(STORAGE_FEED_DENSITY, AppPreferences.cachedFeedDensity);
    AppStorage.setOrCreate<string>(STORAGE_DEFAULT_HOME_MODE, AppPreferences.cachedDefaultHomeMode);
    AppStorage.setOrCreate<boolean>(STORAGE_REMEMBER_FLOOR, AppPreferences.cachedRememberFloor);
    AppStorage.setOrCreate<string>(STORAGE_UPLOAD_QUALITY, AppPreferences.cachedUploadQuality);
    AppStorage.setOrCreate<string>(STORAGE_APP_ICON_PAIR, AppPreferences.cachedAppIconPair);
    AppStorage.setOrCreate<string>(STORAGE_APP_ICON_MODE, AppPreferences.cachedAppIconMode);
    AppStorage.setOrCreate<number>(STORAGE_SPLIT_LIST_WIDTH, AppPreferences.cachedSplitListWidth);
  }

  public static getSearchHistory(): string[] {
    return AppPreferences.cachedHistory.slice();
  }

  public static getSearchHistoryCount(): number {
    return AppPreferences.cachedHistory.length;
  }

  public static addSearchHistory(query: string): string[] {
    const clean = query.trim();
    if (clean.length === 0) {
      return AppPreferences.getSearchHistory();
    }
    const next: string[] = [clean];
    for (let i = 0; i < AppPreferences.cachedHistory.length; i++) {
      if (AppPreferences.cachedHistory[i] !== clean && next.length < MAX_HISTORY) {
        next.push(AppPreferences.cachedHistory[i]);
      }
    }
    AppPreferences.cachedHistory = next;
    AppPreferences.flushValue(KEY_SEARCH_HISTORY, JSON.stringify(next));
    return next.slice();
  }

  public static clearSearchHistory(): void {
    AppPreferences.cachedHistory = [];
    AppPreferences.flushValue(KEY_SEARCH_HISTORY, '[]');
  }

  public static getFontScale(): number {
    return AppPreferences.cachedFontScale;
  }

  public static setFontScale(scale: number): void {
    const clamped = Math.max(0.85, Math.min(1.35, scale));
    AppPreferences.cachedFontScale = clamped;
    AppPreferences.flushValue(KEY_FONT_SCALE, clamped);
  }

  public static getAccentColor(): string {
    return AppPreferences.cachedAccent;
  }

  public static setAccentColor(hex: string): void {
    if (!/^#[0-9a-fA-F]{6}$/.test(hex)) {
      return;
    }
    AppPreferences.cachedAccent = hex;
    AppStorage.setOrCreate<string>(STORAGE_ACCENT_COLOR, hex);
    AppStorage.setOrCreate<string>(STORAGE_ACCENT_FG, accentForeground(hex));
    AppPreferences.flushValue(KEY_ACCENT_COLOR, hex);
  }

  public static getThemeMode(): ThemeModeType {
    return AppPreferences.cachedThemeMode;
  }

  public static setThemeMode(mode: ThemeModeType): void {
    AppPreferences.cachedThemeMode = mode;
    AppStorage.setOrCreate<string>(STORAGE_THEME_MODE, mode);
    AppPreferences.flushValue(KEY_THEME_MODE, mode);
    if (AppPreferences.themeModeHook) {
      AppPreferences.themeModeHook(mode);
    }
  }

  public static getGlassStyleIndex(): number {
    return AppPreferences.cachedGlassStyle;
  }

  public static setGlassStyleIndex(idx: number): void {
    const clamped = Math.max(0, Math.min(3, Math.floor(idx)));
    AppPreferences.cachedGlassStyle = clamped;
    AppStorage.setOrCreate<number>(STORAGE_GLASS_STYLE, clamped);
    AppPreferences.flushValue(KEY_GLASS_STYLE, clamped);
  }

  public static getTabBarHeight(): number {
    return AppPreferences.cachedTabHeight;
  }

  public static setTabBarHeight(height: number): void {
    const next = TAB_HEIGHT_PRESETS.indexOf(height) >= 0 ? height : DEFAULT_TAB_BAR_HEIGHT;
    AppPreferences.cachedTabHeight = next;
    AppStorage.setOrCreate<number>(STORAGE_TAB_HEIGHT, next);
    AppPreferences.flushValue(KEY_TAB_HEIGHT, next);
  }

  public static getShowTabLabels(): boolean {
    return AppPreferences.cachedShowTabLabels;
  }

  public static setShowTabLabels(show: boolean): void {
    AppPreferences.cachedShowTabLabels = show;
    AppStorage.setOrCreate<boolean>(STORAGE_SHOW_TAB_LABELS, show);
    AppPreferences.flushValue(KEY_SHOW_TAB_LABELS, show);
  }

  public static getFeedDensity(): FeedDensityType {
    return AppPreferences.cachedFeedDensity;
  }

  public static setFeedDensity(density: FeedDensityType): void {
    AppPreferences.cachedFeedDensity = density;
    AppStorage.setOrCreate<string>(STORAGE_FEED_DENSITY, density);
    AppPreferences.flushValue(KEY_FEED_DENSITY, density);
  }

  public static getDefaultHomeMode(): DefaultHomeModeType {
    return AppPreferences.cachedDefaultHomeMode;
  }

  public static setDefaultHomeMode(mode: DefaultHomeModeType): void {
    AppPreferences.cachedDefaultHomeMode = mode;
    AppStorage.setOrCreate<string>(STORAGE_DEFAULT_HOME_MODE, mode);
    AppPreferences.flushValue(KEY_DEFAULT_HOME_MODE, mode);
  }

  public static getRememberFloor(): boolean {
    return AppPreferences.cachedRememberFloor;
  }

  public static setRememberFloor(enabled: boolean): void {
    AppPreferences.cachedRememberFloor = enabled;
    AppStorage.setOrCreate<boolean>(STORAGE_REMEMBER_FLOOR, enabled);
    AppPreferences.flushValue(KEY_REMEMBER_FLOOR, enabled);
  }

  public static getUploadQuality(): UploadQualityType {
    return AppPreferences.cachedUploadQuality;
  }

  public static setUploadQuality(quality: UploadQualityType): void {
    AppPreferences.cachedUploadQuality = quality;
    AppStorage.setOrCreate<string>(STORAGE_UPLOAD_QUALITY, quality);
    AppPreferences.flushValue(KEY_UPLOAD_QUALITY, quality);
  }

  public static getAppIconPair(): UscfIconPairId {
    return AppPreferences.cachedAppIconPair;
  }

  public static setAppIconPair(pairId: UscfIconPairId): void {
    const safe = normalizeIconPairId(pairId);
    AppPreferences.cachedAppIconPair = safe;
    AppStorage.setOrCreate<string>(STORAGE_APP_ICON_PAIR, safe);
    AppPreferences.flushValue(KEY_APP_ICON_PAIR, safe);
  }

  public static getAppIconMode(): UscfIconMode {
    return AppPreferences.cachedAppIconMode;
  }

  public static setAppIconMode(mode: UscfIconMode): void {
    const safe = normalizeIconMode(mode);
    AppPreferences.cachedAppIconMode = safe;
    AppStorage.setOrCreate<string>(STORAGE_APP_ICON_MODE, safe);
    AppPreferences.flushValue(KEY_APP_ICON_MODE, safe);
  }

  public static getSplitListWidth(): number {
    return AppPreferences.cachedSplitListWidth;
  }

  public static setSplitListWidth(widthVp: number): void {
    const clean = isNaN(widthVp) || widthVp <= 0 ? 0 : Math.max(160, Math.min(640, Math.round(widthVp)));
    AppPreferences.cachedSplitListWidth = clean;
    AppStorage.setOrCreate<number>(STORAGE_SPLIT_LIST_WIDTH, clean);
    AppPreferences.flushValue(KEY_SPLIT_LIST_WIDTH, clean);
  }

  public static getTrackedTopicCount(): number {
    return AppPreferences.topicFloorMap.size;
  }

  public static getTopicReadFloor(topicId: number): number {
    if (!AppPreferences.cachedRememberFloor) {
      return 0;
    }
    const entry = AppPreferences.topicFloorMap.get(Math.floor(topicId));
    return entry ? entry.floor : 0;
  }

  public static saveTopicReadFloor(topicId: number, floor: number): void {
    if (!AppPreferences.cachedRememberFloor) {
      return;
    }
    const changed = upsertTopicFloor(AppPreferences.topicFloorMap, topicId, floor);
    if (!changed) {
      return;
    }
    AppPreferences.floorRevision++;
    AppStorage.setOrCreate<number>(STORAGE_FLOOR_REVISION, AppPreferences.floorRevision);
    AppPreferences.flushValue(KEY_TOPIC_FLOORS, serializeTopicFloorMap(AppPreferences.topicFloorMap));
  }

  public static clearTopicFloors(): void {
    AppPreferences.topicFloorMap.clear();
    AppPreferences.floorRevision++;
    AppStorage.setOrCreate<number>(STORAGE_FLOOR_REVISION, AppPreferences.floorRevision);
    AppPreferences.flushValue(KEY_TOPIC_FLOORS, '[]');
  }

  private static flushValue(key: string, value: preferences.ValueType): void {
    if (!AppPreferences.store) {
      return;
    }
    try {
      AppPreferences.store.putSync(key, value);
      AppPreferences.store.flush().catch(() => {});
    } catch (_) {
      // Ignore
    }
  }
}
