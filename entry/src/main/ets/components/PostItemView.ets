import { formatRelativeTime } from '../core/DiscourseParsers';
import { DiscourseEmoji } from '../core/EmojiCatalog';
import { ImageGalleryItem } from '../model/ContentBlock';
import { DiscoursePost, PostReaction } from '../model/DiscourseModels';
import { DEFAULT_ACCENT_HEX, STORAGE_ACCENT_COLOR, STORAGE_ACCENT_FG } from '../service/AppPreferences';
import { EmojiStore, STORAGE_EMOJI_CATALOG_REV } from '../service/EmojiStore';
import { AvatarBadge, TrustLevelPill } from './CommonWidgets';
import { PostContentRenderer } from './PostContentRenderer';
import { createMenuGlassMaterial, isSystemGlassSupported } from './UscfGlassKit';

// High-density Qly-style reply row:
// - Continuous flat surface + 0.5vp hairline bottom divider (no heavy outer box gaps)
// - Compact single-line author header (30vp avatar + name + badges + relative time + #floor)
// - Single-row unified reaction strip + Like (long-press picker) + Add-Reaction icon + Icon-only Bookmark + Reply
@Component
export struct PostItemView {
  @Prop post: DiscoursePost;
  @Prop topicAuthorUsername: string = '';
  @Prop fontScale: number = 1.0;
  @Prop showDivider: boolean = true;

  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_EMOJI_CATALOG_REV) emojiRev: number = 0;

  onAuthorTap: (username: string) => void = () => {};
  onReactTap: (post: DiscoursePost, reactionId: string) => void = () => {};
  onBookmarkTap: (post: DiscoursePost) => void = () => {};
  onReplyTap: (post: DiscoursePost) => void = () => {};
  onLinkTap: (url: string) => void = () => {};
  onImageTap: (images: ImageGalleryItem[], initialIndex: number) => void = () => {};
  onJumpToFloor: (postNumber: number) => void = () => {};

  @State private showReactionPicker: boolean = false;
  private lastLongPressAt: number = 0;

  private activeReactionId(): string {
    if (this.post.currentUserReaction && this.post.currentUserReaction.id.length > 0) {
      return this.post.currentUserReaction.id;
    }
    return this.post.liked ? 'heart' : '';
  }

  private reactionChoices(): DiscourseEmoji[] {
    const _rev = this.emojiRev;
    if (_rev < 0) {
      return [];
    }
    return EmojiStore.getReactionEmojis();
  }

  @Builder
  private buildReactionPickerPopup() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text('选择表情回应')
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
        Blank()
        Text('再次点击取消')
          .fontSize(10.5)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')

      Scroll() {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(this.reactionChoices(), (choice: DiscourseEmoji) => {
            Column({ space: 2 }) {
              Image(choice.url)
                .width(24)
                .height(24)
                .objectFit(ImageFit.Contain)
              Text(choice.label)
                .fontSize(9)
                .fontColor(this.activeReactionId() === choice.name ? this.accentColor : $r('app.color.text_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width(44)
            .padding({ top: 5, bottom: 5, left: 2, right: 2 })
            .margin({ right: 3, bottom: 4 })
            .borderRadius(10)
            .backgroundColor(this.activeReactionId() === choice.name ? $r('app.color.surface_tint') : Color.Transparent)
            .border(this.activeReactionId() === choice.name
              ? { width: 1, color: this.accentColor }
              : { width: 0, color: Color.Transparent })
            .alignItems(HorizontalAlign.Center)
            .onClick(() => {
              this.showReactionPicker = false;
              this.onReactTap(this.post, choice.name);
            })
          }, (choice: DiscourseEmoji) => `rx_choice_${choice.name}_${this.activeReactionId()}`)
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .constraintSize({ maxHeight: 204 })
      .width('100%')
    }
    .width(296)
    .padding(12)
  }

  build() {
    Column() {
      Column({ space: 6 }) {
        // Compact 1-line Author + Badges + Time + #Floor header (high density!)
        Row({ space: 8 }) {
          AvatarBadge({
            imageUrl: this.post.avatarUrl,
            username: this.post.username,
            avatarSize: 28
          })
            .onClick(() => {
              this.onAuthorTap(this.post.username);
            })

          Row({ space: 5 }) {
            Text(this.post.displayName || this.post.username)
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: 136 })
            if (this.post.username === this.topicAuthorUsername && this.topicAuthorUsername.length > 0) {
              Text('楼主')
                .fontSize(9.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.accentFg)
                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                .borderRadius(5)
                .backgroundColor(this.accentColor)
            }
            if (this.post.admin || this.post.moderator) {
              Text('管理')
                .fontSize(9.5)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')
                .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                .borderRadius(5)
                .backgroundColor('#0F766E')
            }
            TrustLevelPill({ trustLevel: this.post.trustLevel })
            Text(formatRelativeTime(this.post.createdAt))
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .maxLines(1)
          }
          .layoutWeight(1)
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.onAuthorTap(this.post.username);
          })

          Text(`#${this.post.postNumber}`)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_tertiary'))
            .flexShrink(0)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        // Compact reply-to indicator
        if (this.post.replyToPostNumber > 0) {
          Row({ space: 4 }) {
            Text(`↳ 回复 #${this.post.replyToPostNumber}楼${this.post.replyToUsername.length > 0 ? ' @' + this.post.replyToUsername : ''}`)
              .fontSize(11)
              .fontColor(this.accentColor)
          }
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(6)
          .backgroundColor($r('app.color.surface_tint'))
          .onClick(() => {
            this.onJumpToFloor(this.post.replyToPostNumber);
          })
        }

        // Main native post content with real inline emojis & stickers
        if (this.post.postType === 3) {
          Text('— 帖子状态变更 —')
            .fontSize(11.5)
            .fontColor($r('app.color.text_tertiary'))
        } else {
          PostContentRenderer({
            cookedHtml: this.post.cooked,
            fontScale: this.fontScale,
            onLinkTap: this.onLinkTap,
            onImageTap: this.onImageTap,
            onQuoteFloorTap: (_topicId: number, postNumber: number) => {
              if (postNumber > 0) {
                this.onJumpToFloor(postNumber);
              }
            }
          })
        }

        // Unified SINGLE-ROW footer:
        // Left (horizontally scrollable if many reactions): existing reaction pills + Like (long-press picker) + Add-Reaction icon
        // Right: Icon-only Bookmark + compact Reply button
        Row({ space: 6 }) {
          Scroll() {
            Row({ space: 5 }) {
              // Existing Discourse reaction pills (tap to toggle, long-press to open full 34-reaction picker)
              ForEach(this.post.reactions, (rx: PostReaction) => {
                Row({ space: 3 }) {
                  Image(EmojiStore.getEmojiUrl(rx.id))
                    .width(15)
                    .height(15)
                    .objectFit(ImageFit.Contain)
                  Text(String(rx.count))
                    .fontSize(11)
                    .fontWeight(this.activeReactionId() === rx.id ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.activeReactionId() === rx.id ? this.accentColor : $r('app.color.text_secondary'))
                }
                .height(26)
                .padding({ left: 7, right: 7 })
                .borderRadius(13)
                .backgroundColor(this.activeReactionId() === rx.id ? $r('app.color.surface_tint') : $r('app.color.elevated_bg'))
                .border(this.activeReactionId() === rx.id
                  ? { width: 1, color: this.accentColor }
                  : { width: 0.5, color: $r('app.color.border_subtle') })
                .alignItems(VerticalAlign.Center)
                .priorityGesture(
                  LongPressGesture({ repeat: false, duration: 320 })
                    .onAction(() => {
                      this.lastLongPressAt = Date.now();
                      this.showReactionPicker = true;
                    })
                )
                .onClick(() => {
                  if (Date.now() - this.lastLongPressAt < 500) {
                    return;
                  }
                  this.onReactTap(this.post, rx.id);
                })
              }, (rx: PostReaction) => `post_rx_${this.post.id}_${rx.id}_${rx.count}_${this.activeReactionId() === rx.id}`)

              // Quick Like trigger (tap toggles heart/active reaction; LONG-PRESS pops up official 34-reaction Liquid Glass picker!)
              Row({ space: 3 }) {
                if (this.activeReactionId().length > 0 && this.activeReactionId() !== 'heart') {
                  Image(EmojiStore.getEmojiUrl(this.activeReactionId()))
                    .width(14)
                    .height(14)
                    .objectFit(ImageFit.Contain)
                } else {
                  SymbolGlyph(this.activeReactionId() === 'heart' ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
                    .fontSize(13.5)
                    .fontColor([this.activeReactionId() === 'heart' ? $r('app.color.danger') : $r('app.color.text_tertiary')])
                }
              }
              .height(26)
              .padding({ left: 8, right: 8 })
              .borderRadius(13)
              .backgroundColor(this.activeReactionId() === 'heart' ? $r('app.color.surface_tint') : $r('app.color.elevated_bg'))
              .alignItems(VerticalAlign.Center)
              .priorityGesture(
                LongPressGesture({ repeat: false, duration: 320 })
                  .onAction(() => {
                    this.lastLongPressAt = Date.now();
                    this.showReactionPicker = true;
                  })
              )
              .onClick(() => {
                if (Date.now() - this.lastLongPressAt < 500) {
                  return;
                }
                const targetId = this.activeReactionId().length > 0 ? this.activeReactionId() : 'heart';
                this.onReactTap(this.post, targetId);
              })
              .bindPopup(this.showReactionPicker, {
                builder: this.buildReactionPickerPopup,
                placement: Placement.Top,
                enableArrow: false,
                radius: 20,
                systemMaterial: isSystemGlassSupported() ? createMenuGlassMaterial() : undefined,
                onStateChange: (ev) => {
                  if (!ev.isVisible) {
                    this.showReactionPicker = false;
                  }
                }
              })

              // Add-reaction icon button right inline on the same row
              Row() {
                SymbolGlyph($r('sys.symbol.face_smiling_plus'))
                  .fontSize(14)
                  .fontColor([$r('app.color.text_tertiary')])
              }
              .height(26)
              .padding({ left: 7, right: 7 })
              .borderRadius(13)
              .backgroundColor($r('app.color.elevated_bg'))
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.showReactionPicker = !this.showReactionPicker;
              })
            }
            .alignItems(VerticalAlign.Center)
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .align(Alignment.Start)
          .layoutWeight(1)

          // Icon-only Bookmark button (no text label!)
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph(this.post.bookmarked ? $r('sys.symbol.star_fill') : $r('sys.symbol.star'))
              .fontSize(14)
              .fontColor([this.post.bookmarked ? this.accentColor : $r('app.color.text_tertiary')])
          }
          .width(28)
          .height(28)
          .backgroundColor(this.post.bookmarked ? $r('app.color.surface_tint') : $r('app.color.elevated_bg'))
          .onClick(() => {
            this.onBookmarkTap(this.post);
          })

          // Compact Reply trigger
          Row() {
            Text('回复')
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.accentColor)
          }
          .height(26)
          .padding({ left: 10, right: 10 })
          .borderRadius(13)
          .backgroundColor($r('app.color.surface_tint'))
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.onReplyTap(this.post);
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ top: 2 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 12, right: 12, top: 9, bottom: 9 })
      .backgroundColor($r('app.color.card_bg'))

      if (this.showDivider) {
        Divider()
          .strokeWidth(0.5)
          .color($r('app.color.border_subtle'))
          .margin({ left: 12, right: 12 })
      }
    }
    .width('100%')
  }
}
