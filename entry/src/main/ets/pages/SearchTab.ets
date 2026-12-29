import { AvatarBadge, CategoryPill, EmptyStateView } from '../components/CommonWidgets';
import { headerGlassModifier } from '../components/UscfGlassKit';
import { formatRelativeTime } from '../core/DiscourseParsers';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { BridgeState, DiscourseCategory, SearchHit, TopicRouteParam } from '../model/DiscourseModels';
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
import { BasicDataSource, findCategoryById } from '../state/AppStore';

const QUICK_SEARCH_TAGS: string[] = [
  'Chase 5/24',
  'Amex 白金',
  '开卡奖励',
  '机票里程',
  'Hyatt',
  'in:title order:latest'
];

@Component
export struct SearchTab {
  @Prop bridgeState: BridgeState = BridgeState.IDLE;
  @Prop categories: DiscourseCategory[] = [];
  @Prop fontScale: number = 1.0;
  @Prop showExpandSidebar: boolean = false;
  @Prop hasBottomDock: boolean = true;
  @Prop compactPane: boolean = false;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;

  onExpandSidebar: () => void = () => {};
  onOpenTopicRoute: (param: TopicRouteParam) => void = () => {};
  onVerifyTap: () => void = () => {};

  @State private queryText: string = '';
  @State private history: string[] = [];
  @State private hitCount: number = 0;
  @State private hasMore: boolean = false;
  @State private currentPage: number = 1;
  @State private isSearching: boolean = false;
  @State private searchedOnce: boolean = false;
  @State private errorMsg: string = '';

  private api: UscfApiService = UscfApiService.getInstance();
  private hitSource: BasicDataSource<SearchHit> = new BasicDataSource<SearchHit>();

  aboutToAppear(): void {
    this.history = AppPreferences.getSearchHistory();
  }

  private async runSearch(reset: boolean): Promise<void> {
    const clean = this.queryText.trim();
    if (clean.length === 0) {
      return;
    }
    if (this.bridgeState !== BridgeState.READY) {
      this.errorMsg = '请先等待连接就绪或完成 Cloudflare 验证';
      return;
    }
    if (this.isSearching) {
      return;
    }
    const targetPage = reset ? 1 : this.currentPage + 1;
    this.isSearching = true;
    this.errorMsg = '';
    if (reset) {
      this.history = AppPreferences.addSearchHistory(clean);
    }

    try {
      const res = await this.api.search(clean, targetPage);
      if (reset) {
        this.hitSource.setData(res.hits);
      } else {
        this.hitSource.appendData(res.hits);
      }
      this.hitCount = this.hitSource.totalCount();
      this.currentPage = targetPage;
      this.hasMore = res.hasMore;
      this.searchedOnce = true;
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      this.isSearching = false;
    }
  }

  private triggerQuickQuery(q: string): void {
    this.queryText = q;
    this.runSearch(true);
  }

