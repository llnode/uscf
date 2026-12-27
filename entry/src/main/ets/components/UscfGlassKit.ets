import { CircleShape, uiMaterial } from '@kit.ArkUI';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  DEFAULT_TAB_BAR_HEIGHT,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE,
  STORAGE_SHOW_TAB_LABELS,
  STORAGE_TAB_HEIGHT
} from '../service/AppPreferences';

const IMMERSIVE_STYLE_TABLE: uiMaterial.ImmersiveStyle[] = [
  uiMaterial.ImmersiveStyle.ULTRA_THIN,
  uiMaterial.ImmersiveStyle.THIN,
  uiMaterial.ImmersiveStyle.REGULAR,
  uiMaterial.ImmersiveStyle.THICK
];

// Always default-enabled on HarmonyOS; never gate on sdkApiVersion or isImmersiveMaterialSupported(),
// which can falsely return false on supported HarmonyOS 6/7 devices. Only genuine runtime exceptions
// thrown by ImmersiveMaterial construction/application trigger a local per-control fallback.
export const HAS_SYSTEM_GLASS: boolean = true;

let cachedDeviceGlassSupported: boolean | undefined = undefined;

export function isSystemGlassSupported(): boolean {
  if (!HAS_SYSTEM_GLASS) {
    return false;
  }
  if (cachedDeviceGlassSupported !== undefined) {
    return cachedDeviceGlassSupported;
  }
  try {
    const supported = uiMaterial.isImmersiveMaterialSupported();
    if (supported === false) {
      try {
        const info = uiMaterial.getMaterialInfo();
        const level = uiMaterial.getGlobalMaterialLevel();
        if (info !== undefined || level !== undefined) {
          cachedDeviceGlassSupported = false;
          return false;
        }
      } catch (_) {
        return true;
      }
      return false;
    }
    try {
      const info = uiMaterial.getMaterialInfo();
      if (info && info.state === uiMaterial.MaterialState.DISABLE) {
        cachedDeviceGlassSupported = false;
        return false;
      }
    } catch (_) {}
    try {
      const level = uiMaterial.getGlobalMaterialLevel();
      if (level === uiMaterial.MaterialLevel.SMOOTH) {
        cachedDeviceGlassSupported = false;
        return false;
      }
    } catch (_) {}
    if (supported === true) {
      cachedDeviceGlassSupported = true;
      return true;
    }
  } catch (_) {
    try {
      if (typeof uiMaterial.ImmersiveMaterial !== 'function') {
        cachedDeviceGlassSupported = false;
        return false;
      }
    } catch (__) {
      cachedDeviceGlassSupported = false;
      return false;
    }
    return true;
  }
  return true;
}

export function resolveImmersiveStyle(styleIndex: number): uiMaterial.ImmersiveStyle {
  const idx = Math.max(0, Math.min(IMMERSIVE_STYLE_TABLE.length - 1, Math.floor(styleIndex)));
  return IMMERSIVE_STYLE_TABLE[idx];
}

const CACHED_HEADER_MATERIALS: Map<number, uiMaterial.ImmersiveMaterial> = new Map<number, uiMaterial.ImmersiveMaterial>();
const CACHED_TINTED_MATERIALS: Map<string, uiMaterial.ImmersiveMaterial> = new Map<string, uiMaterial.ImmersiveMaterial>();
const CACHED_HEADER_MODIFIERS: Map<number, SystemGlassModifier> = new Map<number, SystemGlassModifier>();
let cachedOverlayMaterial: uiMaterial.ImmersiveMaterial | undefined = undefined;
let cachedMenuMaterial: uiMaterial.ImmersiveMaterial | undefined = undefined;
let cachedDarkOverlayModifier: SystemGlassModifier | undefined = undefined;

// HarmonyOS 7 Liquid Glass material (cached singletons prevent GPU shader re-allocation & device heating).
export function createHeaderGlassMaterial(styleIndex: number): uiMaterial.ImmersiveMaterial | undefined {
  if (!isSystemGlassSupported()) {
    return undefined;
  }
  const key = Math.max(0, Math.min(IMMERSIVE_STYLE_TABLE.length - 1, Math.floor(styleIndex)));
  const hit = CACHED_HEADER_MATERIALS.get(key);
  if (hit) {
    return hit;
  }
  try {
    const mat = new uiMaterial.ImmersiveMaterial({
      style: resolveImmersiveStyle(key),
      materialColor: Color.Transparent,
      colorInvert: false,
      applyShadow: false,
      interactive: false
    });
    CACHED_HEADER_MATERIALS.set(key, mat);
    return mat;
  } catch (_) {
    // Local fallback only; never globally disable Tabs.barFloatingStyle or other glass controls.
    return undefined;
  }
}

