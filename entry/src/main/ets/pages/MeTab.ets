import { AvatarBadge, EmptyStateView, TrustLevelPill } from '../components/CommonWidgets';
import { headerGlassModifier } from '../components/UscfGlassKit';
import { formatCompactCount, formatRelativeTime } from '../core/DiscourseParsers';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import {
  BridgeState,
  DiscourseNotification,
  DiscourseUser,
  TopicRouteParam,
  USCF_BASE_URL,
  UserActivityItem,
  UserProfileDetail
} from '../model/DiscourseModels';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  DEFAULT_TAB_BAR_HEIGHT,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE,
  STORAGE_TAB_HEIGHT
} from '../service/AppPreferences';
import { UscfApiService } from '../service/UscfApiService';

type MeSectionTab = 'notifications' | 'bookmarks' | 'topics' | 'replies';

// Focused personal workspace: profile stats + notifications / bookmarks / topics / replies.
// All app settings have been organized into the dedicated Qwitter-style SettingsView.
@Component
export struct MeTab {
  @Prop bridgeState: BridgeState = BridgeState.IDLE;
  @Prop @Watch('onUserChanged') currentUser: DiscourseUser | undefined = undefined;
  @Prop showExpandSidebar: boolean = false;
  @Prop hasBottomDock: boolean = true;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;

  onExpandSidebar: () => void = () => {};
  onLoginTap: () => void = () => {};
  onVerifyTap: () => void = () => {};
  onOpenSettingsTap: () => void = () => {};
  onOpenWebUrl: (url: string, title: string) => void = () => {};
  onOpenTopicRoute: (param: TopicRouteParam) => void = () => {};
  onShowToast: (msg: string) => void = () => {};

  @State private activeSection: MeSectionTab = 'bookmarks';
  @State private profile: UserProfileDetail | undefined = undefined;
  @State private notifications: DiscourseNotification[] = [];
  @State private bookmarks: UserActivityItem[] = [];
  @State private myTopics: UserActivityItem[] = [];
  @State private myReplies: UserActivityItem[] = [];
  @State private isLoadingSection: boolean = false;

  private api: UscfApiService = UscfApiService.getInstance();

  aboutToAppear(): void {
    if (this.currentUser) {
      this.loadUserWorkspace();
    }
  }

  onUserChanged(): void {
    if (this.currentUser) {
      this.loadUserWorkspace();
    } else {
      this.profile = undefined;
      this.notifications = [];
      this.bookmarks = [];
      this.myTopics = [];
      this.myReplies = [];
    }
  }

  private async loadUserWorkspace(): Promise<void> {
    if (!this.currentUser || this.bridgeState !== BridgeState.READY) {
      return;
    }
    const username = this.currentUser.username;
    this.api.fetchUserProfile(username).then((p: UserProfileDetail) => {
      this.profile = p;
    }).catch(() => {});
    await this.loadActiveSection();
  }

  private async loadActiveSection(): Promise<void> {
    if (!this.currentUser || this.bridgeState !== BridgeState.READY) {
      return;
    }
    const username = this.currentUser.username;
    this.isLoadingSection = true;
    try {
      if (this.activeSection === 'notifications') {
        this.notifications = await this.api.fetchNotifications();
      } else if (this.activeSection === 'bookmarks') {
        this.bookmarks = await this.api.fetchUserBookmarks(username);
      } else if (this.activeSection === 'topics') {
        this.myTopics = await this.api.fetchUserTopics(username);
      } else {
        this.myReplies = await this.api.fetchUserReplies(username);
      }
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.isLoadingSection = false;
    }
  }

  private async handleMarkAllRead(): Promise<void> {
    try {
      await this.api.markNotificationsRead();
      const updated: DiscourseNotification[] = [];
      for (let i = 0; i < this.notifications.length; i++) {
        const n = this.notifications[i];
        updated.push({
          id: n.id,
          notificationType: n.notificationType,
          read: true,
          createdAt: n.createdAt,
          topicId: n.topicId,
          postNumber: n.postNumber,
          slug: n.slug,
          topicTitle: n.topicTitle,
          actorUsername: n.actorUsername,
          badgeName: n.badgeName,
          summaryText: n.summaryText
        });
      }
      this.notifications = updated;
      this.onShowToast('已全部标记为已读');
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
    }
  }

