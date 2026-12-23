import { AvatarBadge } from '../components/CommonWidgets';
import { ComposeTopicOverlay, ImageViewerOverlay } from '../components/Modals';
import { FloatingGlassTabDock, headerGlassModifier } from '../components/UscfGlassKit';
import { WebSessionOverlay } from '../components/WebSessionOverlay';
import { ResizableWorkspaceSplit } from '../components/WorkspaceSplitDivider';
import { AppLogger } from '../core/AppLogger';
import { DEFAULT_USCF_ICON_MODE, DEFAULT_USCF_ICON_PAIR } from '../core/AppIconPolicy';
import { resolveResumeFloor } from '../core/TopicProgressStore';
import { computeWorkspaceMetrics, WorkspaceMetrics } from '../core/WorkspaceLayoutPolicy';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_DEVICE_IS_DARK, APP_STORAGE_TOP_INSET, APP_STORAGE_WINDOW_WIDTH } from '../EntryAbility';
import { ImageGalleryItem } from '../model/ContentBlock';
import {
  BridgeReadinessResult,
  BridgeState,
  CategoryRouteParam,
  DiscourseCategory,
  DiscourseUser,
  SettingsSectionId,
  TopicRouteParam,
  TopicSummary,
  USCF_BASE_URL,
  UserRouteParam,
  WebOverlayMode
} from '../model/DiscourseModels';
import { appIconResource } from '../service/AppIconService';
import {
  AppPreferences,
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_APP_ICON_MODE,
  STORAGE_APP_ICON_PAIR,
  STORAGE_GLASS_STYLE,
  STORAGE_SHOW_TAB_LABELS
} from '../service/AppPreferences';
import { EmojiStore } from '../service/EmojiStore';
import { UscfApiService } from '../service/UscfApiService';
import { BridgeListener, USCF_IDLE_BRIDGE_URL, WebApiBridge } from '../service/WebApiBridge';
import { CategoryTopicsView } from './CategoryTopicsView';
import { HomeTab } from './HomeTab';
import { MeTab } from './MeTab';
import { NotificationsTab } from './NotificationsTab';
import { SearchTab } from './SearchTab';
import { SettingsDetailView, SettingsRootView } from './SettingsView';
import { TopicDetailView } from './TopicDetailView';
import { UserProfileView } from './UserProfileView';

interface PhoneNavEntry {
  kind: 'category' | 'topic' | 'user' | 'settings_detail';
  category?: CategoryRouteParam;
  topic?: TopicRouteParam;
  username?: string;
  section?: SettingsSectionId;
}

interface RailTabItem {
  tabId: number;
  label: string;
  symbol: Resource;
}

const TOP_RAIL_TABS: RailTabItem[] = [
  { tabId: 0, label: '首页', symbol: $r('sys.symbol.house_fill') },
  { tabId: 1, label: '搜索', symbol: $r('sys.symbol.magnifyingglass') },
  { tabId: 2, label: '通知', symbol: $r('sys.symbol.bell_fill') }
];

const BOTTOM_RAIL_TABS: RailTabItem[] = [
  { tabId: 3, label: '我的', symbol: $r('sys.symbol.person_fill') },
  { tabId: 4, label: '设置', symbol: $r('sys.symbol.gearshape_fill') }
];

