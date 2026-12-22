import { formatCompactCount, formatRelativeTime } from '../core/DiscourseParsers';
import { DiscourseCategory, TopicSummary } from '../model/DiscourseModels';
import {
  AppPreferences,
  DEFAULT_ACCENT_HEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_FEED_DENSITY,
  STORAGE_FLOOR_REVISION
} from '../service/AppPreferences';
import { AvatarBadge } from './CommonWidgets';

// Qly-inspired high-density mail-row topic item:
// Compact 3-line structure with left 34vp avatar + unread dot, subtle inset divider, and crisp selected-row tint.
@Component
export struct TopicCard {
  @Prop topic: TopicSummary;
  @Prop category: DiscourseCategory | undefined = undefined;
  @Prop fontScale: number = 1.0;
  @Prop isSelected: boolean = false;
  @Prop showDivider: boolean = true;

  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_FLOOR_REVISION) floorRev: number = 0;
  @StorageProp(STORAGE_FEED_DENSITY) feedDensity: string = 'compact';

  onSelect: (topic: TopicSummary) => void = () => {};
  onAuthorTap: (username: string) => void = () => {};

  private rowVerticalPad(): number {
    if (this.feedDensity === 'comfortable') {
      return 13;
    }
    if (this.feedDensity === 'standard') {
      return 11;
    }
    return 8.5;
  }

  private avatarDiameter(): number {
    if (this.feedDensity === 'comfortable') {
      return 40;
    }
    if (this.feedDensity === 'standard') {
      return 36;
    }
    return 34;
  }

  private savedFloor(): number {
    // Reference floorRev so saved floor badge updates live as user reads
    const _rev = this.floorRev;
    if (_rev < 0) {
      return 0;
    }
    return AppPreferences.getTopicReadFloor(this.topic.id);
  }

  private previewOrTags(): string {
    if (this.topic.tags.length > 0) {
      const parts: string[] = [];
      const limit = Math.min(3, this.topic.tags.length);
      for (let i = 0; i < limit; i++) {
        parts.push(`#${this.topic.tags[i]}`);
      }
      return parts.join(' ');
    }
    return this.topic.excerpt;
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        // Left compact avatar with unread indicator dot (Qly mail-list style)
        Stack({ alignContent: Alignment.TopStart }) {
          AvatarBadge({
            imageUrl: this.topic.authorAvatarUrl,
            username: this.topic.authorUsername || 'U',
            avatarSize: this.avatarDiameter()
          })
          if (this.topic.unreadPosts > 0 || this.topic.unseen) {
            Circle()
              .width(8)
              .height(8)
              .fill(this.accentColor)
              .stroke($r('app.color.card_bg'))
              .strokeWidth(1.5)
          }
        }
        .width(this.avatarDiameter())
        .height(this.avatarDiameter())
        .margin({ top: 2 })
        .onClick(() => {
          if (this.topic.authorUsername.length > 0) {
            this.onAuthorTap(this.topic.authorUsername);
          }
        })

        // Right dense 3-line stack
        Column({ space: 3 }) {
          // Row 1: Author + Category dot/name + Status badges + Relative Time
          Row({ space: 5 }) {
            Text(this.topic.authorUsername || '匿名')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: 110 })

            if (this.category) {
              Row({ space: 3 }) {
                Circle().width(6).height(6).fill(this.category.color)
                Text(this.category.name)
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 74 })
              }
            }

            if (this.topic.pinned) {
              Text('顶')
                .fontSize(9.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.accentColor)
                .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                .borderRadius(4)
                .backgroundColor($r('app.color.surface_tint'))
            }

            if (this.savedFloor() > 1) {
              Text(`续#${this.savedFloor()}`)
                .fontSize(9.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.accentColor)
                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                .borderRadius(5)
                .backgroundColor($r('app.color.surface_tint'))
            } else if (this.topic.unreadPosts > 0) {
              Text(`${this.topic.unreadPosts}未读`)
                .fontSize(9.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.accentFg)
                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                .borderRadius(6)
                .backgroundColor(this.accentColor)
            }

            Blank()

            Text(formatRelativeTime(this.topic.bumpedAt || this.topic.lastPostedAt || this.topic.createdAt))
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          // Row 2: Crisp Title (high density, max 2 lines)
          Text(this.topic.title)
            .fontSize(Math.round(14.5 * this.fontScale))
            .fontWeight(this.isSelected || this.topic.unreadPosts > 0 ? FontWeight.Bold : FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .lineHeight(Math.round(20 * this.fontScale))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')

          // Row 3: Single-line tags/excerpt + compact reply/like/view stats
          Row({ space: 8 }) {
            Text(this.previewOrTags())
              .fontSize(11.5)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            Text(`${formatCompactCount(Math.max(0, this.topic.postsCount - 1))}回${this.topic.likeCount > 0 ? ' · ' + formatCompactCount(this.topic.likeCount) + '赞' : ''} · ${formatCompactCount(this.topic.views)}`)
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .flexShrink(0)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 12, top: this.rowVerticalPad(), bottom: this.rowVerticalPad() })
      .borderRadius(this.isSelected ? 12 : 0)
      .backgroundColor(this.isSelected ? $r('app.color.surface_tint') : $r('app.color.card_bg'))

      if (this.showDivider && !this.isSelected) {
        Divider()
          .strokeWidth(0.5)
          .color($r('app.color.border_subtle'))
          .margin({ left: 56, right: 12 })
      }
    }
    .width('100%')
    .onClick(() => {
      this.onSelect(this.topic);
    })
  }
}
