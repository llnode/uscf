import { common } from '@kit.AbilityKit';
import { AvatarBadge, TrustLevelPill } from '../components/CommonWidgets';
import { headerGlassModifier } from '../components/UscfGlassKit';
import {
  DEFAULT_USCF_ICON_MODE,
  DEFAULT_USCF_ICON_PAIR,
  findIconPairMeta,
  normalizeIconMode,
  resolveEffectiveIconDark,
  USCF_ICON_PAIRS,
  UscfIconMode,
  UscfIconPairId,
  UscfIconPairMeta
} from '../core/AppIconPolicy';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_DEVICE_IS_DARK, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { DiscourseUser, SettingsSectionId, USCF_BASE_URL } from '../model/DiscourseModels';
import { appIconPairResources, appIconResource, applyAppIconSelection } from '../service/AppIconService';
import {
  ACCENT_PALETTE,
  AccentChoice,
  AppPreferences,
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  DEFAULT_TAB_BAR_HEIGHT,
  DefaultHomeModeType,
  FeedDensityType,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_APP_ICON_MODE,
  STORAGE_APP_ICON_PAIR,
  STORAGE_DEFAULT_HOME_MODE,
  STORAGE_FEED_DENSITY,
  STORAGE_FLOOR_REVISION,
  STORAGE_GLASS_STYLE,
  STORAGE_REMEMBER_FLOOR,
  STORAGE_SHOW_TAB_LABELS,
  STORAGE_TAB_HEIGHT,
  STORAGE_THEME_MODE,
  STORAGE_UPLOAD_QUALITY,
  TAB_HEIGHT_PRESETS,
  ThemeModeType,
  UploadQualityType
} from '../service/AppPreferences';
import { EmojiStore } from '../service/EmojiStore';
import { UscfApiService } from '../service/UscfApiService';

const GLASS_STYLE_LABELS: string[] = ['超薄', '轻薄', '标准', '厚重'];

