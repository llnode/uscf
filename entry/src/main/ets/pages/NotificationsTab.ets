import { EmptyStateView } from '../components/CommonWidgets';
import { headerGlassModifier } from '../components/UscfGlassKit';
import { formatRelativeTime } from '../core/DiscourseParsers';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { BridgeState, DiscourseNotification, DiscourseUser, TopicRouteParam } from '../model/DiscourseModels';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  DEFAULT_TAB_BAR_HEIGHT,
  STORAGE_ACCENT_COLOR,
  STORAGE_GLASS_STYLE,
  STORAGE_TAB_HEIGHT
} from '../service/AppPreferences';
import { UscfApiService } from '../service/UscfApiService';

// Dedicated Notifications tab hosted in the Qwitter-style left rail.
@Component
export struct NotificationsTab {
  @Prop bridgeState: BridgeState = BridgeState.IDLE;
  @Prop @Watch('onUserChanged') currentUser: DiscourseUser | undefined = undefined;
  @Prop showExpandSidebar: boolean = false;
  @Prop hasBottomDock: boolean = true;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;

  onExpandSidebar: () => void = () => {};
  onLoginTap: () => void = () => {};
  onOpenTopicRoute: (param: TopicRouteParam) => void = () => {};
  onShowToast: (msg: string) => void = () => {};

  @State private notifications: DiscourseNotification[] = [];
  @State private isLoading: boolean = false;
  @State private isRefreshing: boolean = false;

  private api: UscfApiService = UscfApiService.getInstance();

  aboutToAppear(): void {
    this.loadNotifications();
  }

  onUserChanged(): void {
    this.loadNotifications();
  }

  private async loadNotifications(): Promise<void> {
    if (!this.currentUser || this.bridgeState !== BridgeState.READY) {
      this.notifications = [];
      this.isRefreshing = false;
      this.isLoading = false;
      return;
    }
    this.isLoading = this.notifications.length === 0;
    try {
      this.notifications = await this.api.fetchNotifications();
    } catch (err) {
      this.onShowToast(err instanceof Error ? err.message : String(err));
    } finally {
      this.isLoading = false;
      this.isRefreshing = false;
    }
  }

  private async markAllRead(): Promise<void> {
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
        SymbolGlyph($r('sys.symbol.bell_fill'))
          .fontSize(15)
          .fontColor([this.accentColor])
        Text('通知')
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

      if (this.currentUser && this.notifications.length > 0) {
        Row() {
          Text('全部已读')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accentColor)
        }
        .height(38)
        .padding({ left: 12, right: 12 })
        .borderRadius(19)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.markAllRead();
        })
      }
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Refresh({ refreshing: $$this.isRefreshing }) {
        if (!this.currentUser) {
          Column() {
            Column().height(this.topInset + 56)
            EmptyStateView({
              title: '登录后查看通知',
              subtitle: '回复提醒、引用通知与点赞回应会汇总显示在这里',
              actionLabel: '登录账号',
              onAction: () => {
                this.onLoginTap();
              }
            })
          }
          .width('100%')
          .height('100%')
        } else if (this.isLoading) {
          Column({ space: 10 }) {
            LoadingProgress().width(32).height(32).color(this.accentColor)
            Text('正在加载通知...').fontSize(13).fontColor($r('app.color.text_secondary'))
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        } else if (this.notifications.length === 0) {
          Column() {
            Column().height(this.topInset + 56)
            EmptyStateView({
              title: '暂无通知',
              subtitle: '有人回复、引用或表情回应你时会出现在这里',
              actionLabel: '刷新',
              onAction: () => {
                this.loadNotifications();
              }
            })
          }
          .width('100%')
          .height('100%')
        } else {
          List({ space: 0 }) {
            ListItem() {
              Column().height(this.topInset + 56)
            }

            ForEach(this.notifications, (n: DiscourseNotification) => {
              ListItem() {
                Column() {
                  Row({ space: 10 }) {
                    Circle()
                      .width(8)
                      .height(8)
                      .fill(n.read ? '#00000000' : this.accentColor)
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
                  .padding({ left: 12, right: 12, top: 11, bottom: 11 })
                  .backgroundColor($r('app.color.card_bg'))
                  .onClick(() => {
                    if (n.topicId > 0) {
                      this.onOpenTopicRoute({
                        topicId: n.topicId,
                        title: n.topicTitle,
                        nearPostNumber: n.postNumber
                      });
                    }
                  })

                  Divider()
                    .strokeWidth(0.5)
                    .color($r('app.color.border_subtle'))
                    .margin({ left: 30, right: 12 })
                }
                .width('100%')
              }
            }, (n: DiscourseNotification) => `ntab_${n.id}_${n.read}`)

            ListItem() {
              Column().height(this.bottomInset + (this.hasBottomDock ? this.tabHeight + 36 : 24))
            }
          }
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.card_bg'))
        }
      }
      .onRefreshing(() => {
        this.loadNotifications();
      })
      .width('100%')
      .height('100%')

      // Matched-hue status-bar fade mask
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.card_bg'), 0.0], [$r('app.color.card_bg'), 0.58], [$r('app.color.card_bg_fade'), 1.0]]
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
    .backgroundColor($r('app.color.card_bg'))
  }
}
