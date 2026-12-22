import { BridgeStatusBanner, EmptyStateView } from '../components/CommonWidgets';
import { TiktoqSortPill } from '../components/TiktoqSortPill';
import { TopicCard } from '../components/TopicCard';
import {
  createMenuGlassMaterial,
  headerGlassModifier,
  isSystemGlassSupported,
  LiquidGlassFab
} from '../components/UscfGlassKit';
import { AppLogger } from '../core/AppLogger';
import { formatCompactCount } from '../core/DiscourseParsers';
import { HOME_SORT_SPECS } from '../core/FeedSortPolicy';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import {
  BridgeState,
  CategoryRouteParam,
  DiscourseCategory,
  DiscourseUser,
  FeedTabType,
  HomeViewMode,
  TopicSummary,
  TopPeriodType
} from '../model/DiscourseModels';
import {
  AppPreferences,
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  DEFAULT_TAB_BAR_HEIGHT,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE,
  STORAGE_TAB_HEIGHT
} from '../service/AppPreferences';
import { UscfApiService } from '../service/UscfApiService';
import { WebApiBridge } from '../service/WebApiBridge';
import { BasicDataSource, findCategoryById } from '../state/AppStore';

// USCardForum Home:
// - Matches www.uscardforum.com by defaulting to 类别 (Categories directory) with every category listed below.
// - Tapping any category opens that category's topic list (with Tiktoq-style 最新/热门/新帖/未读 right-side pill).
// - Right side of Home top bar also hosts the Tiktoq-style collapsible Liquid Glass pill (类别 / 最新 / 热门 / 新帖 / 未读 / 榜单)
//   so users can jump directly into global feeds anytime, collapsing cleanly when space is narrow.
@Component
export struct HomeTab {
  @Prop @Watch('onBridgeReadyBump') bridgeState: BridgeState = BridgeState.IDLE;
  @Prop bridgeStatusMsg: string = '';
  @Prop @Watch('onBridgeReadyBump') bridgeReadyVersion: number = 0;
  @Prop categories: DiscourseCategory[] = [];
  @Prop loadingCategories: boolean = false;
  @Prop @Watch('onUserChanged') currentUser: DiscourseUser | undefined = undefined;
  @Prop fontScale: number = 1.0;
  @Prop showExpandSidebar: boolean = false;
  @Prop hasBottomDock: boolean = true;
  @Prop showComposeFab: boolean = true;
  @Prop selectedTopicId: number = 0;
  @Prop paneWidthVp: number = 390;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;

  onExpandSidebar: () => void = () => {};
  onRefreshCategories: () => void = () => {};
  onOpenTopic: (topic: TopicSummary) => void = () => {};
  onOpenCategory: (param: CategoryRouteParam) => void = () => {};
  onOpenAuthor: (username: string) => void = () => {};
  onVerifyTap: () => void = () => {};
  onRetryBridge: () => void = () => {};
  onComposeTap: () => void = () => {};
  onRequestLogin: () => void = () => {};

  @State private activeMode: HomeViewMode = 'categories';
  @State private topPeriod: TopPeriodType = 'weekly';
  @State private isLoading: boolean = false;
  @State private isRefreshing: boolean = false;
  @State private isLoadingMore: boolean = false;
  @State private moreTopicsUrl: string = '';
  @State private errorMsg: string = '';
  @State private topicCount: number = 0;

  private topicSource: BasicDataSource<TopicSummary> = new BasicDataSource<TopicSummary>();
  private api: UscfApiService = UscfApiService.getInstance();

  private isBridgeReady(): boolean {
    return this.bridgeState === BridgeState.READY || WebApiBridge.getInstance().getState() === BridgeState.READY;
  }

  aboutToAppear(): void {
    this.activeMode = AppPreferences.getDefaultHomeMode() === 'latest' ? 'latest' : 'categories';
    if (this.isBridgeReady() && this.activeMode !== 'categories') {
      this.loadTopics(true);
    }
  }

  onBridgeReadyBump(): void {
    if (this.isBridgeReady() && this.activeMode !== 'categories' && this.topicCount === 0 && !this.isLoading) {
      AppLogger.info(`HomeTab triggering initial loadTopics on ready v=${this.bridgeReadyVersion}`);
      this.loadTopics(true);
    }
  }