export function createOverlayGlassMaterial(): uiMaterial.ImmersiveMaterial | undefined {
  if (!isSystemGlassSupported()) {
    return undefined;
  }
  if (!cachedOverlayMaterial) {
    try {
      cachedOverlayMaterial = new uiMaterial.ImmersiveMaterial({
        style: uiMaterial.ImmersiveStyle.ULTRA_THIN,
        materialColor: Color.Transparent,
        colorInvert: false,
        applyShadow: false,
        interactive: false
      });
    } catch (_) {
      return undefined;
    }
  }
  return cachedOverlayMaterial;
}

export function createMenuGlassMaterial(): uiMaterial.ImmersiveMaterial | undefined {
  if (!isSystemGlassSupported()) {
    return undefined;
  }
  if (!cachedMenuMaterial) {
    try {
      cachedMenuMaterial = new uiMaterial.ImmersiveMaterial({
        style: uiMaterial.ImmersiveStyle.REGULAR,
        materialColor: Color.Transparent,
        colorInvert: false,
        applyShadow: false,
        interactive: false
      });
    } catch (_) {
      return undefined;
    }
  }
  return cachedMenuMaterial;
}

export function menuGlassOptions(): ContextMenuOptions | undefined {
  const mat = createMenuGlassMaterial();
  return mat ? { systemMaterial: mat } : undefined;
}

function createTintedGlassMaterial(
  style: uiMaterial.ImmersiveStyle,
  tintColor: ResourceColor
): uiMaterial.ImmersiveMaterial | undefined {
  if (!isSystemGlassSupported()) {
    return undefined;
  }
  const cacheKey = `${style}_${String(tintColor)}`;
  const hit = CACHED_TINTED_MATERIALS.get(cacheKey);
  if (hit) {
    return hit;
  }
  try {
    const mat = new uiMaterial.ImmersiveMaterial({
      style: style,
      materialColor: tintColor,
      colorInvert: false,
      applyShadow: false,
      interactive: false
    });
    CACHED_TINTED_MATERIALS.set(cacheKey, mat);
    return mat;
  } catch (_) {
    return undefined;
  }
}

// Use ONLY inside Navigation().title(...) or Tabs.barFloatingStyle / bindMenu / bindPopup scopes!
export class SystemGlassModifier implements AttributeModifier<CommonAttribute> {
  private materialGetter?: () => uiMaterial.ImmersiveMaterial | undefined;
  private rimColor: ResourceColor;
  private fallbackColor: ResourceColor;

  constructor(
    materialGetter?: () => uiMaterial.ImmersiveMaterial | undefined,
    rimColor: ResourceColor = $r('app.color.glass_border'),
    fallbackColor: ResourceColor = $r('app.color.glass_fallback')
  ) {
    this.materialGetter = materialGetter;
    this.rimColor = rimColor;
    this.fallbackColor = fallbackColor;
  }

  applyNormalAttribute(instance: CommonAttribute): void {
    let applied = false;
    if (this.materialGetter) {
      try {
        const mat = this.materialGetter();
        if (mat) {
          instance.systemMaterial(mat);
          applied = true;
        }
      } catch (_) {
        // Local fallback only; never globally disable Tabs.barFloatingStyle or other glass controls.
      }
    }
    if (!applied) {
      instance.backgroundColor(this.fallbackColor);
    }
    instance.border({ width: 0.75, color: this.rimColor });
  }
}

export function headerGlassModifier(styleIndex: number = DEFAULT_GLASS_STYLE_INDEX): SystemGlassModifier {
  const key = Math.max(0, Math.min(IMMERSIVE_STYLE_TABLE.length - 1, Math.floor(styleIndex)));
  const hit = CACHED_HEADER_MODIFIERS.get(key);
  if (hit) {
    return hit;
  }
  const mod = new SystemGlassModifier(
    () => createHeaderGlassMaterial(key),
    $r('app.color.glass_border'),
    $r('app.color.glass_fallback')
  );
  CACHED_HEADER_MODIFIERS.set(key, mod);
  return mod;
}

export function darkOverlayGlassModifier(): SystemGlassModifier {
  if (!cachedDarkOverlayModifier) {
    cachedDarkOverlayModifier = new SystemGlassModifier(
      () => createOverlayGlassMaterial(),
      '#2EFFFFFF',
      '#8014171A'
    );
  }
  return cachedDarkOverlayModifier;
}

