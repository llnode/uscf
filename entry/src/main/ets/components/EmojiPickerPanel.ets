import { DiscourseEmoji, EmojiGroup } from '../core/EmojiCatalog';
import {
  DEFAULT_ACCENT_HEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG
} from '../service/AppPreferences';
import { EmojiStore, STORAGE_EMOJI_CATALOG_REV } from '../service/EmojiStore';

// Official USCardForum Emoji & Sticker Picker Panel for Composer & Quick Reply Bar.
// Supports custom forum stickers (泥潭专属: 姚明/狗头/滑稽/666/吃瓜/捂脸/裂开/膜拜大佬GIF...),
// the 34 official reactions, and standard Twemoji groups loaded dynamically from /emojis.json.
@Component
export struct EmojiPickerPanel {
  @Prop panelHeight: number = 228;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_EMOJI_CATALOG_REV) catalogRev: number = 0;

  onSelectEmoji: (shortcode: string) => void = () => {};
  onClose: () => void = () => {};

  @State private activeGroupId: string = 'default';
  @State private searchQuery: string = '';

  aboutToAppear(): void {
    EmojiStore.ensureLoaded().catch(() => {});
  }

  private groups(): EmojiGroup[] {
    const _rev = this.catalogRev;
    if (_rev < 0) {
      return [];
    }
    return EmojiStore.getGroups();
  }

  private displayedEmojis(): DiscourseEmoji[] {
    const _rev = this.catalogRev;
    if (_rev < 0) {
      return [];
    }
    if (this.searchQuery.trim().length > 0) {
      return EmojiStore.searchEmojis(this.searchQuery);
    }
    const allGroups = EmojiStore.getGroups();
    for (let i = 0; i < allGroups.length; i++) {
      if (allGroups[i].id === this.activeGroupId) {
        return allGroups[i].emojis;
      }
    }
    return allGroups.length > 0 ? allGroups[0].emojis : EmojiStore.getCustomStickers();
  }

  private isCustomGroupView(): boolean {
    return this.searchQuery.trim().length === 0 && (this.activeGroupId === 'default' || this.activeGroupId === 'reactions');
  }

  build() {
    Column({ space: 8 }) {
      // Search + close row
      Row({ space: 8 }) {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.magnifyingglass'))
            .fontSize(13)
            .fontColor([$r('app.color.text_tertiary')])
          TextInput({ placeholder: '搜表情 / 贴纸 (yaoming, 狗头, 666...)', text: this.searchQuery })
            .layoutWeight(1)
            .height(30)
            .fontSize(12)
            .backgroundColor(Color.Transparent)
            .fontColor($r('app.color.text_primary'))
            .onChange((val: string) => {
              this.searchQuery = val;
            })
        }
        .layoutWeight(1)
        .height(32)
        .padding({ left: 10, right: 8 })
        .borderRadius(14)
        .backgroundColor($r('app.color.elevated_bg'))

        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(12)
            .fontColor([$r('app.color.text_secondary')])
        }
        .width(28)
        .height(28)
        .backgroundColor($r('app.color.elevated_bg'))
        .onClick(() => {
          this.onClose();
        })
      }
      .width('100%')

      // Group selector strip
      if (this.searchQuery.trim().length === 0) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.groups(), (grp: EmojiGroup) => {
              Text(grp.title)
                .fontSize(11.5)
                .fontWeight(this.activeGroupId === grp.id ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.activeGroupId === grp.id ? this.accentFg : $r('app.color.text_secondary'))
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(12)
                .backgroundColor(this.activeGroupId === grp.id ? this.accentColor : $r('app.color.elevated_bg'))
                .onClick(() => {
                  this.activeGroupId = grp.id;
                })
            }, (grp: EmojiGroup) => `em_grp_${grp.id}_${this.catalogRev}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .align(Alignment.Start)
        .width('100%')
      }

      // Emoji & Sticker Grid
      Scroll() {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(this.displayedEmojis(), (item: DiscourseEmoji) => {
            if (this.isCustomGroupView()) {
              Column({ space: 2 }) {
                Image(item.url)
                  .width(28)
                  .height(28)
                  .objectFit(ImageFit.Contain)
                Text(item.label)
                  .fontSize(9.5)
                  .fontColor($r('app.color.text_tertiary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width(54)
              .padding({ top: 6, bottom: 6, left: 2, right: 2 })
              .margin({ right: 4, bottom: 4 })
              .borderRadius(10)
              .backgroundColor($r('app.color.elevated_bg'))
              .alignItems(HorizontalAlign.Center)
              .onClick(() => {
                this.onSelectEmoji(`:${item.name}:`);
              })
            } else {
              Column() {
                Image(item.url)
                  .width(26)
                  .height(26)
                  .objectFit(ImageFit.Contain)
              }
              .width(40)
              .height(40)
              .margin({ right: 4, bottom: 4 })
              .borderRadius(10)
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .backgroundColor($r('app.color.elevated_bg'))
              .onClick(() => {
                this.onSelectEmoji(`:${item.name}:`);
              })
            }
          }, (item: DiscourseEmoji) => `em_${item.group}_${item.name}`)
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height(this.panelHeight)
    .padding(10)
    .borderRadius(16)
    .backgroundColor($r('app.color.card_bg'))
    .border({ width: 0.75, color: $r('app.color.glass_border') })
  }
}