// Qwitter-style grouped Settings Root List (Column 2 on Tablet/PC, main Settings tab on Phone).
// 100% pure local — ZERO qCloud / QID / cloud telemetry.
@Component
export struct SettingsRootView {
  @Prop currentUser: DiscourseUser | undefined = undefined;
  @Prop fontScale: number = 1.0;
  @Prop splitMode: boolean = false;
  @Prop selectedSection: SettingsSectionId = 'appearance';
  @Prop showExpandSidebar: boolean = false;
  @Prop hasBottomDock: boolean = true;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(APP_STORAGE_DEVICE_IS_DARK) deviceIsDark: boolean = false;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_THEME_MODE) themeMode: string = 'system';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;
  @StorageProp(STORAGE_FEED_DENSITY) feedDensity: string = 'compact';
  @StorageProp(STORAGE_DEFAULT_HOME_MODE) defaultHomeMode: string = 'categories';
  @StorageProp(STORAGE_REMEMBER_FLOOR) rememberFloor: boolean = true;
  @StorageProp(STORAGE_UPLOAD_QUALITY) uploadQuality: string = 'high';
  @StorageProp(STORAGE_FLOOR_REVISION) floorRev: number = 0;
  @StorageProp(STORAGE_APP_ICON_PAIR) appIconPair: string = DEFAULT_USCF_ICON_PAIR;
  @StorageProp(STORAGE_APP_ICON_MODE) appIconMode: string = DEFAULT_USCF_ICON_MODE;

  onExpandSidebar: () => void = () => {};
  onSelectSection: (section: SettingsSectionId) => void = () => {};

  @State private filterQuery: string = '';

  private matchesFilter(keywords: string): boolean {
    const q = this.filterQuery.trim().toLowerCase();
    if (q.length === 0) {
      return true;
    }
    return keywords.toLowerCase().indexOf(q) >= 0;
  }

  private themeSummary(): string {
    if (this.themeMode === 'light') {
      return '浅色';
    }
    if (this.themeMode === 'dark') {
      return '深色';
    }
    return '跟随系统';
  }

  private densitySummary(): string {
    if (this.feedDensity === 'comfortable') {
      return '舒适';
    }
    if (this.feedDensity === 'standard') {
      return '标准';
    }
    return '紧凑';
  }

  private fontSummary(): string {
    if (this.fontScale <= 0.92) {
      return '小';
    }
    if (this.fontScale >= 1.2) {
      return '特大';
    }
    if (this.fontScale >= 1.1) {
      return '大';
    }
    return '标准';
  }

  private uploadQualitySummary(): string {
    if (this.uploadQuality === 'saver') {
      return '省流';
    }
    if (this.uploadQuality === 'standard') {
      return '标准';
    }
    return '高清';
  }

  private iconSummary(): string {
    const pair = findIconPairMeta(this.appIconPair);
    return `${pair.code} · ${pair.zhName}`;
  }

  private trackedCountText(): string {
    const _rev = this.floorRev;
    if (_rev < 0) {
      return '0 帖';
    }
    return `${AppPreferences.getTrackedTopicCount()} 帖`;
  }

  @Builder
  private sectionLabel(text: string) {
    Text(text)
      .fontSize(12)
      .fontWeight(FontWeight.Bold)
      .fontColor($r('app.color.text_tertiary'))
      .padding({ left: 10, bottom: 2 })
      .width('100%')
  }

  @Builder
  private settingNavRow(
    symbol: Resource,
    title: string,
    subtitle: string,
    summary: string,
    sectionId: SettingsSectionId
  ) {
    Row({ space: 10 }) {
      Stack({ alignContent: Alignment.Center }) {
        Circle()
          .width(34)
          .height(34)
          .fill(this.splitMode && this.selectedSection === sectionId
            ? this.accentColor
            : $r('app.color.surface_tint'))
        SymbolGlyph(symbol)
          .fontSize(16)
          .fontColor([this.splitMode && this.selectedSection === sectionId
            ? '#FFFFFF'
            : this.accentColor])
      }
      .width(34)
      .height(34)

      Column({ space: 2 }) {
        Row({ space: 6 }) {
          Text(title)
            .fontSize(14.5)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (summary.length > 0) {
            Text(summary)
              .fontSize(11.5)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .flexShrink(0)
          }
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(13)
            .fontColor([$r('app.color.text_tertiary')])
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (subtitle.length > 0) {
          Text(subtitle)
            .fontSize(11.5)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 11, bottom: 11 })
    .backgroundColor(this.splitMode && this.selectedSection === sectionId
      ? $r('app.color.surface_tint')
      : $r('app.color.group_bg'))
    .onClick(() => {
      this.onSelectSection(sectionId);
    })
  }

  @Builder
  private buildFloatingHeader() {
    Row({ space: 8 }) {
      if (this.showExpandSidebar) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.line_3_horizontal'))
            .fontSize(17)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(38)
        .height(38)
        .borderRadius(19)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onExpandSidebar();
        })
      }

      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.gearshape_fill'))
          .fontSize(15)
          .fontColor([this.accentColor])
        Text('设置')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
      }
      .height(38)
      .padding({ left: 13, right: 15 })
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))

      Blank()
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column({ space: 14 }) {
          // Qwitter-style instant Settings filter bar
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.magnifyingglass'))
              .fontSize(14)
              .fontColor([$r('app.color.text_tertiary')])
            TextInput({ placeholder: '搜索设置项...', text: this.filterQuery })
              .layoutWeight(1)
              .height(34)
              .fontSize(13)
              .backgroundColor(Color.Transparent)
              .fontColor($r('app.color.text_primary'))
              .onChange((val: string) => {
                this.filterQuery = val;
              })
            if (this.filterQuery.length > 0) {
              SymbolGlyph($r('sys.symbol.xmark'))
                .fontSize(12)
                .fontColor([$r('app.color.text_tertiary')])
                .onClick(() => {
                  this.filterQuery = '';
                })
            }
          }
          .width('100%')
          .height(38)
          .padding({ left: 12, right: 12 })
          .borderRadius(14)
          .backgroundColor($r('app.color.group_bg'))
          .border({ width: 0.5, color: $r('app.color.border_subtle') })

          // Group 1: Account & Session
          if (this.matchesFilter('账号 登录 会话 cloudflare cookie 退出 account')) {
            Column({ space: 6 }) {
              this.sectionLabel('账号与会话')
              Column() {
                Row({ space: 10 }) {
                  AvatarBadge({
                    imageUrl: this.currentUser ? this.currentUser.avatarUrl : '',
                    username: this.currentUser ? this.currentUser.username : '?',
                    avatarSize: 40
                  })
                  Column({ space: 2 }) {
                    Text(this.currentUser ? (this.currentUser.name || this.currentUser.username) : '未登录美卡论坛')
                      .fontSize(14.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(this.currentUser ? `@${this.currentUser.username} · 本地会话已同步` : '点击登录或检查 Cloudflare 验证')
                      .fontSize(11.5)
                      .fontColor($r('app.color.text_tertiary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                  SymbolGlyph($r('sys.symbol.chevron_right'))
                    .fontSize(13)
                    .fontColor([$r('app.color.text_tertiary')])
                }
                .width('100%')
                .padding({ left: 12, right: 12, top: 12, bottom: 12 })
                .backgroundColor(this.splitMode && this.selectedSection === 'account'
                  ? $r('app.color.surface_tint')
                  : $r('app.color.group_bg'))
                .onClick(() => {
                  this.onSelectSection('account');
                })
              }
              .width('100%')
              .borderRadius(18)
              .clip(true)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
            }
            .width('100%')
          }

          // Group 2: Personalization (Qwitter-style)
          if (this.matchesFilter('个性化 外观 主题 深色 浅色 强调色 液态玻璃 图标 icon 桌面 包豪斯 b1 b2 b3 b4 字体 字号 密度 紧凑 导航 底栏 首页')) {
            Column({ space: 6 }) {
              this.sectionLabel('个性化')
              Column() {
                if (this.matchesFilter('外观 主题 深色 浅色 强调色 液态玻璃')) {
                  this.settingNavRow(
                    $r('sys.symbol.paintpalette'),
                    '外观与液态玻璃',
                    '深浅模式、主题强调色与玻璃质感',
                    this.themeSummary(),
                    'appearance'
                  )
                }
                if (this.matchesFilter('图标 icon 桌面 浅色 深色 包豪斯 b1 b2 b3 b4')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56, right: 12 })
                  Row({ space: 10 }) {
                    Image(appIconResource(this.appIconPair, this.deviceIsDark, this.appIconMode))
                      .width(34)
                      .height(34)
                      .borderRadius(9)
                      .objectFit(ImageFit.Cover)
                      .border({ width: 0.5, color: $r('app.color.border_subtle') })

                    Column({ space: 2 }) {
                      Row({ space: 6 }) {
                        Text('应用图标')
                          .fontSize(14.5)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                        Text(this.iconSummary())
                          .fontSize(11.5)
                          .fontColor($r('app.color.text_tertiary'))
                          .maxLines(1)
                          .flexShrink(0)
                        SymbolGlyph($r('sys.symbol.chevron_right'))
                          .fontSize(13)
                          .fontColor([$r('app.color.text_tertiary')])
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)

                      Text('4 组浅/深色图标对，随设备深浅模式自动切换')
                        .fontSize(11.5)
                        .fontColor($r('app.color.text_tertiary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                  }
                  .width('100%')
                  .padding({ left: 12, right: 12, top: 11, bottom: 11 })
                  .backgroundColor(this.splitMode && this.selectedSection === 'icons'
                    ? $r('app.color.surface_tint')
                    : $r('app.color.group_bg'))
                  .onClick(() => {
                    this.onSelectSection('icons');
                  })
                }
                if (this.matchesFilter('字体 字号 列表 密度 紧凑 排版')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56, right: 12 })
                  this.settingNavRow(
                    $r('sys.symbol.textformat'),
                    '字体与列表密度',
                    '正文字号、紧凑度与实时排版预览',
                    `${this.fontSummary()} · ${this.densitySummary()}`,
                    'typography'
                  )
                }
                if (this.matchesFilter('导航 布局 首页 默认 类别 底栏 高度 标签')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56, right: 12 })
                  this.settingNavRow(
                    $r('sys.symbol.rectangle_on_rectangle'),
                    '导航与布局',
                    '首页默认展示、底栏高度与标签文字',
                    this.defaultHomeMode === 'categories' ? '类别优先' : '最新优先',
                    'navigation'
                  )
                }
              }
              .width('100%')
              .borderRadius(18)
              .clip(true)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
            }
            .width('100%')
          }

          // Group 3: Reading & Posting
          if (this.matchesFilter('阅读 楼层 记忆 发帖 图片 压缩 上传 画质')) {
            Column({ space: 6 }) {
              this.sectionLabel('阅读与发帖')
              Column() {
                if (this.matchesFilter('阅读 楼层 记忆 自动跳转')) {
                  this.settingNavRow(
                    $r('sys.symbol.book'),
                    '阅读体验',
                    '记住浏览楼层、自动回到上次进度',
                    this.rememberFloor ? '已开启' : '已关闭',
                    'reading'
                  )
                }
                if (this.matchesFilter('图片 上传 压缩 画质 发帖 插图')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56, right: 12 })
                  this.settingNavRow(
                    $r('sys.symbol.ohos_photo'),
                    '图片与发帖上传',
                    '发帖与回帖相册插图压缩清晰度',
                    this.uploadQualitySummary(),
                    'media'
                  )
                }
              }
              .width('100%')
              .borderRadius(18)
              .clip(true)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
            }
            .width('100%')
          }

          // Group 4: Storage & About
          if (this.matchesFilter('存储 缓存 清理 历史 表情 关于 版本 本地')) {
            Column({ space: 6 }) {
              this.sectionLabel('数据与关于')
              Column() {
                if (this.matchesFilter('存储 缓存 清理 历史 楼层 表情')) {
                  this.settingNavRow(
                    $r('sys.symbol.trash'),
                    '缓存与阅读记录',
                    '楼层记忆、搜索历史与官网表情包刷新',
                    this.trackedCountText(),
                    'storage'
                  )
                }
                if (this.matchesFilter('关于 版本 美卡论坛 纯本地')) {
                  Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56, right: 12 })
                  this.settingNavRow(
                    $r('sys.symbol.info_circle'),
                    '关于美卡论坛',
                    '纯本地鸿蒙原生客户端 · v0.5.6',
                    'v0.5.6',
                    'about'
                  )
                }
              }
              .width('100%')
              .borderRadius(18)
              .clip(true)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({
          left: 12,
          right: 12,
          top: this.topInset + 58,
          bottom: this.bottomInset + (this.hasBottomDock ? this.tabHeight + 36 : 24)
        })
      }
      .align(Alignment.TopStart)
      .width('100%')
      .height('100%')

      // Matched-hue status-bar fade mask
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.page_bg'), 0.0], [$r('app.color.page_bg'), 0.58], [$r('app.color.page_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Header
      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title({ builder: this.buildFloatingHeader, height: 48 }, { backgroundColor: Color.Transparent })
        .width('100%')
        .height(48)
        .margin({ top: this.topInset + 4 })
        .backgroundColor(Color.Transparent)
        .clip(false)
        .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}