// Reusable Liquid Glass capsule backdrop backed by single-tab Tabs.barFloatingStyle (valid scope anywhere in tree).
@Component
export struct LiquidGlassBackdrop {
  @Prop widthVp: number = 40;
  @Prop heightVp: number = 40;
  @Prop darkOverlay: boolean = false;
  @Prop tintColor: ResourceColor = Color.Transparent;
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;

  @Builder
  private materialAnchor() {
    Row() {}.height(1).accessibilityLevel('no-hide-descendants')
  }

  private buildMaterial(): uiMaterial.ImmersiveMaterial | undefined {
    if (!isSystemGlassSupported()) {
      return undefined;
    }
    if (this.darkOverlay && this.tintColor === Color.Transparent) {
      return createOverlayGlassMaterial();
    }
    if (this.tintColor === Color.Transparent) {
      return createHeaderGlassMaterial(this.glassStyleIndex);
    }
    const style = this.darkOverlay ? uiMaterial.ImmersiveStyle.ULTRA_THIN : resolveImmersiveStyle(this.glassStyleIndex);
    return createTintedGlassMaterial(style, this.tintColor);
  }

  private hasMaterial(): boolean {
    return this.buildMaterial() !== undefined;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.hasMaterial()) {
        Tabs({ barPosition: BarPosition.End }) {
          TabContent() {
            Column() {}.backgroundColor(Color.Transparent)
          }
          .backgroundColor(Color.Transparent)
          .tabBar(this.materialAnchor)
        }
        .width(this.widthVp)
        .height(this.heightVp)
        .barHeight(this.heightVp)
        .barMode(BarMode.Fixed)
        .barOverlap(true)
        .scrollable(false)
        .fadingEdge(false)
        .backgroundColor(Color.Transparent)
        .barBackgroundColor(Color.Transparent)
        .barFloatingStyle({
          barWidth: {
            smallBarWidth: this.widthVp,
            mediumBarWidth: this.widthVp,
            largeBarWidth: this.widthVp
          },
          barSideMargin: 0,
          barBottomMargin: 0,
          maskHeight: 0,
          maskColor: Color.Transparent,
          systemMaterial: this.buildMaterial(),
          adaptToHandedness: false
        })
        .clip(false)
        .onContentWillChange(() => false)
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no-hide-descendants')
      } else {
        Row()
          .width(this.widthVp)
          .height(this.heightVp)
          .borderRadius(this.heightVp / 2)
          .backgroundColor(this.darkOverlay ? '#8014171A' : $r('app.color.glass_fallback'))
          .hitTestBehavior(HitTestMode.None)
      }

      // Crisp 0.75vp adaptive hairline rim over solid white/black surfaces
      Row()
        .width(this.widthVp)
        .height(this.heightVp)
        .borderRadius(this.heightVp / 2)
        .border({ width: 0.75, color: this.darkOverlay ? '#2EFFFFFF' : $r('app.color.glass_border') })
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no-hide-descendants')
    }
    .width(this.widthVp)
    .height(this.heightVp)
    .hitTestBehavior(HitTestMode.None)
  }
}

// Single Liquid Glass Button (circle or capsule) usable anywhere in ArkUI without scope warnings.
@Component
export struct LiquidGlassButton {
  @Prop label: string = '';
  @Prop buttonHeight: number = 40;
  @Prop fixedWidth: number = 0;
  @Prop fontSize: number = 14;
  @Prop iconSize: number = 18;
  @Prop filled: boolean = false;
  @Prop darkOverlay: boolean = false;
  @Prop enabledState: boolean = true;
  @Prop busy: boolean = false;
  symbol: Resource | null = null;
  onTap: () => void = () => {};

  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @State private measuredWidth: number = 40;

  aboutToAppear(): void {
    this.measuredWidth = this.fixedWidth > 0 ? this.fixedWidth : this.buttonHeight;
  }

  private resolvedBackdropWidth(): number {
    return this.fixedWidth > 0 ? this.fixedWidth : Math.max(this.buttonHeight, this.measuredWidth);
  }