  private activeActivityList(): UserActivityItem[] {
    if (this.activeSection === 'bookmarks') {
      return this.bookmarks;
    }
    if (this.activeSection === 'topics') {
      return this.myTopics;
    }
    return this.myReplies;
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
        SymbolGlyph($r('sys.symbol.person_fill'))
          .fontSize(15)
          .fontColor([this.accentColor])
        Text(this.currentUser ? this.currentUser.username : '我的')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: 140 })
      }
      .height(38)
      .padding({ left: 13, right: 15 })
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))

      Blank()

      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.gearshape'))
          .fontSize(17)
          .fontColor([$r('app.color.glass_ink')])
      }
      .width(38)
      .height(38)
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
      .onClick(() => {
        this.onOpenSettingsTap();
      })

      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.compass'))
          .fontSize(16)
          .fontColor([$r('app.color.glass_ink')])
      }
      .width(38)
      .height(38)
      .borderRadius(19)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))
      .onClick(() => {
        this.onOpenWebUrl(USCF_BASE_URL, '美卡论坛网页版');
      })
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private sectionTabBtn(label: string, section: MeSectionTab) {
    Text(label)
      .fontSize(12.5)
      .fontWeight(this.activeSection === section ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.activeSection === section ? this.accentFg : $r('app.color.text_secondary'))
      .padding({ left: 11, right: 11, top: 6, bottom: 6 })
      .borderRadius(15)
      .backgroundColor(this.activeSection === section ? this.accentColor : $r('app.color.elevated_bg'))
      .onClick(() => {
        if (this.activeSection !== section) {
          this.activeSection = section;
          this.loadActiveSection();
        }
      })
  }

  @Builder
  private statCell(label: string, val: string) {
    Column({ space: 2 }) {
      Text(val)
        .fontSize(15.5)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column({ space: 14 }) {
          if (!this.currentUser) {
            Column({ space: 12 }) {
              Text('登录美卡论坛')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text('纯本地安全浏览器登录 USCardForum 账号，同步收藏、通知、未读帖子、多表情回应与发帖能力。')
                .fontSize(13)
                .lineHeight(20)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 10 }) {
                Button('登录账号', { type: ButtonType.Capsule })
                  .height(38)
                  .layoutWeight(1)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .backgroundColor(this.accentColor)
                  .fontColor(this.accentFg)
                  .onClick(() => {
                    this.onLoginTap();
                  })

                Button('安全验证', { type: ButtonType.Capsule })
                  .height(38)
                  .layoutWeight(1)
                  .fontSize(13)
                  .backgroundColor($r('app.color.elevated_bg'))
                  .fontColor($r('app.color.text_primary'))
                  .onClick(() => {
                    this.onVerifyTap();
                  })
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(18)
            .borderRadius(18)
            .backgroundColor($r('app.color.group_bg'))
            .border({ width: 0.5, color: $r('app.color.border_subtle') })
          } else {
            Column({ space: 14 }) {
              Row({ space: 12 }) {
                AvatarBadge({
                  imageUrl: this.currentUser.avatarUrl,
                  username: this.currentUser.username,
                  avatarSize: 52
                })
                Column({ space: 4 }) {
                  Row({ space: 8 }) {
                    Text(this.currentUser.name || this.currentUser.username)
                      .fontSize(17)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary'))
                    TrustLevelPill({ trustLevel: this.currentUser.trustLevel })
                  }
                  Text(`@${this.currentUser.username}`)
                    .fontSize(12.5)
                    .fontColor($r('app.color.text_tertiary'))
                  if (this.currentUser.title.length > 0) {
                    Text(this.currentUser.title)
                      .fontSize(12)
                      .fontColor(this.accentColor)
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')

              if (this.profile) {
                Row() {
                  this.statCell('访问天数', formatCompactCount(this.profile.daysVisited))
                  this.statCell('阅读帖子', formatCompactCount(this.profile.postsReadCount))
                  this.statCell('获赞', formatCompactCount(this.profile.likesReceived))
                  this.statCell('主题', formatCompactCount(this.profile.topicCount))
                }
                .width('100%')
                .padding({ top: 10, bottom: 4 })
                .border({ width: { top: 0.5 }, color: $r('app.color.border_subtle') })
              }
            }
            .width('100%')
            .padding(16)
            .borderRadius(18)
            .backgroundColor($r('app.color.group_bg'))
            .border({ width: 0.5, color: $r('app.color.border_subtle') })

            // Personal activity sections
            Column({ space: 10 }) {
              Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
                Row({ space: 6 }) {
                  this.sectionTabBtn('收藏', 'bookmarks')
                  this.sectionTabBtn('主题', 'topics')
                  this.sectionTabBtn('回复', 'replies')
                  this.sectionTabBtn('通知', 'notifications')
                }
                .margin({ right: 8, bottom: 4 })

                if (this.activeSection === 'notifications' && this.notifications.length > 0) {
                  Text('全部已读')
                    .fontSize(12)
                    .fontColor(this.accentColor)
                    .margin({ bottom: 4 })
                    .onClick(() => {
                      this.handleMarkAllRead();
                    })
                }
              }
              .width('100%')

              if (this.isLoadingSection) {
                Row({ space: 8 }) {
                  LoadingProgress().width(20).height(20).color(this.accentColor)
                  Text('正在加载...').fontSize(12).fontColor($r('app.color.text_secondary'))
                }
                .width('100%')
                .justifyContent(FlexAlign.Center)
                .padding(24)
              } else if (this.activeSection === 'notifications') {
                if (this.notifications.length === 0) {
                  EmptyStateView({ title: '暂无新通知', subtitle: '有人回复或赞你时会显示在这里' })
                } else {
                  Column({ space: 8 }) {
                    ForEach(this.notifications.slice(0, 25), (n: DiscourseNotification) => {
                      Row({ space: 10 }) {
                        Circle().width(8).height(8).fill(n.read ? '#00000000' : this.accentColor)
                        Column({ space: 3 }) {
                          Text(n.summaryText)
                            .fontSize(13.5)
                            .fontWeight(n.read ? FontWeight.Normal : FontWeight.Bold)
                            .fontColor($r('app.color.text_primary'))
                            .maxLines(2)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                          Text(formatRelativeTime(n.createdAt))
                            .fontSize(11)
                            .fontColor($r('app.color.text_tertiary'))
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)
                      }
                      .width('100%')
                      .padding(12)
                      .borderRadius(14)
                      .backgroundColor($r('app.color.group_bg'))
                      .border({ width: 0.5, color: $r('app.color.border_subtle') })
                      .onClick(() => {
                        if (n.topicId > 0) {
                          this.onOpenTopicRoute({
                            topicId: n.topicId,
                            title: n.topicTitle,
                            nearPostNumber: n.postNumber
                          });
                        }
                      })
                    }, (n: DiscourseNotification) => `me_notif_${n.id}_${n.read}`)
                  }
                  .width('100%')
                }
              } else {
                if (this.activeActivityList().length === 0) {
                  EmptyStateView({ title: '暂无记录', subtitle: '你发布或收藏的帖子会展示在这里' })
                } else {
                  Column({ space: 8 }) {
                    ForEach(this.activeActivityList().slice(0, 25), (item: UserActivityItem, idx: number) => {
                      Column({ space: 4 }) {
                        Row({ space: 6 }) {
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
                        if (item.excerpt.length > 0) {
                          Text(item.excerpt)
                            .fontSize(12.5)
                            .fontColor($r('app.color.text_secondary'))
                            .maxLines(2)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .width('100%')
                        }
                      }
                      .width('100%')
                      .padding(12)
                      .borderRadius(14)
                      .backgroundColor($r('app.color.group_bg'))
                      .border({ width: 0.5, color: $r('app.color.border_subtle') })
                      .onClick(() => {
                        if (item.topicId > 0) {
                          this.onOpenTopicRoute({
                            topicId: item.topicId,
                            title: item.title,
                            nearPostNumber: item.postNumber
                          });
                        }
                      })
                    }, (item: UserActivityItem, idx: number) => `me_act_${this.activeSection}_${item.topicId}_${item.postNumber}_${idx}`)
                  }
                  .width('100%')
                }
              }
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