// Qwitter-style Settings Detail Page (Right Pane Column 3 on Tablet/PC, NavDestination on Phone).
@Component
export struct SettingsDetailView {
  @Prop section: SettingsSectionId = 'appearance';
  @Prop currentUser: DiscourseUser | undefined = undefined;
  @Prop fontScale: number = 1.0;
  @Prop embeddedInSplitPane: boolean = false;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(APP_STORAGE_DEVICE_IS_DARK) deviceIsDark: boolean = false;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_THEME_MODE) themeMode: string = 'system';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;
  @StorageProp(STORAGE_SHOW_TAB_LABELS) showTabLabels: boolean = true;
  @StorageProp(STORAGE_FEED_DENSITY) feedDensity: string = 'compact';
  @StorageProp(STORAGE_DEFAULT_HOME_MODE) defaultHomeMode: string = 'categories';
  @StorageProp(STORAGE_REMEMBER_FLOOR) rememberFloor: boolean = true;
  @StorageProp(STORAGE_UPLOAD_QUALITY) uploadQuality: string = 'high';
  @StorageProp(STORAGE_FLOOR_REVISION) floorRev: number = 0;
  @StorageProp(STORAGE_APP_ICON_PAIR) appIconPair: string = DEFAULT_USCF_ICON_PAIR;
  @StorageProp(STORAGE_APP_ICON_MODE) appIconMode: string = DEFAULT_USCF_ICON_MODE;

  onBack: () => void = () => {};
  onLoginTap: () => void = () => {};
  onVerifyTap: () => void = () => {};
  onOpenWebUrl: (url: string, title: string) => void = () => {};
  onFontScaleChange: (scale: number) => void = () => {};
  onLogoutComplete: () => void = () => {};
  onShowToast: (msg: string) => void = () => {};

  @State private refreshingEmojis: boolean = false;

  private sectionTitle(): string {
    if (this.section === 'account') {
      return '账号与会话';
    }
    if (this.section === 'appearance') {
      return '外观与液态玻璃';
    }
    if (this.section === 'icons') {
      return '应用图标';
    }
    if (this.section === 'typography') {
      return '字体与列表密度';
    }
    if (this.section === 'navigation') {
      return '导航与布局';
    }
    if (this.section === 'reading') {
      return '阅读体验';
    }
    if (this.section === 'media') {
      return '图片与发帖上传';
    }
    if (this.section === 'storage') {
      return '缓存与阅读记录';
    }
    return '关于美卡论坛';
  }

  private async handleLogout(): Promise<void> {
    const uname = this.currentUser ? this.currentUser.username : '';
    await UscfApiService.getInstance().logout(uname);
    this.onLogoutComplete();
  }

  private activeIconModeSummary(): string {
    const mode = normalizeIconMode(this.appIconMode);
    if (mode === 'light') {
      return '固定浅色图标';
    }
    if (mode === 'dark') {
      return '固定深色图标';
    }
    return `跟随设备深浅 · 当前${this.deviceIsDark ? '深色' : '浅色'}`;
  }

  private async handleApplyIconChange(pairId: UscfIconPairId, mode: UscfIconMode): Promise<void> {
    AppPreferences.setAppIconPair(pairId);
    AppPreferences.setAppIconMode(mode);
    const pair = findIconPairMeta(pairId);
    const effectiveDark = resolveEffectiveIconDark(mode, this.deviceIsDark);
    const tone = effectiveDark ? '深色' : '浅色';
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const res = await applyAppIconSelection(ctx, pairId, mode, this.deviceIsDark);
      if (res.desktopUpdated) {
        this.onShowToast(`已切换桌面图标：${pair.code} ${pair.zhName}（${tone}）`);
      } else {
        this.onShowToast(`已保存图标：${pair.code} ${pair.zhName}（${tone}）`);
      }
    } catch (_) {
      this.onShowToast(`已保存图标偏好：${pair.code} ${pair.zhName}`);
    }
  }

  private async handleRefreshEmojiCatalog(): Promise<void> {
    if (this.refreshingEmojis) {
      return;
    }
    this.refreshingEmojis = true;
    try {
      await EmojiStore.ensureLoaded();
      this.onShowToast(`已同步 ${EmojiStore.getCustomStickers().length} 个官网贴纸与 ${EmojiStore.getValidReactions().length} 种回应`);
    } catch (_) {
      this.onShowToast('刷新表情包失败，请检查网络连接');
    } finally {
      this.refreshingEmojis = false;
    }
  }

  @Builder
  private segmentBtn(label: string, active: boolean, onTap: () => void) {
    Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.TEXTUAL }) {
      Text(label)
        .fontSize(13)
        .fontWeight(active ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(active ? this.accentFg : $r('app.color.text_primary'))
        .maxLines(1)
    }
    .layoutWeight(1)
    .height(34)
    .backgroundColor(active ? this.accentColor : Color.Transparent)
    .onClick(() => {
      onTap();
    })
  }

  @Builder
  private buildFloatingHeader() {
    Row({ space: 8 }) {
      if (!this.embeddedInSplitPane) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(19)
            .fontWeight(FontWeight.Medium)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(38)
        .height(38)
        .borderRadius(19)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onBack();
        })
      }

      Row({ space: 6 }) {
        Text(this.sectionTitle())
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
      }
      .height(38)
      .padding({ left: 14, right: 16 })
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))

      Blank()
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private accountSectionContent() {
    Column({ space: 14 }) {
      Column({ space: 14 }) {
        if (this.currentUser) {
          Row({ space: 12 }) {
            AvatarBadge({
              imageUrl: this.currentUser.avatarUrl,
              username: this.currentUser.username,
              avatarSize: 52
            })
            Column({ space: 4 }) {
              Row({ space: 6 }) {
                Text(this.currentUser.name || this.currentUser.username)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                TrustLevelPill({ trustLevel: this.currentUser.trustLevel })
              }
              Text(`@${this.currentUser.username}`)
                .fontSize(13)
                .fontColor($r('app.color.text_tertiary'))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
        } else {
          Text('尚未登录美卡论坛')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('纯本地安全浏览器登录，会话 Cookie 仅保存在本机，不经过任何第三方中转服务器。')
            .fontSize(13)
            .lineHeight(20)
            .fontColor($r('app.color.text_secondary'))
          Button('立即登录美卡论坛', { type: ButtonType.Capsule })
            .width('100%')
            .height(40)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .backgroundColor(this.accentColor)
            .fontColor(this.accentFg)
            .onClick(() => {
              this.onLoginTap();
            })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })

      Column({ space: 0 }) {
        Row() {
          Text('检查 Cloudflare 验证状态')
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
          Blank()
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([$r('app.color.text_tertiary')])
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .onClick(() => {
          this.onVerifyTap();
        })

        Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })

        Row() {
          Text('在内置浏览器中打开美卡论坛')
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
          Blank()
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([$r('app.color.text_tertiary')])
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .onClick(() => {
          this.onOpenWebUrl(USCF_BASE_URL, '美卡论坛网页版');
        })

        if (this.currentUser) {
          Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
          Row() {
            Text('退出登录并清除会话 Cookie')
              .fontSize(14)
              .fontColor($r('app.color.danger'))
            Blank()
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: 14 })
          .onClick(() => {
            this.handleLogout();
          })
        }
      }
      .width('100%')
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private appearanceSectionContent() {
    Column({ space: 14 }) {
      // Theme Mode Card
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('深浅模式').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('支持跟随系统或手动固定浅色/深色外观').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('跟随系统', this.themeMode === 'system', () => { AppPreferences.setThemeMode('system'); })
          this.segmentBtn('浅色', this.themeMode === 'light', () => { AppPreferences.setThemeMode('light'); })
          this.segmentBtn('深色', this.themeMode === 'dark', () => { AppPreferences.setThemeMode('dark'); })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })

      // Accent Palette Card
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('主题强调色').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('即时应用于液态玻璃高亮、选中态与发帖按钮').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(ACCENT_PALETTE, (choice: AccentChoice) => {
            Stack({ alignContent: Alignment.Center }) {
              Circle().width(32).height(32).fill(choice.hex)
              if (this.accentColor.toLowerCase() === choice.hex.toLowerCase()) {
                Circle()
                  .width(38)
                  .height(38)
                  .fill(Color.Transparent)
                  .stroke(choice.hex)
                  .strokeWidth(2)
              }
            }
            .width(42)
            .height(42)
            .margin({ right: 6, bottom: 6 })
            .onClick(() => {
              AppPreferences.setAccentColor(choice.hex);
            })
          }, (choice: AccentChoice) => `set_accent_${choice.hex}_${this.accentColor.toLowerCase() === choice.hex.toLowerCase() ? 1 : 0}`)
        }
        .width('100%')
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })

      // HarmonyOS 7 Liquid Glass Thickness
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('鸿蒙液态玻璃质感').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('调节顶栏、底栏与悬浮回复胶囊的原生折射厚度').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('超薄', this.glassStyleIndex === 0, () => { AppPreferences.setGlassStyleIndex(0); })
          this.segmentBtn('轻薄', this.glassStyleIndex === 1, () => { AppPreferences.setGlassStyleIndex(1); })
          this.segmentBtn('标准', this.glassStyleIndex === 2, () => { AppPreferences.setGlassStyleIndex(2); })
          this.segmentBtn('厚重', this.glassStyleIndex === 3, () => { AppPreferences.setGlassStyleIndex(3); })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private iconsSectionContent() {
    Column({ space: 14 }) {
      // Card 1: Live Active Icon Preview Banner
      Row({ space: 14 }) {
        Image(appIconResource(this.appIconPair, this.deviceIsDark, this.appIconMode))
          .width(58)
          .height(58)
          .borderRadius(15)
          .objectFit(ImageFit.Cover)
          .draggable(false)
          .border({ width: 0.6, color: $r('app.color.border_subtle') })
        Column({ space: 3 }) {
          Row({ space: 6 }) {
            Text(`${findIconPairMeta(this.appIconPair).code} · ${findIconPairMeta(this.appIconPair).zhName}`)
              .fontSize(16.5)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          Text(this.activeIconModeSummary())
            .fontSize(12.5)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('浅色 + 深色成对切换 · 默认 B4 Light')
            .fontSize(11.5)
            .fontColor(this.accentColor)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
      .alignItems(VerticalAlign.Center)

      // Card 2: Auto Follow Device Light/Dark Toggle + Optional Manual Lock
      Column({ space: 0 }) {
        Row({ space: 12 }) {
          Column({ space: 2 }) {
            Text('图标跟随设备深浅模式')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text('开启后启动应用及系统切换浅色/深色模式时自动切换对应桌面图标')
              .fontSize(12)
              .lineHeight(17)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Toggle({ type: ToggleType.Switch, isOn: this.appIconMode === 'system' })
            .selectedColor(this.accentColor)
            .onChange((isOn: boolean) => {
              const curPair = findIconPairMeta(this.appIconPair).id;
              const nextMode: UscfIconMode = isOn ? 'system' : (this.deviceIsDark ? 'dark' : 'light');
              this.handleApplyIconChange(curPair, nextMode);
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .alignItems(VerticalAlign.Center)

        if (this.appIconMode !== 'system') {
          Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
          Row({ space: 6 }) {
            this.segmentBtn('固定浅色图标', this.appIconMode === 'light', () => {
              this.handleApplyIconChange(findIconPairMeta(this.appIconPair).id, 'light');
            })
            this.segmentBtn('固定深色图标', this.appIconMode === 'dark', () => {
              this.handleApplyIconChange(findIconPairMeta(this.appIconPair).id, 'dark');
            })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 14 })
        }
      }
      .width('100%')
      .borderRadius(20)
      .clip(true)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })

      // Card 3: 4 Paired Light + Dark Icon Groups (8 Icons Total)
      Column({ space: 10 }) {
        Column({ space: 2 }) {
          Text('选择一组应用图标（4 组共 8 枚）')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('每组均包含浅色与深色两版，点击即可实时切换桌面与应用内图标')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 2, bottom: 2 })

        ForEach(USCF_ICON_PAIRS, (pair: UscfIconPairMeta) => {
          Row({ space: 12 }) {
            // Paired Light + Dark Thumbnails Side-by-Side
            Row({ space: 8 }) {
              Column({ space: 3 }) {
                Image(appIconPairResources(pair.id).light)
                  .width(48)
                  .height(48)
                  .borderRadius(12)
                  .objectFit(ImageFit.Cover)
                  .draggable(false)
                  .border({ width: 0.6, color: '#24000000' })
                Text('浅色')
                  .fontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .alignItems(HorizontalAlign.Center)

              Column({ space: 3 }) {
                Image(appIconPairResources(pair.id).dark)
                  .width(48)
                  .height(48)
                  .borderRadius(12)
                  .objectFit(ImageFit.Cover)
                  .draggable(false)
                  .border({ width: 0.6, color: '#28FFFFFF' })
                Text('深色')
                  .fontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .alignItems(HorizontalAlign.Center)
            }

            Column({ space: 3 }) {
              Row({ space: 6 }) {
                Text(`${pair.code} · ${pair.zhName}`)
                  .fontSize(15)
                  .fontWeight(this.appIconPair === pair.id ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (pair.badge.length > 0) {
                  Text(pair.badge)
                    .fontSize(10)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.appIconPair === pair.id ? this.accentFg : this.accentColor)
                    .padding({ left: 6, right: 6, top: 1.5, bottom: 1.5 })
                    .borderRadius(6)
                    .backgroundColor(this.appIconPair === pair.id ? this.accentColor : $r('app.color.surface_tint'))
                }
              }
              .alignItems(VerticalAlign.Center)

              Text(pair.subtitle)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Text(pair.enName)
                .fontSize(10.5)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            if (this.appIconPair === pair.id) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(17)
                .fontColor([this.accentColor])
            }
          }
          .width('100%')
          .padding({ left: 12, right: 14, top: 10, bottom: 10 })
          .borderRadius(16)
          .backgroundColor(this.appIconPair === pair.id ? $r('app.color.surface_tint') : $r('app.color.page_bg'))
          .border({
            width: this.appIconPair === pair.id ? 1.5 : 0.5,
            color: this.appIconPair === pair.id ? this.accentColor : $r('app.color.border_subtle')
          })
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.handleApplyIconChange(pair.id, normalizeIconMode(this.appIconMode));
          })
        }, (pair: UscfIconPairMeta) => `icon_pair_${pair.id}_${this.appIconPair === pair.id ? 1 : 0}_${this.accentColor}`)
      }
      .width('100%')
      .padding(14)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private typographySectionContent() {
    Column({ space: 14 }) {
      // Font scale + live preview (Qwitter style)
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('正文字号').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('同步缩放帖子列表标题、正文与引用楼层字号').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('小', Math.abs(this.fontScale - 0.9) < 0.02, () => {
            AppPreferences.setFontScale(0.9);
            this.onFontScaleChange(0.9);
          })
          this.segmentBtn('标准', Math.abs(this.fontScale - 1.0) < 0.02, () => {
            AppPreferences.setFontScale(1.0);
            this.onFontScaleChange(1.0);
          })
          this.segmentBtn('大', Math.abs(this.fontScale - 1.15) < 0.02, () => {
            AppPreferences.setFontScale(1.15);
            this.onFontScaleChange(1.15);
          })
          this.segmentBtn('特大', Math.abs(this.fontScale - 1.25) < 0.02, () => {
            AppPreferences.setFontScale(1.25);
            this.onFontScaleChange(1.25);
          })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))

        // Live preview card
        Column({ space: 6 }) {
          Row({ space: 6 }) {
            Text('物理粉')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_secondary'))
            Text('· 玩卡 · 刚刚')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          Text('Chase Sapphire Reserve 最新开卡奖励与报销实战 DP 汇总')
            .fontSize(Math.round(14.5 * this.fontScale))
            .fontWeight(FontWeight.Bold)
            .lineHeight(Math.round(20 * this.fontScale))
            .fontColor($r('app.color.text_primary'))
          Text('这是帖子正文实时预览效果，调节字号后列表标题、楼层正文和引用块都会按比例平滑缩放。')
            .fontSize(Math.round(14 * this.fontScale))
            .lineHeight(Math.round(21 * this.fontScale))
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(12)
        .borderRadius(14)
        .backgroundColor($r('app.color.page_bg'))
        .border({ width: 0.5, color: $r('app.color.border_subtle') })
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })

      // List density card
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('帖子列表紧凑度').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('紧凑模式单屏展示更多话题，舒适模式间距更宽松').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('紧凑', this.feedDensity === 'compact', () => {
            AppPreferences.setFeedDensity('compact');
          })
          this.segmentBtn('标准', this.feedDensity === 'standard', () => {
            AppPreferences.setFeedDensity('standard');
          })
          this.segmentBtn('舒适', this.feedDensity === 'comfortable', () => {
            AppPreferences.setFeedDensity('comfortable');
          })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private navigationSectionContent() {
    Column({ space: 14 }) {
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('首页默认展示').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('对照美卡论坛网页版默认展示「类别」目录，也可设为直接展示「最新」').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('类别目录 (默认)', this.defaultHomeMode === 'categories', () => {
            AppPreferences.setDefaultHomeMode('categories');
          })
          this.segmentBtn('最新帖子', this.defaultHomeMode === 'latest', () => {
            AppPreferences.setDefaultHomeMode('latest');
          })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })

      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('手机悬浮底栏高度').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('单位 vp，平板与 PC 宽屏模式下自动切换为左侧导航栏').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('44', this.tabHeight === 44, () => { AppPreferences.setTabBarHeight(44); })
          this.segmentBtn('48', this.tabHeight === 48, () => { AppPreferences.setTabBarHeight(48); })
          this.segmentBtn('56', this.tabHeight === 56, () => { AppPreferences.setTabBarHeight(56); })
          this.segmentBtn('64', this.tabHeight === 64, () => { AppPreferences.setTabBarHeight(64); })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))

        Divider().strokeWidth(0.5).color($r('app.color.border_subtle'))

        Row() {
          Column({ space: 2 }) {
            Text('显示导航栏文字标签').fontSize(14).fontColor($r('app.color.text_primary'))
            Text('关闭后手机底栏与平板左侧悬浮液态玻璃胶囊均收窄为纯图标').fontSize(11.5).fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Toggle({ type: ToggleType.Switch, isOn: this.showTabLabels })
            .selectedColor(this.accentColor)
            .onChange((isOn: boolean) => {
              AppPreferences.setShowTabLabels(isOn);
            })
        }
        .width('100%')
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private readingSectionContent() {
    Column({ space: 14 }) {
      Column({ space: 12 }) {
        Row() {
          Column({ space: 3 }) {
            Text('记住帖子阅读楼层')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text('自动保存每个话题上次看到的楼层，下次打开直接跳转至该楼层并在列表显示「续#N」')
              .fontSize(12)
              .lineHeight(18)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Toggle({ type: ToggleType.Switch, isOn: this.rememberFloor })
            .selectedColor(this.accentColor)
            .onChange((isOn: boolean) => {
              AppPreferences.setRememberFloor(isOn);
            })
        }
        .width('100%')
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private mediaSectionContent() {
    Column({ space: 14 }) {
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('发帖与回帖插图压缩画质').fontSize(15.5).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text('上传至美卡论坛前的本地缩放分辨率与 JPEG 压缩质量').fontSize(12).fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: 6 }) {
          this.segmentBtn('高清 1920p', this.uploadQuality === 'high', () => {
            AppPreferences.setUploadQuality('high');
          })
          this.segmentBtn('标准 1280p', this.uploadQuality === 'standard', () => {
            AppPreferences.setUploadQuality('standard');
          })
          this.segmentBtn('省流 960p', this.uploadQuality === 'saver', () => {
            AppPreferences.setUploadQuality('saver');
          })
        }
        .width('100%')
        .padding(4)
        .borderRadius(20)
        .backgroundColor($r('app.color.elevated_bg'))
      }
      .width('100%')
      .padding(16)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private storageSectionContent() {
    Column({ space: 14 }) {
      Column({ space: 0 }) {
        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text('已记忆阅读楼层').fontSize(14.5).fontColor($r('app.color.text_primary'))
            Text(`当前已本地保存 ${this.floorRev >= 0 ? AppPreferences.getTrackedTopicCount() : 0} 个话题的楼层进度`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button('清空', { type: ButtonType.Capsule })
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.danger'))
            .onClick(() => {
              AppPreferences.clearTopicFloors();
              this.onShowToast('已清空全部楼层阅读记忆');
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })

        Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })

        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text('搜索历史记录').fontSize(14.5).fontColor($r('app.color.text_primary'))
            Text(`当前已保存 ${AppPreferences.getSearchHistoryCount()} 条搜索词`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button('清空', { type: ButtonType.Capsule })
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.danger'))
            .onClick(() => {
              AppPreferences.clearSearchHistory();
              this.onShowToast('已清空搜索历史');
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })

        Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })

        Row({ space: 10 }) {
          Column({ space: 2 }) {
            Text('官网表情包与回应目录').fontSize(14.5).fontColor($r('app.color.text_primary'))
            Text(`当前已载入 ${EmojiStore.getCustomStickers().length} 个泥潭专属贴纸与 ${EmojiStore.getValidReactions().length} 种回应`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button(this.refreshingEmojis ? '同步中' : '刷新', { type: ButtonType.Capsule })
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.surface_tint'))
            .fontColor(this.accentColor)
            .onClick(() => {
              this.handleRefreshEmojiCatalog();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
      }
      .width('100%')
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  @Builder
  private aboutSectionContent() {
    Column({ space: 14 }) {
      Column({ space: 10 }) {
        Image(appIconResource(this.appIconPair, this.deviceIsDark, this.appIconMode))
          .width(64)
          .height(64)
          .borderRadius(16)
        Text('美卡论坛 · 鸿蒙客户端')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('版本 0.5.6 · 包名 com.cex.uscf')
          .fontSize(12.5)
          .fontColor($r('app.color.text_tertiary'))
        Text('100% 纯本地原生 ArkUI + 同源安全会话架构，不接入任何第三方云中转或统计 SDK。')
          .fontSize(13)
          .lineHeight(20)
          .textAlign(TextAlign.Center)
          .fontColor($r('app.color.text_secondary'))
          .padding({ left: 8, right: 8 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding(22)
      .borderRadius(20)
      .backgroundColor($r('app.color.group_bg'))
      .border({ width: 0.5, color: $r('app.color.border_subtle') })
    }
    .width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column({ space: 14 }) {
          if (this.section === 'account') {
            this.accountSectionContent()
          } else if (this.section === 'appearance') {
            this.appearanceSectionContent()
          } else if (this.section === 'icons') {
            this.iconsSectionContent()
          } else if (this.section === 'typography') {
            this.typographySectionContent()
          } else if (this.section === 'navigation') {
            this.navigationSectionContent()
          } else if (this.section === 'reading') {
            this.readingSectionContent()
          } else if (this.section === 'media') {
            this.mediaSectionContent()
          } else if (this.section === 'storage') {
            this.storageSectionContent()
          } else {
            this.aboutSectionContent()
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: 640 })
        .padding({ left: 16, right: 16, top: this.topInset + 60, bottom: this.bottomInset + 28 })
      }
      .align(Alignment.Top)
      .width('100%')
      .height('100%')

      // Matched-hue status-bar fade mask
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.page_bg'), 0.0], [$r('app.color.page_bg'), 0.58], [$r('app.color.page_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Header
      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title({ builder: this.buildFloatingHeader, height: 48 }, { backgroundColor: Color.Transparent })
        .width('100%')
        .height(48)
        .margin({ top: this.topInset + 4 })
        .backgroundColor(Color.Transparent)
        .clip(false)
        .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