  onUserChanged(): void {
    if (this.isBridgeReady() && this.currentUser && (this.activeMode === 'unread' || this.activeMode === 'new')) {
      this.loadTopics(true);
    }
  }

  private async loadTopics(reset: boolean): Promise<void> {
    if (!this.isBridgeReady() || this.activeMode === 'categories') {
      this.isRefreshing = false;
      this.isLoading = false;
      return;
    }
    const feedTab: FeedTabType = this.activeMode as FeedTabType;
    if ((feedTab === 'unread' || feedTab === 'new') && !this.currentUser) {
      this.topicSource.setData([]);
      this.topicCount = 0;
      this.errorMsg = '该列表需要登录美卡论坛账号后查看';
      this.isRefreshing = false;
      this.isLoading = false;
      return;
    }
    if (reset) {
      this.isLoading = this.topicCount === 0;
      this.errorMsg = '';
    } else {
      if (this.isLoadingMore || this.moreTopicsUrl.length === 0) {
        return;
      }
      this.isLoadingMore = true;
    }

    try {
      const result = await this.api.fetchTopicList(
        feedTab,
        this.topPeriod,
        reset ? '' : this.moreTopicsUrl
      );
      if (reset) {
        this.topicSource.setData(result.topics);
      } else {
        this.topicSource.appendData(result.topics);
      }
      this.topicCount = this.topicSource.totalCount();
      this.moreTopicsUrl = result.moreTopicsUrl;
      this.errorMsg = '';
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      this.isLoading = false;
      this.isRefreshing = false;
      this.isLoadingMore = false;
    }
  }

  private selectMode(modeId: string): void {
    const next = modeId as HomeViewMode;
    if (this.activeMode === next) {
      return;
    }
    this.activeMode = next;
    if (next === 'categories') {
      if (this.categories.length === 0) {
        this.onRefreshCategories();
      }
      return;
    }
    this.moreTopicsUrl = '';
    this.topicSource.setData([]);
    this.topicCount = 0;
    this.loadTopics(true);
  }

  private selectPeriod(period: TopPeriodType): void {
    if (this.topPeriod === period) {
      return;
    }
    this.topPeriod = period;
    this.moreTopicsUrl = '';
    this.loadTopics(true);
  }

  private periodLabel(): string {
    if (this.topPeriod === 'daily') {
      return '今日';
    }
    if (this.topPeriod === 'weekly') {
      return '本周';
    }
    if (this.topPeriod === 'monthly') {
      return '本月';
    }
    if (this.topPeriod === 'yearly') {
      return '年度';
    }
    return '总榜';
  }

  private bottomListPadding(): number {
    return this.bottomInset + (this.hasBottomDock ? this.tabHeight + 36 : 26);
  }

  private sortPillAvailableWidth(): number {
    const leftTitleReserve = this.paneWidthVp < 320 ? 78 : 100;
    const expandReserve = this.showExpandSidebar ? 46 : 0;
    return Math.max(120, this.paneWidthVp - leftTitleReserve - expandReserve - 24);
  }

