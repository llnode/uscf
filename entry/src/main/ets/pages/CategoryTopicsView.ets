import { EmptyStateView } from '../components/CommonWidgets';
import { TiktoqSortPill } from '../components/TiktoqSortPill';
import { TopicCard } from '../components/TopicCard';
import { headerGlassModifier } from '../components/UscfGlassKit';
import { CATEGORY_SORT_SPECS } from '../core/FeedSortPolicy';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import {
  CategoryRouteParam,
  CategorySortType,
  DiscourseCategory,
  DiscourseUser,
  TopicSummary
} from '../model/DiscourseModels';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE
} from '../service/AppPreferences';
import { UscfApiService } from '../service/UscfApiService';
import { BasicDataSource, findCategoryById } from '../state/AppStore';

// Category Topic List with Tiktoq-style right-aligned adaptive Liquid Glass sort pill (最新 / 热门 / 新帖 / 未读 / 榜单).
// Automatically folds overflow options behind a dropdown when the column is narrow, revealing ALL sort modes on tap.
@Component
export struct CategoryTopicsView {
  @Prop @Watch('onRouteChanged') routeParam: CategoryRouteParam = { categoryId: 0, name: '', slug: '', color: '#1D4ED8' };
  @Prop categories: DiscourseCategory[] = [];
  @Prop currentUser: DiscourseUser | undefined = undefined;
  @Prop fontScale: number = 1.0;
  @Prop selectedTopicId: number = 0;
  @Prop paneWidthVp: number = 390;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;

  onBack: () => void = () => {};
  onOpenTopic: (topic: TopicSummary) => void = () => {};
  onOpenAuthor: (username: string) => void = () => {};
  onOpenCategory: (param: CategoryRouteParam) => void = () => {};
  onRequestLogin: () => void = () => {};

  @State private sortMode: CategorySortType = 'latest';
  @State private isLoading: boolean = true;
  @State private isRefreshing: boolean = false;
  @State private isLoadingMore: boolean = false;
  @State private moreTopicsUrl: string = '';
  @State private topicCount: number = 0;
  @State private errorMsg: string = '';

  private lastCategoryId: number = 0;
  private topicSource: BasicDataSource<TopicSummary> = new BasicDataSource<TopicSummary>();
  private api: UscfApiService = UscfApiService.getInstance();

  aboutToAppear(): void {
    this.lastCategoryId = this.routeParam.categoryId;
    this.loadTopics(true);
  }

  onRouteChanged(): void {
    if (this.routeParam.categoryId !== this.lastCategoryId) {
      this.lastCategoryId = this.routeParam.categoryId;
      this.moreTopicsUrl = '';
      this.topicSource.setData([]);
      this.topicCount = 0;
      this.loadTopics(true);
    }
  }

  private getCurrentCategory(): DiscourseCategory | undefined {
    return findCategoryById(this.categories, this.routeParam.categoryId);
  }

  private sortPillAvailableWidth(): number {
    // Reserve room for Back button (38) + Category name pill (~96-130) + gaps/margins
    const leftReserve = this.paneWidthVp < 340 ? 154 : 182;
    return Math.max(92, this.paneWidthVp - leftReserve);
  }

  private async loadTopics(reset: boolean): Promise<void> {
    if ((this.sortMode === 'unread' || this.sortMode === 'new') && !this.currentUser) {
      this.topicSource.setData([]);
      this.topicCount = 0;
      this.errorMsg = '该排序需要登录美卡论坛账号后查看';
      this.isLoading = false;
      this.isRefreshing = false;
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
      const res = await this.api.fetchCategoryTopics(
        this.routeParam.slug,
        this.routeParam.categoryId,
        this.sortMode,
        reset ? '' : this.moreTopicsUrl
      );
      if (reset) {
        this.topicSource.setData(res.topics);
      } else {
        this.topicSource.appendData(res.topics);
      }
      this.topicCount = this.topicSource.totalCount();
      this.moreTopicsUrl = res.moreTopicsUrl;
      this.errorMsg = '';
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      this.isLoading = false;
      this.isRefreshing = false;
      this.isLoadingMore = false;
    }
  }