  private resolvedFg(): ResourceColor {
    if (this.darkOverlay) {
      return '#FFFFFF';
    }
    return this.filled ? this.accentFg : $r('app.color.glass_ink');
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      LiquidGlassBackdrop({
        widthVp: this.resolvedBackdropWidth(),
        heightVp: this.buttonHeight,
        darkOverlay: this.darkOverlay,
        tintColor: this.filled ? this.accentColor : Color.Transparent
      })

      Button({ type: ButtonType.Capsule }) {
        Row({ space: 6 }) {
          if (this.busy) {
            LoadingProgress()
              .width(this.iconSize)
              .height(this.iconSize)
              .color(this.resolvedFg())
          } else if (this.symbol !== null) {
            SymbolGlyph(this.symbol)
              .fontSize(this.iconSize)
              .fontColor([this.resolvedFg()])
          }
          if (this.label.length > 0) {
            Text(this.label)
              .fontSize(this.fontSize)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.resolvedFg())
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .justifyContent(FlexAlign.Center)
      }
      .height(this.buttonHeight)
      .width(this.fixedWidth > 0 ? this.fixedWidth : 'auto')
      .constraintSize({ minWidth: this.buttonHeight })
      .padding(this.label.length > 0 ? { left: 14, right: 14 } : 0)
      .backgroundColor(Color.Transparent)
      .onAreaChange((_old: Area, area: Area) => {
        const w = Number(area.width);
        if (this.fixedWidth <= 0 && !isNaN(w) && w > 0 && Math.abs(w - this.measuredWidth) > 0.5) {
          this.measuredWidth = w;
        }
      })
      .onClick(() => {
        if (this.enabledState && !this.busy) {
          this.onTap();
        }
      })
    }
    .height(this.buttonHeight)
    .opacity(this.enabledState ? 1 : 0.45)
  }
}

// Floating Circular Liquid Glass Compose FAB (Qwitter pattern).
@Component
export struct LiquidGlassFab {
  @Prop diameter: number = 52;
  onTap: () => void = () => {};

  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;

  @Builder
  private materialAnchor() {
    Row() {}.height(1).accessibilityLevel('no-hide-descendants')
  }

  private fabMaterial(): uiMaterial.ImmersiveMaterial | undefined {
    return createHeaderGlassMaterial(this.glassStyleIndex);
  }

  private hasFabMaterial(): boolean {
    return this.fabMaterial() !== undefined;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.hasFabMaterial()) {
        Tabs({ barPosition: BarPosition.End }) {
          TabContent() {}.backgroundColor(Color.Transparent).tabBar(this.materialAnchor)
        }
        .width(this.diameter)
        .height(this.diameter)
        .barHeight(this.diameter)
        .barMode(BarMode.Fixed)
        .barOverlap(true)
        .scrollable(false)
        .fadingEdge(false)
        .backgroundColor(Color.Transparent)
        .barBackgroundColor(Color.Transparent)
        .barFloatingStyle({
          barWidth: {
            smallBarWidth: this.diameter,
            mediumBarWidth: this.diameter,
            largeBarWidth: this.diameter
          },
          barSideMargin: 0,
          barBottomMargin: 0,
          maskHeight: 0,
          maskColor: Color.Transparent,
          systemMaterial: this.fabMaterial(),
          adaptToHandedness: false
        })
        .onContentWillChange(() => false)
        .onTabBarClick(() => {
          this.onTap();
        })
      } else {
        Button({ type: ButtonType.Circle })
          .width(this.diameter)
          .height(this.diameter)
          .backgroundColor($r('app.color.glass_fallback'))
          .onClick(() => {
            this.onTap();
          })
      }

      Row()
        .width(this.diameter)
        .height(this.diameter)
        .borderRadius(this.diameter / 2)
        .border({ width: 0.85, color: $r('app.color.glass_border') })
        .hitTestBehavior(HitTestMode.None)

      SymbolGlyph($r('sys.symbol.plus'))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor([this.accentColor])
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.diameter)
    .height(this.diameter)
    .clipShape(new CircleShape({ width: this.diameter, height: this.diameter }))
  }
}

interface FloatingTabItemSpec {
  tabId: number;
  label: string;
  symbol: Resource;
}

const USCF_FLOATING_TABS: FloatingTabItemSpec[] = [
  { tabId: 0, label: '首页', symbol: $r('sys.symbol.house_fill') },
  { tabId: 1, label: '搜索', symbol: $r('sys.symbol.magnifyingglass') },
  { tabId: 3, label: '我的', symbol: $r('sys.symbol.person_fill') },
  { tabId: 4, label: '设置', symbol: $r('sys.symbol.gearshape_fill') }
];

// Native HarmonyOS 7 Floating Liquid Glass Bottom Tab Dock (Qwitter / Qgram Tabs.barFloatingStyle pattern).
@Component
export struct FloatingGlassTabDock {
  @Prop activeIndex: number = 0;
  @Prop bottomInset: number = 16;
  @Prop hasUnreadDot: boolean = false;
  @Prop maxBarWidth: number = 0;
  onSelectTab: (tabId: number) => void = () => {};

  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;
  @StorageProp(STORAGE_SHOW_TAB_LABELS) showLabels: boolean = true;