  @Builder
  private buildFloatingSearchHeader() {
    Row({ space: 8 }) {
      if (this.showExpandSidebar) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.line_3_horizontal'))
            .fontSize(18)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(42)
        .height(42)
        .borderRadius(21)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onExpandSidebar();
        })
      }

      // Soft matched-hue status-bar fade mask
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.page_bg'), 0.0], [$r('app.color.page_bg'), 0.58], [$r('app.color.page_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Search Bar Capsule
      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(16)
          .fontColor([$r('app.color.text_tertiary')])
          .margin({ left: 10 })

        TextInput({ placeholder: this.compactPane ? '搜索帖子 / @用户' : '搜索美卡论坛 (关键词 / in:title / @用户)', text: this.queryText })
          .layoutWeight(1)
          .height(38)
          .fontSize(this.compactPane ? 13 : 14)
          .backgroundColor(Color.Transparent)
          .fontColor($r('app.color.glass_ink'))
          .enterKeyType(EnterKeyType.Search)
          .onChange((val: string) => {
            this.queryText = val;
          })
          .onSubmit(() => {
            this.runSearch(true);
          })

        if (this.queryText.length > 0) {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(12)
              .fontColor([$r('app.color.text_tertiary')])
          }
          .width(26)
          .height(26)
          .backgroundColor($r('app.color.elevated_bg'))
          .onClick(() => {
            this.queryText = '';
            this.searchedOnce = false;
            this.hitSource.setData([]);
            this.hitCount = 0;
          })
        }

        Button(this.isSearching ? '...' : '搜索', { type: ButtonType.Capsule })
          .height(32)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .enabled(!this.isSearching)
          .backgroundColor(this.accentColor)
          .fontColor(this.accentFg)
          .margin({ right: 4 })
          .onClick(() => {
            this.runSearch(true);
          })
      }
      .layoutWeight(1)
      .height(42)
      .borderRadius(21)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (!this.searchedOnce) {
        Scroll() {
          Column({ space: 18 }) {
            if (this.errorMsg.length > 0) {
              Row({ space: 8 }) {
                Text(this.errorMsg)
                  .fontSize(12)
                  .fontColor($r('app.color.danger'))
                  .layoutWeight(1)
                if (this.bridgeState === BridgeState.CHALLENGE_REQUIRED) {
                  Text('去验证')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.accentColor)
                    .onClick(() => {
                      this.onVerifyTap();
                    })
                }
              }
              .width('100%')
            }

            Column({ space: 10 }) {
              Text('常用搜索')
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(QUICK_SEARCH_TAGS, (tag: string) => {
                  Text(tag)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary'))
                    .padding({ left: 13, right: 13, top: 7, bottom: 7 })
                    .margin({ right: 8, bottom: 8 })
                    .borderRadius(16)
                    .backgroundColor($r('app.color.group_bg'))
                    .border({ width: 0.5, color: $r('app.color.border_subtle') })
                    .onClick(() => {
                      this.triggerQuickQuery(tag);
                    })
                }, (tag: string) => `quick_q_${tag}`)
              }
              .width('100%')
            }
            .width('100%')

            if (this.history.length > 0) {
              Column({ space: 10 }) {
                Row() {
                  Text('最近搜索')
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_secondary'))
                  Blank()
                  Text('清空')
                    .fontSize(12)
                    .fontColor($r('app.color.text_tertiary'))
                    .onClick(() => {
                      AppPreferences.clearSearchHistory();
                      this.history = [];
                    })
                }
                .width('100%')

                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(this.history, (item: string) => {
                    Text(item)
                      .fontSize(13)
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                      .margin({ right: 8, bottom: 8 })
                      .borderRadius(16)
                      .backgroundColor($r('app.color.elevated_bg'))
                      .onClick(() => {
                        this.triggerQuickQuery(item);
                      })
                  }, (item: string) => `hist_${item}`)
                }
                .width('100%')
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({
            left: 16,
            right: 16,
            top: this.topInset + 66,
            bottom: this.bottomInset + (this.hasBottomDock ? this.tabHeight + 36 : 28)
          })
        }
        .align(Alignment.TopStart)
        .width('100%')
        .height('100%')
      } else if (this.hitCount === 0 && !this.isSearching) {
        Column() {
          Column().height(this.topInset + 64)
          EmptyStateView({
            title: '没有找到相关帖子',
            subtitle: '试试缩短关键词，或使用 order:latest 检索最新讨论',
            actionLabel: '清除结果',
            onAction: () => {
              this.searchedOnce = false;
              this.queryText = '';
            }
          })
        }
        .width('100%')
        .height('100%')
      } else {
        List({ space: 10 }) {
          ListItem() {
            Column().height(this.topInset + 56)
          }

          LazyForEach(this.hitSource, (hit: SearchHit) => {
            ListItem() {
              Column({ space: 8 }) {
                Row({ space: 6 }) {
                  if (findCategoryById(this.categories, hit.categoryId)) {
                    CategoryPill({
                      categoryName: findCategoryById(this.categories, hit.categoryId)!.name,
                      categoryColor: findCategoryById(this.categories, hit.categoryId)!.color
                    })
                  }
                  Text(`#${hit.postNumber}楼`)
                    .fontSize(11)
                    .fontColor(this.accentColor)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor($r('app.color.surface_tint'))
                  Blank()
                  Text(formatRelativeTime(hit.createdAt))
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                }
                .width('100%')

                Text(hit.topicTitle || `话题 #${hit.topicId}`)
                  .fontSize(Math.round(15.5 * this.fontScale))
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')

                if (hit.blurb.length > 0) {
                  Text(hit.blurb)
                    .fontSize(Math.round(13 * this.fontScale))
                    .lineHeight(Math.round(19 * this.fontScale))
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(3)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                }

                Row({ space: 8 }) {
                  AvatarBadge({
                    imageUrl: hit.avatarUrl,
                    username: hit.username || 'U',
                    avatarSize: 20
                  })
                  Text(hit.username)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                  Blank()
                  if (hit.likeCount > 0) {
                    Text(`赞 ${hit.likeCount}`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                }
                .width('100%')
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 14, bottom: 14 })
              .borderRadius(16)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
              .onClick(() => {
                this.onOpenTopicRoute({
                  topicId: hit.topicId,
                  title: hit.topicTitle,
                  nearPostNumber: hit.postNumber
                });
              })
            }
          }, (hit: SearchHit) => `search_hit_${hit.postId}_${hit.topicId}`)

          ListItem() {
            Row() {
              if (this.hasMore) {
                Button(this.isSearching ? '加载中...' : '加载更多结果', { type: ButtonType.Capsule })
                  .height(34)
                  .fontSize(13)
                  .backgroundColor($r('app.color.elevated_bg'))
                  .fontColor($r('app.color.text_primary'))
                  .onClick(() => {
                    this.runSearch(false);
                  })
              }
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding({ top: 8, bottom: this.bottomInset + (this.hasBottomDock ? this.tabHeight + 36 : 28) })
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: 12, right: 12 })
      }

      // Soft matched-hue status-bar fade mask
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.page_bg'), 0.0], [$r('app.color.page_bg'), 0.58], [$r('app.color.page_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Search Bar
      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title({ builder: this.buildFloatingSearchHeader, height: 48 }, { backgroundColor: Color.Transparent })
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
