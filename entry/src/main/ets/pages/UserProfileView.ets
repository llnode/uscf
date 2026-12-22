import { AvatarBadge, EmptyStateView, TrustLevelPill } from '../components/CommonWidgets';
import { headerGlassModifier } from '../components/UscfGlassKit';
import { formatCompactCount, formatRelativeTime } from '../core/DiscourseParsers';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { TopicRouteParam, UserActivityItem, UserProfileDetail } from '../model/DiscourseModels';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE
} from '../service/AppPreferences';
import { UscfApiService } from '../service/UscfApiService';

@Component
export struct UserProfileView {
  @Prop @Watch('onUsernameChanged') username: string = '';
  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;

  onBack: () => void = () => {};
  onOpenTopicRoute: (param: TopicRouteParam) => void = () => {};

  @State private profile: UserProfileDetail | undefined = undefined;
  @State private isLoading: boolean = true;
  @State private errorMsg: string = '';
  @State private activeTab: 'topics' | 'replies' = 'topics';

  private api: UscfApiService = UscfApiService.getInstance();

  private lastUsername: string = '';

  aboutToAppear(): void {
    this.lastUsername = this.username;
    this.loadProfile();
  }

  onUsernameChanged(): void {
    if (this.username !== this.lastUsername) {
      this.lastUsername = this.username;
      this.loadProfile();
    }
  }

  private async loadProfile(): Promise<void> {
    if (this.username.trim().length === 0) {
      this.errorMsg = '无效用户名';
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    this.errorMsg = '';
    try {
      this.profile = await this.api.fetchUserProfile(this.username);
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      this.isLoading = false;
    }
  }

  @Builder
  private buildFloatingHeader() {
    Row({ space: 8 }) {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor([$r('app.color.glass_ink')])
      }
      .width(40)
      .height(40)
      .borderRadius(20)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
      .onClick(() => {
        this.onBack();
      })

      Row({ space: 6 }) {
        Text(`@${this.username}`)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .height(40)
      .padding({ left: 14, right: 14 })
      .borderRadius(20)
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
  private metricBox(label: string, val: string) {
    Column({ space: 2 }) {
      Text(val)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 8, bottom: 8 })
  }

  private displayedItems(): UserActivityItem[] {
    if (!this.profile) {
      return [];
    }
    return this.activeTab === 'topics' ? this.profile.recentTopics : this.profile.recentReplies;
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.isLoading) {
        Column({ space: 10 }) {
          LoadingProgress().width(34).height(34).color(this.accentColor)
          Text('正在加载用户资料...').fontSize(13).fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (!this.profile) {
        Column() {
          Column().height(this.topInset + 56)
          EmptyStateView({
            title: '无法加载用户资料',
            subtitle: this.errorMsg,
            actionLabel: '重试',
            onAction: () => {
              this.loadProfile();
            }
          })
        }
        .width('100%')
        .height('100%')
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Column({ space: 12 }) {
              Row({ space: 14 }) {
                AvatarBadge({
                  imageUrl: this.profile.avatarUrl,
                  username: this.profile.username,
                  avatarSize: 60
                })
                Column({ space: 4 }) {
                  Row({ space: 8 }) {
                    Text(this.profile.name || this.profile.username)
                      .fontSize(18)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    TrustLevelPill({ trustLevel: this.profile.trustLevel })
                  }
                  Text(`@${this.profile.username}`)
                    .fontSize(13)
                    .fontColor($r('app.color.text_tertiary'))
                  if (this.profile.title.length > 0) {
                    Text(this.profile.title)
                      .fontSize(12)
                      .fontColor(this.accentColor)
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              if (this.profile.bio.length > 0) {
                Text(this.profile.bio)
                  .fontSize(13)
                  .lineHeight(20)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')
              }

              Row() {
                this.metricBox('访问天数', formatCompactCount(this.profile.daysVisited))
                this.metricBox('阅读帖子', formatCompactCount(this.profile.postsReadCount))
                this.metricBox('获赞', formatCompactCount(this.profile.likesReceived))
                this.metricBox('送赞', formatCompactCount(this.profile.likesGiven))
              }
              .width('100%')
              .border({ width: { top: 0.5 }, color: $r('app.color.border_subtle') })
            }
            .width('100%')
            .padding(16)
            .borderRadius(18)
            .backgroundColor($r('app.color.group_bg'))
            .border({ width: 0.5, color: $r('app.color.border_subtle') })

            Row({ space: 8 }) {
              Text(`热门主题 (${this.profile.recentTopics.length})`)
                .fontSize(13)
                .fontWeight(this.activeTab === 'topics' ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.activeTab === 'topics' ? this.accentFg : $r('app.color.text_secondary'))
                .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                .borderRadius(16)
                .backgroundColor(this.activeTab === 'topics' ? this.accentColor : $r('app.color.elevated_bg'))
                .onClick(() => {
                  this.activeTab = 'topics';
                })

              Text(`近期回复 (${this.profile.recentReplies.length})`)
                .fontSize(13)
                .fontWeight(this.activeTab === 'replies' ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.activeTab === 'replies' ? this.accentFg : $r('app.color.text_secondary'))
                .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                .borderRadius(16)
                .backgroundColor(this.activeTab === 'replies' ? this.accentColor : $r('app.color.elevated_bg'))
                .onClick(() => {
                  this.activeTab = 'replies';
                })
            }
            .width('100%')

            if (this.displayedItems().length === 0) {
              EmptyStateView({ title: '暂无公开记录', subtitle: '该用户可能隐藏了个人资料或暂无动态' })
            } else {
              Column({ space: 8 }) {
                ForEach(this.displayedItems(), (item: UserActivityItem, idx: number) => {
                  Row({ space: 8 }) {
                    Text(item.title)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                    Text(formatRelativeTime(item.createdAt))
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .width('100%')
                  .padding(14)
                  .borderRadius(14)
                  .backgroundColor($r('app.color.group_bg'))
                  .border({ width: 0.5, color: $r('app.color.border_subtle') })
                  .onClick(() => {
                    this.onOpenTopicRoute({
                      topicId: item.topicId,
                      title: item.title,
                      nearPostNumber: item.postNumber
                    });
                  })
                }, (item: UserActivityItem, idx: number) => `up_${this.activeTab}_${item.topicId}_${item.postNumber}_${idx}`)
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: this.topInset + 60, bottom: this.bottomInset + 28 })
        }
        .align(Alignment.TopStart)
        .width('100%')
        .height('100%')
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