  @Builder
  private buildPeriodMenu() {
    Menu() {
      MenuItem({ content: '今日热门' }).onClick(() => { this.selectPeriod('daily'); })
      MenuItem({ content: '本周热门' }).onClick(() => { this.selectPeriod('weekly'); })
      MenuItem({ content: '本月热门' }).onClick(() => { this.selectPeriod('monthly'); })
      MenuItem({ content: '年度热门' }).onClick(() => { this.selectPeriod('yearly'); })
      MenuItem({ content: '历史总榜' }).onClick(() => { this.selectPeriod('all'); })
    }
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

      // Left Brand / Section Liquid Glass Title Pill
      Row({ space: 5 }) {
        SymbolGlyph(this.activeMode === 'categories' ? $r('sys.symbol.square_grid_2x2') : $r('sys.symbol.house_fill'))
          .fontSize(14)
          .fontColor([this.accentColor])
        Text(this.paneWidthVp < 310 ? (this.activeMode === 'categories' ? '类别' : '首页') : '美卡论坛')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
          .maxLines(1)
      }
      .height(38)
      .padding({ left: 11, right: 12 })
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
      .onClick(() => {
        if (this.activeMode !== 'categories') {
          this.selectMode('categories');
        } else {
          this.onRefreshCategories();
        }
      })

      Blank()

      // Right Tiktoq-style Collapsible Liquid Glass Mode Group (类别 / 最新 / 热门 / 新帖 / 未读 / 榜单)
      TiktoqSortPill({
        specs: HOME_SORT_SPECS,
        activeId: this.activeMode,
        availableWidthVp: this.sortPillAvailableWidth(),
        primaryVisibleCap: 4,
        pillHeight: 38,
        onSelect: (id: string) => {
          this.selectMode(id);
        }
      })
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: 10 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private buildCategoriesDirectory() {
    if (this.loadingCategories && this.categories.length === 0) {
      Column({ space: 12 }) {
        LoadingProgress()
          .width(34)
          .height(34)
          .color(this.accentColor)
        Text('正在加载美卡论坛类别...')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else if (this.categories.length === 0) {
      Scroll() {
        Column() {
          Column().height(this.topInset + 56)
          BridgeStatusBanner({
            bridgeState: this.bridgeState,
            statusMessage: this.bridgeStatusMsg,
            onVerifyTap: this.onVerifyTap,
            onRetryTap: this.onRetryBridge
          })
          EmptyStateView({
            title: this.bridgeState === BridgeState.CHALLENGE_REQUIRED ? '等待安全验证' : '正在加载论坛类别',
            subtitle: this.bridgeState === BridgeState.CHALLENGE_REQUIRED
              ? '美卡论坛启用了 Cloudflare 防护，请点击下方按钮完成验证'
              : '点击下方按钮重新获取类别目录',
            actionLabel: this.bridgeState === BridgeState.CHALLENGE_REQUIRED ? '完成 Cloudflare 验证' : '重新加载',
            onAction: () => {
              if (this.bridgeState === BridgeState.CHALLENGE_REQUIRED) {
                this.onVerifyTap();
              } else if (this.bridgeState !== BridgeState.READY) {
                this.onRetryBridge();
              } else {
                this.onRefreshCategories();
              }
            }
          })
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .width('100%')
      .height('100%')
    } else {
      List({ space: 0 }) {
        ListItem() {
          Column({ space: 6 }) {
            BridgeStatusBanner({
              bridgeState: this.bridgeState,
              statusMessage: this.bridgeStatusMsg,
              onVerifyTap: this.onVerifyTap,
              onRetryTap: this.onRetryBridge
            })
            Row() {
              Text('全部类别')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_tertiary'))
              Blank()
              Text(`${this.categories.length} 个主板块`)
                .fontSize(11.5)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 4, bottom: 6 })
          }
          .width('100%')
          .padding({ top: this.topInset + 56 })
          .backgroundColor($r('app.color.card_bg'))
        }

        ForEach(this.categories, (cat: DiscourseCategory) => {
          ListItem() {
            Column() {
              Column({ space: 7 }) {
                Row({ space: 10 }) {
                  Column()
                    .width(4.5)
                    .height(34)
                    .borderRadius(3)
                    .backgroundColor(cat.color)

                  Column({ space: 2 }) {
                    Row({ space: 6 }) {
                      Text(cat.name)
                        .fontSize(Math.round(15 * this.fontScale))
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                      Text(`${formatCompactCount(cat.topicCount)} 帖`)
                        .fontSize(11.5)
                        .fontColor($r('app.color.text_tertiary'))
                        .flexShrink(0)
                      SymbolGlyph($r('sys.symbol.chevron_right'))
                        .fontSize(13)
                        .fontColor([$r('app.color.text_tertiary')])
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)

                    if (cat.description.length > 0) {
                      Text(cat.description)
                        .fontSize(12)
                        .lineHeight(17)
                        .fontColor($r('app.color.text_secondary'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)

                if (cat.subcategories.length > 0) {
                  Flex({ wrap: FlexWrap.Wrap }) {
                    ForEach(cat.subcategories, (sub: DiscourseCategory) => {
                      Row({ space: 4 }) {
                        Circle()
                          .width(6)
                          .height(6)
                          .fill(sub.color)
                        Text(sub.name)
                          .fontSize(11.5)
                          .fontColor($r('app.color.text_secondary'))
                      }
                      .padding({ left: 8, right: 8, top: 3.5, bottom: 3.5 })
                      .margin({ right: 6, top: 4 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.elevated_bg'))
                      .onClick(() => {
                        this.onOpenCategory({
                          categoryId: sub.id,
                          name: sub.name,
                          slug: sub.slug,
                          color: sub.color
                        });
                      })
                    }, (sub: DiscourseCategory) => `home_subcat_${sub.id}`)
                  }
                  .width('100%')
                  .padding({ left: 14 })
                }
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 10, bottom: 10 })
              .backgroundColor($r('app.color.card_bg'))
              .onClick(() => {
                this.onOpenCategory({
                  categoryId: cat.id,
                  name: cat.name,
                  slug: cat.slug,
                  color: cat.color
                });
              })

              Divider()
                .strokeWidth(0.5)
                .color($r('app.color.border_subtle'))
                .margin({ left: 26, right: 12 })
            }
            .width('100%')
          }
        }, (cat: DiscourseCategory) => `home_cat_dir_${cat.id}_${cat.topicCount}`)

        ListItem() {
          Column().height(this.bottomListPadding())
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.card_bg'))
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.activeMode === 'categories') {
        Refresh({ refreshing: $$this.isRefreshing }) {
          this.buildCategoriesDirectory()
        }
        .onRefreshing(() => {
          this.onRefreshCategories();
          setTimeout(() => {
            this.isRefreshing = false;
          }, 700);
        })
        .width('100%')
        .height('100%')
      } else {
        Refresh({ refreshing: $$this.isRefreshing }) {
          if (this.isLoading && this.topicCount === 0) {
            Column({ space: 12 }) {
              LoadingProgress()
                .width(36)
                .height(36)
                .color(this.accentColor)
              Text('正在加载帖子...')
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
          } else if (this.topicCount === 0) {
            Scroll() {
              Column() {
                Column().height(this.topInset + 56)
                BridgeStatusBanner({
                  bridgeState: this.bridgeState,
                  statusMessage: this.bridgeStatusMsg,
                  onVerifyTap: this.onVerifyTap,
                  onRetryTap: this.onRetryBridge
                })
                EmptyStateView({
                  title: this.errorMsg.length > 0 ? '无法加载帖子' : (
                    this.bridgeState === BridgeState.CHALLENGE_REQUIRED ? '等待安全验证' : '暂无内容'
                  ),
                  subtitle: this.errorMsg.length > 0
                    ? this.errorMsg
                    : (this.bridgeState === BridgeState.CHALLENGE_REQUIRED
                      ? '美卡论坛启用了 Cloudflare 防护，请点击下方按钮完成验证'
                      : '下拉刷新或稍后再试'),
                  actionLabel: this.bridgeState === BridgeState.CHALLENGE_REQUIRED
                    ? '完成 Cloudflare 验证'
                    : ((this.activeMode === 'unread' || this.activeMode === 'new') && !this.currentUser ? '去登录' : '重新加载'),
                  onAction: () => {
                    if (this.bridgeState === BridgeState.CHALLENGE_REQUIRED) {
                      this.onVerifyTap();
                    } else if ((this.activeMode === 'unread' || this.activeMode === 'new') && !this.currentUser) {
                      this.onRequestLogin();
                    } else if (this.bridgeState !== BridgeState.READY) {
                      this.onRetryBridge();
                    } else {
                      this.loadTopics(true);
                    }
                  }
                })
              }
              .width('100%')
            }
            .align(Alignment.TopStart)
            .width('100%')
            .height('100%')
          } else {
            List({ space: 0 }) {
              ListItem() {
                Column({ space: 6 }) {
                  BridgeStatusBanner({
                    bridgeState: this.bridgeState,
                    statusMessage: this.bridgeStatusMsg,
                    onVerifyTap: this.onVerifyTap,
                    onRetryTap: this.onRetryBridge
                  })

                  if (this.activeMode === 'top') {
                    Row({ space: 8 }) {
                      Text('榜单周期')
                        .fontSize(12)
                        .fontColor($r('app.color.text_tertiary'))
                      Row({ space: 3 }) {
                        Text(this.periodLabel())
                          .fontSize(12)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(this.accentColor)
                        SymbolGlyph($r('sys.symbol.chevron_down'))
                          .fontSize(11)
                          .fontColor([this.accentColor])
                      }
                      .padding({ left: 10, right: 8, top: 4, bottom: 4 })
                      .borderRadius(12)
                      .backgroundColor($r('app.color.surface_tint'))
                      .bindMenu(
                        this.buildPeriodMenu(),
                        isSystemGlassSupported() ? { systemMaterial: createMenuGlassMaterial() } : undefined
                      )
                      Blank()
                    }
                    .width('100%')
                    .padding({ left: 12, right: 12 })
                  }

                  if (this.categories.length > 0) {
                    Scroll() {
                      Row({ space: 6 }) {
                        ForEach(this.categories.slice(0, 14), (cat: DiscourseCategory) => {
                          Row({ space: 4 }) {
                            Circle()
                              .width(6)
                              .height(6)
                              .fill(cat.color)
                            Text(cat.name)
                              .fontSize(11.5)
                              .fontWeight(FontWeight.Medium)
                              .fontColor($r('app.color.text_secondary'))
                          }
                          .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                          .borderRadius(13)
                          .backgroundColor($r('app.color.elevated_bg'))
                          .onClick(() => {
                            this.onOpenCategory({
                              categoryId: cat.id,
                              name: cat.name,
                              slug: cat.slug,
                              color: cat.color
                            });
                          })
                        }, (cat: DiscourseCategory) => `quick_cat_${cat.id}`)
                      }
                      .padding({ left: 10, right: 10 })
                    }
                    .scrollable(ScrollDirection.Horizontal)
                    .scrollBar(BarState.Off)
                    .width('100%')
                  }
                }
                .width('100%')
                .padding({ top: this.topInset + 56, bottom: 8 })
                .backgroundColor($r('app.color.card_bg'))
                .border({ width: { bottom: 0.5 }, color: $r('app.color.border_subtle') })
              }

              LazyForEach(this.topicSource, (topic: TopicSummary) => {
                ListItem() {
                  TopicCard({
                    topic: topic,
                    category: findCategoryById(this.categories, topic.categoryId),
                    fontScale: this.fontScale,
                    isSelected: this.selectedTopicId > 0 && topic.id === this.selectedTopicId,
                    showDivider: true,
                    onSelect: this.onOpenTopic,
                    onAuthorTap: this.onOpenAuthor
                  })
                }
              }, (topic: TopicSummary) => `home_topic_${topic.id}_${topic.postsCount}_${topic.bumpedAt}_${topic.id === this.selectedTopicId}`)

              ListItem() {
                Row({ space: 8 }) {
                  if (this.isLoadingMore) {
                    LoadingProgress()
                      .width(18)
                      .height(18)
                      .color(this.accentColor)
                    Text('正在加载更多...')
                      .fontSize(12)
                      .fontColor($r('app.color.text_tertiary'))
                  } else if (this.moreTopicsUrl.length > 0) {
                    Text('点击加载更多')
                      .fontSize(12)
                      .fontColor(this.accentColor)
                      .onClick(() => {
                        this.loadTopics(false);
                      })
                  } else {
                    Text('— 已经到底了 —')
                      .fontSize(12)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                }
                .width('100%')
                .justifyContent(FlexAlign.Center)
                .padding({ top: 14, bottom: this.bottomListPadding() })
              }
            }
            .width('100%')
            .height('100%')
            .backgroundColor($r('app.color.card_bg'))
            .onReachEnd(() => {
              if (this.moreTopicsUrl.length > 0 && !this.isLoadingMore) {
                this.loadTopics(false);
              }
            })
          }
        }
        .onRefreshing(() => {
          this.loadTopics(true);
        })
        .width('100%')
        .height('100%')
      }

      // Clean matched-hue status-bar fade mask (zero gray halo!)
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.card_bg'), 0.0], [$r('app.color.card_bg'), 0.58], [$r('app.color.card_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Transparent Liquid Glass Header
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

      // Floating Liquid Glass '+' Compose Button (shown on Phone / collapsed sidebar; wide rail has Qwitter Compose button)
      if (this.showComposeFab && this.bridgeState === BridgeState.READY) {
        Row() {
          Blank()
          LiquidGlassFab({
            diameter: 50,
            onTap: () => {
              if (!this.currentUser) {
                this.onRequestLogin();
              } else {
                this.onComposeTap();
              }
            }
          })
        }
        .width('100%')
        .padding({ right: 16 })
        .position({ x: 0, y: '100%' })
        .translate({ y: -(this.bottomInset + (this.hasBottomDock ? this.tabHeight + 24 : 20) + 50) })
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.card_bg'))
  }
}