// Tab IDs:
// 0 = 首页 (类别目录默认 + Tiktoq 排序按钮组)
// 1 = 搜索
// 2 = 通知 (平板/PC 左侧上方悬浮液态玻璃胶囊)
// 3 = 我的 (平板/PC 左侧下方悬浮液态玻璃胶囊)
// 4 = 设置 (平板/PC 左侧下方悬浮液态玻璃胶囊，分栏设置)
@Entry
@Component
struct Index {
  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(APP_STORAGE_DEVICE_IS_DARK) deviceIsDark: boolean = false;
  @StorageProp(APP_STORAGE_WINDOW_WIDTH) @Watch('onLayoutWidthChanged') windowWidth: number = 400;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_SHOW_TAB_LABELS) showTabLabels: boolean = true;
  @StorageProp(STORAGE_APP_ICON_PAIR) appIconPair: string = DEFAULT_USCF_ICON_PAIR;
  @StorageProp(STORAGE_APP_ICON_MODE) appIconMode: string = DEFAULT_USCF_ICON_MODE;

  @State @Watch('onLayoutWidthChanged') private liveRootWidth: number = 0;
  @State private isSplitMode: boolean = false;
  @State private currentTabIndex: number = 0;
  @State private bridgeState: BridgeState = BridgeState.CONNECTING;
  @State private bridgeStatusMsg: string = '正在连接美卡论坛...';
  @State private bridgeReadyVersion: number = 0;
  @State private overlayMode: WebOverlayMode = WebOverlayMode.HIDDEN;
  @State private overlayTitle: string = '美卡论坛';

  @State private categories: DiscourseCategory[] = [];
  @State private loadingCategories: boolean = false;
  @State private currentUser: DiscourseUser | undefined = undefined;
  @State private fontScale: number = 1.0;
  @State private preferredSplitListWidth: number = 0;

  // Qly + Qwitter 3-column split-pane state
  @State private splitCategoryRoute: CategoryRouteParam | undefined = undefined;
  @State private rightPaneTopics: TopicRouteParam[] = [];
  @State private rightPaneUser: string = '';
  @State private selectedSettingsSection: SettingsSectionId = 'appearance';

  // Modals & toast
  @State private showComposeModal: boolean = false;
  @State private viewerImages: ImageGalleryItem[] = [];
  @State private viewerInitialIndex: number = 0;
  @State private toastMessage: string = '';

  private navStack: NavPathStack = new NavPathStack();
  private phoneRouteMirror: PhoneNavEntry[] = [];
  private migratingNavLayout: boolean = false;
  private bridge: WebApiBridge = WebApiBridge.getInstance();
  private api: UscfApiService = UscfApiService.getInstance();
  private toastTimerId: number = -1;
  private bridgeListener?: BridgeListener;

  aboutToAppear(): void {
    this.fontScale = AppPreferences.getFontScale();
    this.preferredSplitListWidth = AppPreferences.getSplitListWidth();
    this.isSplitMode = computeWorkspaceMetrics(
      this.effectiveLayoutWidth(),
      this.preferredSplitListWidth,
      this.showTabLabels
    ).splitMode;
    const listener: BridgeListener = {
      onStateChanged: (state: BridgeState, message: string) => {
        AppLogger.info(`Index onStateChanged prev=${this.bridgeState} next=${state} msg=${message}`);
        const wasReady = this.bridgeState === BridgeState.READY;
        this.bridgeState = state;
        this.bridgeStatusMsg = message;
        if (state === BridgeState.READY && !wasReady) {
          this.bridgeReadyVersion++;
          this.bootstrapSessionData();
        }
      },
      onChallengeDetected: () => {
        this.bridgeState = BridgeState.CHALLENGE_REQUIRED;
        this.bridgeStatusMsg = '需要完成 Cloudflare 安全验证';
        if (this.overlayMode === WebOverlayMode.HIDDEN) {
          this.overlayMode = WebOverlayMode.CLOUDFLARE_VERIFY;
          this.overlayTitle = 'Cloudflare 安全验证';
          const last = this.bridge.getLastUrl();
          if (last === USCF_IDLE_BRIDGE_URL || !last.startsWith(USCF_BASE_URL)) {
            this.bridge.loadUrl(USCF_BASE_URL);
          }
        }
      },
      onLoginStateChanged: (loggedIn: boolean) => {
        if (loggedIn) {
          this.refreshCurrentUser();
        } else {
          this.currentUser = undefined;
        }
      }
    };
    this.bridgeListener = listener;
    this.bridge.addListener(listener);
  }

  aboutToDisappear(): void {
    if (this.bridgeListener) {
      this.bridge.removeListener(this.bridgeListener);
    }
    if (this.toastTimerId >= 0) {
      clearTimeout(this.toastTimerId);
    }
  }

  private effectiveLayoutWidth(): number {
    return this.liveRootWidth > 0 ? this.liveRootWidth : this.windowWidth;
  }

  private workspaceMetrics(): WorkspaceMetrics {
    return computeWorkspaceMetrics(
      this.effectiveLayoutWidth(),
      this.preferredSplitListWidth,
      this.showTabLabels
    );
  }

  private floatingRailPillWidth(): number {
    return this.showTabLabels ? 58 : 46;
  }

  private floatingRailOuterWidth(): number {
    return this.floatingRailPillWidth() + 4;
  }

  private floatingTopRailHeight(): number {
    // Logo (34) + divider (2.5) + 3 buttons (44/38) + gaps + vertical padding + breathing room
    return this.showTabLabels ? 198 : 180;
  }

  private floatingBottomRailHeight(): number {
    // 2 buttons (44/38) + vertical padding + breathing room
    return this.showTabLabels ? 114 : 102;
  }

  private railStripBg(): ResourceColor {
    return (this.currentTabIndex === 1 || this.currentTabIndex === 3 || this.currentTabIndex === 4)
      ? $r('app.color.page_bg')
      : $r('app.color.card_bg');
  }

  private syncPhoneMirrorPop(): void {
    if (this.migratingNavLayout) {
      return;
    }
    const stackSize = this.navStack.size();
    while (this.phoneRouteMirror.length > stackSize) {
      this.phoneRouteMirror.pop();
    }
  }

  private onLayoutWidthChanged(): void {
    const w = this.effectiveLayoutWidth();
    const nextSplit = computeWorkspaceMetrics(w, this.preferredSplitListWidth, this.showTabLabels).splitMode;
    if (nextSplit === this.isSplitMode) {
      return;
    }
    const prevSplit = this.isSplitMode;
    this.isSplitMode = nextSplit;
    AppLogger.info(`Layout splitMode transition: ${prevSplit} -> ${nextSplit} (width=${w}vp, navSize=${this.navStack.size()})`);

    if (!prevSplit && nextSplit) {
      // Folded Phone -> Unfolded Foldable/Tablet:
      // Migrate any pushed phone NavDestination routes into the 3-column workspace & clear phone stack immediately!
      let migratedCategory: CategoryRouteParam | undefined = undefined;
      const migratedTopics: TopicRouteParam[] = [];
      let migratedUser = '';
      let migratedSettings: SettingsSectionId | undefined = undefined;

      for (let i = 0; i < this.phoneRouteMirror.length; i++) {
        const entry = this.phoneRouteMirror[i];
        if (entry.kind === 'category' && entry.category) {
          migratedCategory = entry.category;
        } else if (entry.kind === 'topic' && entry.topic) {
          migratedTopics.push(entry.topic);
        } else if (entry.kind === 'user' && entry.username) {
          migratedUser = entry.username;
        } else if (entry.kind === 'settings_detail' && entry.section) {
          migratedSettings = entry.section;
        }
      }

      if (migratedSettings !== undefined) {
        this.currentTabIndex = 4;
        this.selectedSettingsSection = migratedSettings;
      } else {
        if (migratedCategory !== undefined) {
          this.currentTabIndex = 0;
          this.splitCategoryRoute = migratedCategory;
        }
        if (migratedTopics.length > 0) {
          this.rightPaneTopics = migratedTopics;
          this.rightPaneUser = '';
        }
        if (migratedUser.length > 0) {
          this.rightPaneUser = migratedUser;
        }
      }

      this.migratingNavLayout = true;
      this.phoneRouteMirror = [];
      if (this.navStack.size() > 0) {
        this.navStack.clear(false);
      }
      this.migratingNavLayout = false;
    } else if (prevSplit && !nextSplit) {
      // Unfolded Tablet -> Folded Phone: preserve active category/topic/profile continuity cleanly
      this.migratingNavLayout = true;
      this.phoneRouteMirror = [];
      if (this.navStack.size() > 0) {
        this.navStack.clear(false);
      }
      if (this.currentTabIndex === 0 && this.splitCategoryRoute !== undefined) {
        const cat = this.splitCategoryRoute;
        this.phoneRouteMirror.push({ kind: 'category', category: cat });
        this.navStack.pushPath({ name: 'category', param: cat }, false);
      }
      if (this.currentTabIndex !== 4) {
        if (this.rightPaneUser.length > 0) {
          const uname = this.rightPaneUser;
          const userParam: UserRouteParam = { username: uname };
          this.phoneRouteMirror.push({ kind: 'user', username: uname });
          this.navStack.pushPath({ name: 'user', param: userParam }, false);
        } else if (this.rightPaneTopics.length > 0) {
          const topTopic = this.rightPaneTopics[this.rightPaneTopics.length - 1];
          this.phoneRouteMirror.push({ kind: 'topic', topic: topTopic });
          this.navStack.pushPath({ name: 'topic', param: topTopic }, false);
        }
      }
      this.migratingNavLayout = false;
    }
  }

  private activeRightTopic(): TopicRouteParam | undefined {
    if (this.rightPaneTopics.length === 0) {
      return undefined;
    }
    return this.rightPaneTopics[this.rightPaneTopics.length - 1];
  }

  private activeRightTopicId(): number {
    const top = this.activeRightTopic();
    return top ? top.topicId : 0;
  }

  private showToast(msg: string): void {
    this.toastMessage = msg;
    if (this.toastTimerId >= 0) {
      clearTimeout(this.toastTimerId);
    }
    this.toastTimerId = setTimeout(() => {
      this.toastMessage = '';
      this.toastTimerId = -1;
    }, 2600);
  }

  private async bootstrapSessionData(): Promise<void> {
    await Promise.all([
      this.refreshCategories(),
      this.refreshCurrentUser(),
      EmojiStore.ensureLoaded()
    ]);
  }

  private async refreshCategories(): Promise<void> {
    if (this.bridgeState !== BridgeState.READY || this.loadingCategories) {
      return;
    }
    this.loadingCategories = true;
    try {
      this.categories = await this.api.fetchCategories();
    } catch (_) {
      // Categories retry on pull/tap
    } finally {
      this.loadingCategories = false;
    }
  }

  private async refreshCurrentUser(): Promise<void> {
    if (this.bridgeState !== BridgeState.READY) {
      return;
    }
    try {
      this.currentUser = await this.api.fetchCurrentUser();
    } catch (_) {
      // Keep existing state on transient error
    }
  }

  private openCloudflareVerify(): void {
    this.overlayTitle = 'Cloudflare 安全验证';
    this.overlayMode = WebOverlayMode.CLOUDFLARE_VERIFY;
    const last = this.bridge.getLastUrl();
    if (last === USCF_IDLE_BRIDGE_URL || !last.startsWith(USCF_BASE_URL)) {
      this.bridge.loadUrl(USCF_BASE_URL);
    }
  }

  private openLoginSheet(): void {
    this.overlayTitle = '登录美卡论坛';
    this.overlayMode = WebOverlayMode.LOGIN;
    this.bridge.loadUrl(`${USCF_BASE_URL}/login`);
  }

  private openWebBrowse(url: string, title: string): void {
    this.overlayTitle = title || '美卡论坛';
    this.overlayMode = WebOverlayMode.BROWSE;
    this.bridge.loadUrl(url);
  }

  private closeWebOverlay(): void {
    const prevMode = this.overlayMode;
    this.overlayMode = WebOverlayMode.HIDDEN;
    if (prevMode === WebOverlayMode.BROWSE) {
      // Immediately park back on static /robots.txt so heavy web pages stop burning CPU/battery
      this.bridge.parkOnIdleOrigin();
    } else if (!this.bridge.getLastUrl().startsWith(USCF_BASE_URL)) {
      this.bridge.parkOnIdleOrigin();
    } else {
      this.bridge.onWebPageFinished(this.bridge.getLastUrl()).then((probe: BridgeReadinessResult) => {
        if (probe.ready && this.overlayMode === WebOverlayMode.HIDDEN) {
          this.bridge.parkOnIdleOrigin();
        }
      }).catch(() => {});
    }
  }

  private handleWebVerifiedOrLoggedIn(probe: BridgeReadinessResult): void {
    const wasLogin = this.overlayMode === WebOverlayMode.LOGIN;
    this.overlayMode = WebOverlayMode.HIDDEN;
    this.bridgeState = BridgeState.READY;
    this.bridgeStatusMsg = '';
    this.bridgeReadyVersion++;
    this.bootstrapSessionData();
    if (wasLogin && probe.loggedIn) {
      this.showToast('登录成功，已同步账号会话');
    } else {
      this.showToast('安全验证已通过');
    }
    // Park hidden ArkWeb on static /robots.txt shortly after cookies flush so Ember SPA/MessageBus stop heating phone
    setTimeout(() => {
      if (this.overlayMode === WebOverlayMode.HIDDEN && this.bridgeState === BridgeState.READY) {
        this.bridge.parkOnIdleOrigin();
      }
    }, 400);
  }

  private openComposeAction(): void {
    if (!this.currentUser) {
      this.openLoginSheet();
      return;
    }
    this.showComposeModal = true;
  }

  private openTopicInPaneOrNav(param: TopicRouteParam, pushNestedInPane: boolean = false): void {
    if (this.isSplitMode) {
      if (this.currentTabIndex === 4) {
        this.currentTabIndex = 0;
      }
      this.rightPaneUser = '';
      if (pushNestedInPane && this.rightPaneTopics.length > 0) {
        this.rightPaneTopics = this.rightPaneTopics.concat([param]);
      } else {
        this.rightPaneTopics = [param];
      }
      return;
    }
    this.phoneRouteMirror.push({ kind: 'topic', topic: param });
    this.navStack.pushPath({ name: 'topic', param: param });
  }

  private pushTopicRoute(param: TopicRouteParam, fromInsideReader: boolean = false): void {
    const effectiveFloor = param.nearPostNumber > 1
      ? param.nearPostNumber
      : resolveResumeFloor(AppPreferences.getTopicReadFloor(param.topicId), 0);
    this.openTopicInPaneOrNav({
      topicId: param.topicId,
      title: param.title,
      nearPostNumber: effectiveFloor
    }, fromInsideReader);
  }

  private pushTopicSummary(topic: TopicSummary): void {
    const localFloor = AppPreferences.getTopicReadFloor(topic.id);
    const targetFloor = resolveResumeFloor(localFloor, topic.lastReadPostNumber);
    this.openTopicInPaneOrNav({
      topicId: topic.id,
      title: topic.title,
      nearPostNumber: targetFloor
    }, false);
  }

  private pushCategoryRoute(param: CategoryRouteParam): void {
    if (this.isSplitMode) {
      this.currentTabIndex = 0;
      this.splitCategoryRoute = param;
      return;
    }
    this.phoneRouteMirror.push({ kind: 'category', category: param });
    this.navStack.pushPath({ name: 'category', param: param });
  }

  private pushUserRoute(username: string): void {
    if (this.isSplitMode) {
      this.rightPaneUser = username;
      return;
    }
    const param: UserRouteParam = { username: username };
    this.phoneRouteMirror.push({ kind: 'user', username: username });
    this.navStack.pushPath({ name: 'user', param: param });
  }

  private openSettingsSection(section: SettingsSectionId): void {
    this.selectedSettingsSection = section;
    if (!this.isSplitMode) {
      this.phoneRouteMirror.push({ kind: 'settings_detail', section: section });
      this.navStack.pushPath({ name: 'settings_detail', param: section });
    }
  }

  private handleRightPaneBack(): void {
    if (this.rightPaneUser.length > 0) {
      this.rightPaneUser = '';
      return;
    }
    if (this.rightPaneTopics.length > 1) {
      this.rightPaneTopics = this.rightPaneTopics.slice(0, this.rightPaneTopics.length - 1);
      return;
    }
    this.rightPaneTopics = [];
  }

  private selectTab(tabId: number): void {
    if (tabId === 0 && this.currentTabIndex === 0 && this.splitCategoryRoute !== undefined) {
      // Tapping Home while inside a category returns smoothly to the Categories directory!
      this.splitCategoryRoute = undefined;
      return;
    }
    this.currentTabIndex = tabId;
    if (tabId !== 0) {
      this.splitCategoryRoute = undefined;
    }
  }

  private hasUnreadNotifications(): boolean {
    if (!this.currentUser) {
      return false;
    }
    return this.currentUser.unreadNotifications > 0 || this.currentUser.unreadHighPriorityNotifications > 0;
  }

  @Builder
  private navDestinationBuilder(name: string, param: Object) {
    if (name === 'topic') {
      NavDestination() {
        TopicDetailView({
          routeParam: param as TopicRouteParam,
          categories: this.categories,
          currentUser: this.currentUser,
          fontScale: this.fontScale,
          embeddedInSplitPane: false,
          canPopInPane: false,
          onBack: () => {
            this.navStack.pop();
          },
          onOpenTopicRoute: (nextParam: TopicRouteParam) => {
            this.pushTopicRoute(nextParam, true);
          },
          onOpenAuthor: (username: string) => {
            this.pushUserRoute(username);
          },
          onOpenWebUrl: (url: string, title: string) => {
            this.openWebBrowse(url, title);
          },
          onPreviewImage: (images: ImageGalleryItem[], initialIndex: number) => {
            this.viewerImages = images;
            this.viewerInitialIndex = initialIndex;
          },
          onRequestLogin: () => {
            this.openLoginSheet();
          },
          onShowToast: (msg: string) => {
            this.showToast(msg);
          }
        })
      }
      .hideTitleBar(true)
      .onDisAppear(() => {
        this.syncPhoneMirrorPop();
      })
    } else if (name === 'category') {
      NavDestination() {
        CategoryTopicsView({
          routeParam: param as CategoryRouteParam,
          categories: this.categories,
          currentUser: this.currentUser,
          fontScale: this.fontScale,
          selectedTopicId: 0,
          paneWidthVp: this.effectiveLayoutWidth(),
          onBack: () => {
            this.navStack.pop();
          },
          onOpenTopic: (topic: TopicSummary) => {
            this.pushTopicSummary(topic);
          },
          onOpenAuthor: (username: string) => {
            this.pushUserRoute(username);
          },
          onOpenCategory: (subParam: CategoryRouteParam) => {
            this.pushCategoryRoute(subParam);
          },
          onRequestLogin: () => {
            this.openLoginSheet();
          }
        })
      }
      .hideTitleBar(true)
      .onDisAppear(() => {
        this.syncPhoneMirrorPop();
      })
    } else if (name === 'user') {
      NavDestination() {
        UserProfileView({
          username: (param as UserRouteParam).username,
          onBack: () => {
            this.navStack.pop();
          },
          onOpenTopicRoute: (tp: TopicRouteParam) => {
            this.pushTopicRoute(tp, true);
          }
        })
      }
      .hideTitleBar(true)
      .onDisAppear(() => {
        this.syncPhoneMirrorPop();
      })
    } else if (name === 'settings_detail') {
      NavDestination() {
        SettingsDetailView({
          section: param as SettingsSectionId,
          currentUser: this.currentUser,
          fontScale: this.fontScale,
          embeddedInSplitPane: false,
          onBack: () => {
            this.navStack.pop();
          },
          onLoginTap: () => {
            this.openLoginSheet();
          },
          onVerifyTap: () => {
            this.openCloudflareVerify();
          },
          onOpenWebUrl: (url: string, title: string) => {
            this.openWebBrowse(url, title);
          },
          onFontScaleChange: (scale: number) => {
            this.fontScale = scale;
            this.showToast('已更新正文字号');
          },
          onLogoutComplete: () => {
            this.currentUser = undefined;
            this.showToast('已退出登录');
          },
          onShowToast: (msg: string) => {
            this.showToast(msg);
          }
        })
      }
      .hideTitleBar(true)
      .onDisAppear(() => {
        this.syncPhoneMirrorPop();
      })
    }
  }

  // Qnews-aligned Floating Dual Vertical Liquid Glass Button-Group Rail (Tablet / Foldable / PC >= 600vp)
  @Builder
  private buildRailButtonItem(item: RailTabItem) {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Column({ space: this.showTabLabels ? 1 : 0 }) {
        Stack({ alignContent: Alignment.TopEnd }) {
          if (item.tabId === 3 && this.currentUser && this.currentUser.avatarUrl.length > 0) {
            Stack({ alignContent: Alignment.Center }) {
              AvatarBadge({
                imageUrl: this.currentUser.avatarUrl,
                username: this.currentUser.username,
                avatarSize: this.showTabLabels ? 20 : 22
              })
            }
            .width(this.showTabLabels ? 22 : 24)
            .height(this.showTabLabels ? 22 : 24)
            .borderRadius(12)
            .border(this.currentTabIndex === 3
              ? { width: 1.5, color: this.accentColor }
              : { width: 0, color: Color.Transparent })
          } else {
            SymbolGlyph(item.symbol)
              .fontSize(this.showTabLabels ? 19 : 20)
              .fontColor([
                this.currentTabIndex === item.tabId
                  ? this.accentColor
                  : $r('app.color.tab_inactive_ink')
              ])
          }

          if (item.tabId === 2 && this.hasUnreadNotifications()) {
            Circle()
              .width(7)
              .height(7)
              .fill($r('app.color.danger'))
              .margin({ top: -1, right: -2 })
          }
        }

        if (this.showTabLabels) {
          Text(item.label)
            .fontSize(10)
            .lineHeight(12)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Center)
            .padding({ left: 2, right: 2 })
            .fontWeight(this.currentTabIndex === item.tabId ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(
              this.currentTabIndex === item.tabId
                ? this.accentColor
                : $r('app.color.tab_inactive_ink')
            )
        }
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width(this.showTabLabels ? 52 : 40)
    .height(this.showTabLabels ? 44 : 38)
    .borderRadius(this.showTabLabels ? 16 : 19)
    .accessibilityText(item.label)
    .backgroundColor(Color.Transparent)
    .onClick(() => {
      this.selectTab(item.tabId);
    })
  }

  // Qnews Top Liquid Glass Button Group: App Logo + Hairline Divider + 首页 / 搜索 / 通知
  @Builder
  private buildTopRailTitle() {
    Column() {
      Column({ space: 2 }) {
        Image(appIconResource(this.appIconPair, this.deviceIsDark, this.appIconMode))
          .width(28)
          .height(28)
          .borderRadius(8)
          .margin({ top: 2, bottom: 4 })
          .onClick(() => {
            this.selectTab(0);
            this.splitCategoryRoute = undefined;
          })

        Row()
          .width(22)
          .height(0.5)
          .backgroundColor($r('app.color.glass_border'))
          .margin({ bottom: 2 })

        ForEach(TOP_RAIL_TABS, (item: RailTabItem) => {
          this.buildRailButtonItem(item)
        }, (item: RailTabItem) => `top_rail_${item.tabId}_${this.currentTabIndex === item.tabId ? 1 : 0}_${this.showTabLabels ? 1 : 0}_${this.accentColor}_${this.deviceIsDark ? 1 : 0}_${this.hasUnreadNotifications() ? 1 : 0}`)
      }
      .width(this.floatingRailPillWidth())
      .padding({ top: 6, bottom: 6, left: 2, right: 2 })
      .borderRadius(this.showTabLabels ? 24 : 23)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Start)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(Color.Transparent)
  }

  // Qnews Bottom Liquid Glass Button Group: 我的 + 设置
  @Builder
  private buildBottomRailTitle() {
    Column() {
      Column({ space: 2 }) {
        ForEach(BOTTOM_RAIL_TABS, (item: RailTabItem) => {
          this.buildRailButtonItem(item)
        }, (item: RailTabItem) => `bot_rail_${item.tabId}_${this.currentTabIndex === item.tabId ? 1 : 0}_${this.showTabLabels ? 1 : 0}_${this.accentColor}_${this.deviceIsDark ? 1 : 0}_${this.currentUser ? this.currentUser.avatarUrl : ''}`)
      }
      .width(this.floatingRailPillWidth())
      .padding({ top: 6, bottom: 6, left: 2, right: 2 })
      .borderRadius(this.showTabLabels ? 24 : 23)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(Color.Transparent)
  }

  @Builder
  private buildFloatingButtonGroupRails() {
    Column() {
      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title(
          {
            builder: this.buildTopRailTitle,
            height: this.floatingTopRailHeight()
          },
          { backgroundColor: Color.Transparent }
        )
        .width(this.floatingRailOuterWidth())
        .height(this.floatingTopRailHeight())
        .backgroundColor(Color.Transparent)
        .clip(false)

      // Floating Circular Accent Compose Button neatly anchored beneath top Liquid Glass capsule
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.plus'))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor([this.accentFg])
      }
      .width(42)
      .height(42)
      .margin({ top: 8 })
      .backgroundColor(this.accentColor)
      .accessibilityText('发帖')
      .onClick(() => {
        this.openComposeAction();
      })

      Blank()
        .hitTestBehavior(HitTestMode.None)

      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title(
          {
            builder: this.buildBottomRailTitle,
            height: this.floatingBottomRailHeight()
          },
          { backgroundColor: Color.Transparent }
        )
        .width(this.floatingRailOuterWidth())
        .height(this.floatingBottomRailHeight())
        .backgroundColor(Color.Transparent)
        .clip(false)
    }
    .width(this.floatingRailOuterWidth())
    .height('100%')
    .padding({
      top: Math.max(16, this.topInset + 8),
      bottom: Math.max(16, this.bottomInset + 10)
    })
    .margin({ left: 10 })
    .alignItems(HorizontalAlign.Center)
    .hitTestBehavior(HitTestMode.Transparent)
    .zIndex(2)
  }

  @Builder
  private activeTabContent(metrics: WorkspaceMetrics) {
    if (metrics.splitMode && this.currentTabIndex === 0 && this.splitCategoryRoute !== undefined) {
      CategoryTopicsView({
        routeParam: this.splitCategoryRoute,
        categories: this.categories,
        currentUser: this.currentUser,
        fontScale: this.fontScale,
        selectedTopicId: this.activeRightTopicId(),
        paneWidthVp: metrics.listPaneWidth,
        onBack: () => {
          this.splitCategoryRoute = undefined;
        },
        onOpenTopic: (topic: TopicSummary) => {
          this.pushTopicSummary(topic);
        },
        onOpenAuthor: (username: string) => {
          this.pushUserRoute(username);
        },
        onOpenCategory: (subParam: CategoryRouteParam) => {
          this.pushCategoryRoute(subParam);
        },
        onRequestLogin: () => {
          this.openLoginSheet();
        }
      })
    } else if (this.currentTabIndex === 0) {
      HomeTab({
        bridgeState: this.bridgeState,
        bridgeStatusMsg: this.bridgeStatusMsg,
        bridgeReadyVersion: this.bridgeReadyVersion,
        categories: this.categories,
        loadingCategories: this.loadingCategories,
        currentUser: this.currentUser,
        fontScale: this.fontScale,
        showExpandSidebar: false,
        hasBottomDock: metrics.showBottomDock,
        showComposeFab: !metrics.showSidebar,
        selectedTopicId: metrics.splitMode ? this.activeRightTopicId() : 0,
        paneWidthVp: metrics.listPaneWidth,
        onRefreshCategories: () => {
          this.refreshCategories();
        },
        onOpenTopic: (topic: TopicSummary) => {
          this.pushTopicSummary(topic);
        },
        onOpenCategory: (param: CategoryRouteParam) => {
          this.pushCategoryRoute(param);
        },
        onOpenAuthor: (username: string) => {
          this.pushUserRoute(username);
        },
        onVerifyTap: () => {
          this.openCloudflareVerify();
        },
        onRetryBridge: () => {
          this.bridge.reload();
        },
        onComposeTap: () => {
          this.openComposeAction();
        },
        onRequestLogin: () => {
          this.openLoginSheet();
        }
      })
    } else if (this.currentTabIndex === 1) {
      SearchTab({
        bridgeState: this.bridgeState,
        categories: this.categories,
        fontScale: this.fontScale,
        showExpandSidebar: false,
        hasBottomDock: metrics.showBottomDock,
        compactPane: metrics.splitMode && metrics.listPaneWidth < 380,
        onOpenTopicRoute: (param: TopicRouteParam) => {
          this.pushTopicRoute(param, false);
        },
        onVerifyTap: () => {
          this.openCloudflareVerify();
        }
      })
    } else if (this.currentTabIndex === 2) {
      NotificationsTab({
        bridgeState: this.bridgeState,
        currentUser: this.currentUser,
        showExpandSidebar: false,
        hasBottomDock: metrics.showBottomDock,
        onLoginTap: () => {
          this.openLoginSheet();
        },
        onOpenTopicRoute: (param: TopicRouteParam) => {
          this.pushTopicRoute(param, false);
        },
        onShowToast: (msg: string) => {
          this.showToast(msg);
        }
      })
    } else if (this.currentTabIndex === 3) {
      MeTab({
        bridgeState: this.bridgeState,
        currentUser: this.currentUser,
        showExpandSidebar: false,
        hasBottomDock: metrics.showBottomDock,
        onLoginTap: () => {
          this.openLoginSheet();
        },
        onVerifyTap: () => {
          this.openCloudflareVerify();
        },
        onOpenSettingsTap: () => {
          this.selectTab(4);
        },
        onOpenWebUrl: (url: string, title: string) => {
          this.openWebBrowse(url, title);
        },
        onOpenTopicRoute: (param: TopicRouteParam) => {
          this.pushTopicRoute(param, false);
        },
        onShowToast: (msg: string) => {
          this.showToast(msg);
        }
      })
    } else {
      SettingsRootView({
        currentUser: this.currentUser,
        fontScale: this.fontScale,
        splitMode: metrics.splitMode,
        selectedSection: this.selectedSettingsSection,
        showExpandSidebar: false,
        hasBottomDock: metrics.showBottomDock,
        onSelectSection: (section: SettingsSectionId) => {
          this.openSettingsSection(section);
        }
      })
    }
  }

  @Builder
  private rightReaderPane() {
    if (this.currentTabIndex === 4) {
      // Qwitter-style split Settings detail pane right next to the Settings list!
      SettingsDetailView({
        section: this.selectedSettingsSection,
        currentUser: this.currentUser,
        fontScale: this.fontScale,
        embeddedInSplitPane: true,
        onBack: () => {},
        onLoginTap: () => {
          this.openLoginSheet();
        },
        onVerifyTap: () => {
          this.openCloudflareVerify();
        },
        onOpenWebUrl: (url: string, title: string) => {
          this.openWebBrowse(url, title);
        },
        onFontScaleChange: (scale: number) => {
          this.fontScale = scale;
          this.showToast('已更新正文字号');
        },
        onLogoutComplete: () => {
          this.currentUser = undefined;
          this.showToast('已退出登录');
        },
        onShowToast: (msg: string) => {
          this.showToast(msg);
        }
      })
    } else if (this.rightPaneUser.length > 0) {
      UserProfileView({
        username: this.rightPaneUser,
        onBack: () => {
          this.handleRightPaneBack();
        },
        onOpenTopicRoute: (tp: TopicRouteParam) => {
          this.pushTopicRoute(tp, true);
        }
      })
    } else if (this.activeRightTopic() !== undefined) {
      TopicDetailView({
        routeParam: this.activeRightTopic()!,
        categories: this.categories,
        currentUser: this.currentUser,
        fontScale: this.fontScale,
        embeddedInSplitPane: true,
        canPopInPane: this.rightPaneTopics.length > 1,
        onBack: () => {
          this.handleRightPaneBack();
        },
        onOpenTopicRoute: (nextParam: TopicRouteParam) => {
          this.pushTopicRoute(nextParam, true);
        },
        onOpenAuthor: (username: string) => {
          this.pushUserRoute(username);
        },
        onOpenWebUrl: (url: string, title: string) => {
          this.openWebBrowse(url, title);
        },
        onPreviewImage: (images: ImageGalleryItem[], initialIndex: number) => {
          this.viewerImages = images;
          this.viewerInitialIndex = initialIndex;
        },
        onRequestLogin: () => {
          this.openLoginSheet();
        },
        onShowToast: (msg: string) => {
          this.showToast(msg);
        }
      })
    } else {
      Column({ space: 14 }) {
        Image(appIconResource(this.appIconPair, this.deviceIsDark, this.appIconMode))
          .width(58)
          .height(58)
          .borderRadius(15)
        Text('美卡论坛 · 阅读窗格')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('点击左侧类别进入板块，或选择任意话题在此直接阅读')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
        Text('自动记忆阅读楼层 · 拖动中缝滑块可自由调节栏宽（双击恢复默认）')
          .fontSize(11.5)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .padding(24)
      .backgroundColor($r('app.color.page_bg'))
    }
  }

  build() {
    Stack() {
      WebSessionOverlay({
        overlayMode: this.overlayMode,
        overlayTitle: this.overlayTitle,
        onClose: () => {
          this.closeWebOverlay();
        },
        onVerifiedOrLoggedIn: (probe: BridgeReadinessResult) => {
          this.handleWebVerifiedOrLoggedIn(probe);
        }
      })

      Navigation(this.navStack) {
        if (this.isSplitMode) {
          Stack({ alignContent: Alignment.TopStart }) {
            Row() {
              // Qnews-aligned left rail lane (seamless surface reserving exact width for floating dual Liquid Glass capsules)
              Column()
                .width(this.workspaceMetrics().sidebarWidth)
                .height('100%')
                .backgroundColor(this.railStripBg())

              ResizableWorkspaceSplit({
                preferredListWidth: this.preferredSplitListWidth,
                fallbackAvailableWidth: Math.max(360, this.effectiveLayoutWidth() - this.workspaceMetrics().sidebarWidth),
                listContent: () => {
                  this.activeTabContent(this.workspaceMetrics());
                },
                readerContent: () => {
                  this.rightReaderPane();
                },
                onWidthSettled: (width: number) => {
                  this.preferredSplitListWidth = width;
                  AppPreferences.setSplitListWidth(width);
                },
                onResetWidth: () => {
                  this.preferredSplitListWidth = 0;
                  AppPreferences.setSplitListWidth(0);
                  this.showToast('已恢复默认栏宽');
                }
              })
                .layoutWeight(1)
                .height('100%')
            }
            .width('100%')
            .height('100%')

            this.buildFloatingButtonGroupRails()
          }
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.page_bg'))
        } else {
          Stack({ alignContent: Alignment.Bottom }) {
            Column() {
              this.activeTabContent(this.workspaceMetrics())
            }
            .width('100%')
            .height('100%')

            FloatingGlassTabDock({
              activeIndex: this.currentTabIndex,
              bottomInset: this.bottomInset,
              hasUnreadDot: this.hasUnreadNotifications(),
              onSelectTab: (tabId: number) => {
                this.selectTab(tabId);
              }
            })
          }
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.page_bg'))
        }
      }
      .mode(NavigationMode.Stack)
      .hideTitleBar(true)
      .navDestination(this.navDestinationBuilder)
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
      .zIndex(10)

      if (this.showComposeModal) {
        ComposeTopicOverlay({
          categories: this.categories,
          onDismiss: () => {
            this.showComposeModal = false;
          },
          onSubmit: async (title: string, body: string, categoryId: number, tags: string[]): Promise<void> => {
            const createdTopicId = await this.api.createTopic(title, body, categoryId, tags);
            this.showComposeModal = false;
            this.showToast('主题已发布');
            if (createdTopicId > 0) {
              this.pushTopicRoute({
                topicId: createdTopicId,
                title: title,
                nearPostNumber: 1
              }, false);
            }
          }
        })
      }

      if (this.viewerImages.length > 0) {
        ImageViewerOverlay({
          images: this.viewerImages,
          initialIndex: this.viewerInitialIndex,
          onDismiss: () => {
            this.viewerImages = [];
            this.viewerInitialIndex = 0;
          },
          onOpenWeb: (url: string) => {
            this.viewerImages = [];
            this.viewerInitialIndex = 0;
            this.openWebBrowse(url, '查看原图');
          }
        })
      }

      if (this.toastMessage.length > 0) {
        Column() {
          Text(this.toastMessage)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .borderRadius(20)
            .backgroundBlurStyle(BlurStyle.COMPONENT_ULTRA_THICK)
            .border({ width: 0.75, color: $r('app.color.glass_border') })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .position({ x: 0, y: this.topInset + 60 })
        .zIndex(120)
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .onAreaChange((_old: Area, now: Area) => {
      const w = Math.round(Number(now.width) || 0);
      if (w > 100 && Math.abs(w - this.liveRootWidth) >= 4) {
        this.liveRootWidth = w;
      }
    })
  }
}