  private activeSlotPosition(): number {
    for (let i = 0; i < USCF_FLOATING_TABS.length; i++) {
      if (USCF_FLOATING_TABS[i].tabId === this.activeIndex) {
        return i;
      }
    }
    return 0;
  }

  private pillWidth(): number {
    const preferred = this.showLabels ? 296 : 224;
    if (this.maxBarWidth > 0) {
      return Math.max(188, Math.min(preferred, this.maxBarWidth - 20));
    }
    return preferred;
  }

  private outerWidth(): number {
    return this.pillWidth() + 24;
  }

  private bottomGap(): number {
    return 8 + this.bottomInset;
  }

  private dockMaterial(): uiMaterial.ImmersiveMaterial | undefined {
    return createHeaderGlassMaterial(this.glassStyleIndex);
  }

  private hasDockMaterial(): boolean {
    return this.dockMaterial() !== undefined;
  }

  @Builder
  private tabItemView(item: FloatingTabItemSpec) {
    Column({ space: this.showLabels ? 2 : 0 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        SymbolGlyph(item.symbol)
          .fontSize(this.showLabels ? (this.tabHeight <= 48 ? 19 : 21) : 22)
          .fontColor([this.activeIndex === item.tabId ? this.accentColor : $r('app.color.tab_inactive_ink')])
        if (item.tabId === 3 && this.hasUnreadDot) {
          Circle()
            .width(7)
            .height(7)
            .fill($r('app.color.danger'))
        }
      }
      if (this.showLabels) {
        Text(item.label)
          .fontSize(10.5)
          .fontWeight(this.activeIndex === item.tabId ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.activeIndex === item.tabId ? this.accentColor : $r('app.color.tab_inactive_ink'))
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.hasDockMaterial()) {
        Tabs({ barPosition: BarPosition.End, index: this.activeSlotPosition() }) {
          ForEach(USCF_FLOATING_TABS, (item: FloatingTabItemSpec) => {
            TabContent() {}
              .hitTestBehavior(HitTestMode.None)
              .tabBar(this.tabItemView(item))
          }, (item: FloatingTabItemSpec) => `ftab_${item.tabId}_${this.showLabels}_${this.tabHeight}_${this.activeIndex}_${this.accentColor}`)
        }
        .width(this.outerWidth())
        .height(this.tabHeight + this.bottomGap() + 4)
        .scrollable(false)
        .animationMode(AnimationMode.NO_ANIMATION)
        .animationDuration(0)
        .barMode(BarMode.Fixed)
        .barHeight(this.tabHeight)
        .barOverlap(true)
        .barFloatingStyle({
          barWidth: {
            smallBarWidth: this.pillWidth(),
            mediumBarWidth: this.pillWidth(),
            largeBarWidth: this.pillWidth()
          },
          barSideMargin: 12,
          barBottomMargin: this.bottomGap(),
          maskHeight: 0,
          maskColor: Color.Transparent,
          systemMaterial: this.dockMaterial(),
          adaptToHandedness: false
        })
        .backgroundColor(Color.Transparent)
        .hitTestBehavior(HitTestMode.Transparent)
        .onTabBarClick((slotIdx: number) => {
          if (slotIdx >= 0 && slotIdx < USCF_FLOATING_TABS.length) {
            this.onSelectTab(USCF_FLOATING_TABS[slotIdx].tabId);
          }
        })
      } else {
        Row() {
          ForEach(USCF_FLOATING_TABS, (item: FloatingTabItemSpec) => {
            Column() {
              this.tabItemView(item)
            }
            .layoutWeight(1)
            .height(this.tabHeight)
            .onClick(() => {
              this.onSelectTab(item.tabId);
            })
          }, (item: FloatingTabItemSpec) => `ftab_fb_${item.tabId}_${this.showLabels}_${this.tabHeight}_${this.activeIndex}_${this.accentColor}`)
        }
        .width(this.pillWidth())
        .height(this.tabHeight)
        .borderRadius(this.tabHeight / 2)
        .backgroundColor($r('app.color.glass_fallback'))
        .margin({ bottom: this.bottomGap() })
      }

      // Matching 0.75vp adaptive hairline rim tracking exact floating pill geometry
      Row()
        .width(this.pillWidth())
        .height(this.tabHeight)
        .borderRadius(this.tabHeight / 2)
        .border({ width: 0.75, color: $r('app.color.glass_border') })
        .margin({ bottom: this.bottomGap() })
        .hitTestBehavior(HitTestMode.None)
        .accessibilityLevel('no-hide-descendants')
    }
    .width('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