  @Builder
  private buildFloatingHeader() {
    Row({ space: 6 }) {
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

      Row({ space: 5 }) {
        Circle()
          .width(7)
          .height(7)
          .fill(this.routeParam.color)
        Text(this.routeParam.name || '板块')
          .fontSize(this.paneWidthVp < 340 ? 13 : 14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: this.paneWidthVp < 340 ? 84 : 136 })
      }
      .height(38)
      .padding({ left: 10, right: 11 })
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))

      Blank()

      // Right-aligned Tiktoq-style collapsible Liquid Glass sort group (最新 / 热门 / 新帖 / 未读 / 榜单)
      TiktoqSortPill({
        specs: CATEGORY_SORT_SPECS,
        activeId: this.sortMode,
        availableWidthVp: this.sortPillAvailableWidth(),
        primaryVisibleCap: 4,
        pillHeight: 38,
        onSelect: (id: string) => {
          const next = id as CategorySortType;
          if (this.sortMode !== next) {
            this.sortMode = next;
            this.moreTopicsUrl = '';
            this.topicSource.setData([]);
            this.topicCount = 0;
            this.loadTopics(true);
          }
        }
      })
    }
    .width('100%')
    .height(48)
    .padding({ left: 10, right: 10 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Refresh({ refreshing: $$this.isRefreshing }) {
        if (this.isLoading && this.topicCount === 0) {
          Column({ space: 10 }) {
            LoadingProgress()
              .width(34)
              .height(34)
              .color(this.accentColor)
            Text('正在加载板块帖子...')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        } else if (this.topicCount === 0) {
          Column() {
            Column().height(this.topInset + 56)
            EmptyStateView({
              title: this.errorMsg.length > 0 ? '无法加载帖子' : '该列表暂无帖子',
              subtitle: this.errorMsg || '切换其他排序方式或下拉刷新试试',
              actionLabel: ((this.sortMode === 'unread' || this.sortMode === 'new') && !this.currentUser) ? '去登录' : '重新加载',
              onAction: () => {
                if ((this.sortMode === 'unread' || this.sortMode === 'new') && !this.currentUser) {
                  this.onRequestLogin();
                } else {
                  this.loadTopics(true);
                }
              }
            })
          }
          .width('100%')
          .height('100%')
        } else {
          List({ space: 0 }) {
            ListItem() {
              Column() {
                if (this.getCurrentCategory() && this.getCurrentCategory()!.subcategories.length > 0) {
                  Scroll() {
                    Row({ space: 6 }) {
                      ForEach(this.getCurrentCategory()!.subcategories, (sub: DiscourseCategory) => {
                        Row({ space: 5 }) {
                          Circle().width(6).height(6).fill(sub.color)
                          Text(sub.name)
                            .fontSize(11.5)
                            .fontColor($r('app.color.text_primary'))
                        }
                        .padding({ left: 9, right: 9, top: 5, bottom: 5 })
                        .borderRadius(13)
                        .backgroundColor($r('app.color.elevated_bg'))
                        .onClick(() => {
                          this.onOpenCategory({
                            categoryId: sub.id,
                            name: sub.name,
                            slug: sub.slug,
                            color: sub.color
                          });
                        })
                      }, (sub: DiscourseCategory) => `cat_view_sub_${sub.id}`)
                    }
                    .padding({ left: 10, right: 10 })
                  }
                  .scrollable(ScrollDirection.Horizontal)
                  .scrollBar(BarState.Off)
                  .align(Alignment.Start)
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
            }, (topic: TopicSummary) => `cat_topic_${topic.id}_${topic.postsCount}_${topic.id === this.selectedTopicId}`)

            ListItem() {
              Row() {
                if (this.isLoadingMore) {
                  LoadingProgress().width(18).height(18).color(this.accentColor)
                } else if (this.moreTopicsUrl.length === 0) {
                  Text('— 没有更多帖子 —').fontSize(12).fontColor($r('app.color.text_tertiary'))
                }
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding({ top: 12, bottom: this.bottomInset + 28 })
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

      // Matched-hue status-bar fade mask (zero gray halo!)
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.card_bg'), 0.0], [$r('app.color.card_bg'), 0.58], [$r('app.color.card_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Top Header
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
    .backgroundColor($r('app.color.card_bg'))
  }
}
