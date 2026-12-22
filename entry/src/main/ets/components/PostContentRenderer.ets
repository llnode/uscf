import { collectAllPostImages, parseDiscourseCookedHtml } from '../core/DiscourseHtmlParser';
import { ContentBlock, ImageGalleryItem, InlineLink, InlineSegment } from '../model/ContentBlock';
import { WebApiBridge } from '../service/WebApiBridge';
import { AvatarBadge } from './CommonWidgets';

function isStickerOnlySegments(segments: InlineSegment[]): boolean {
  if (segments.length === 0) {
    return false;
  }
  let hasEmoji = false;
  for (let i = 0; i < segments.length; i++) {
    if (segments[i].kind === 'emoji') {
      hasEmoji = true;
    } else if (segments[i].text.trim().length > 0) {
      return false;
    }
  }
  return hasEmoji;
}

function hasEmojiSegment(segments: InlineSegment[]): boolean {
  for (let i = 0; i < segments.length; i++) {
    if (segments[i].kind === 'emoji') {
      return true;
    }
  }
  return false;
}

@Component
export struct RichEmojiText {
  @Prop segments: InlineSegment[] = [];
  @Prop fallbackText: string = '';
  @Prop fontSizeVp: number = 15;
  @Prop lineHeightVp: number = 23;
  @Prop fontWeightVal: FontWeight = FontWeight.Normal;
  @Prop textColor: ResourceColor = $r('app.color.text_primary');
  @Prop copyable: boolean = true;

  private emojiPixelSize(seg: InlineSegment): number {
    if (seg.onlyEmoji) {
      return seg.custom ? 40 : 34;
    }
    return Math.max(18, Math.round(this.fontSizeVp * 1.38));
  }

  build() {
    if (isStickerOnlySegments(this.segments)) {
      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
        ForEach(this.segments, (seg: InlineSegment, si: number) => {
          if (seg.kind === 'emoji') {
            Image(seg.url)
              .width(seg.onlyEmoji ? (seg.custom ? 44 : 38) : 28)
              .height(seg.onlyEmoji ? (seg.custom ? 44 : 38) : 28)
              .objectFit(ImageFit.Contain)
              .margin({ right: 6, top: 2, bottom: 2 })
          }
        }, (seg: InlineSegment, si: number) => `stk_${si}_${seg.url}`)
      }
      .width('100%')
    } else if (hasEmojiSegment(this.segments)) {
      Text() {
        ForEach(this.segments, (seg: InlineSegment, si: number) => {
          if (seg.kind === 'emoji') {
            ImageSpan(seg.url)
              .width(this.emojiPixelSize(seg))
              .height(this.emojiPixelSize(seg))
              .objectFit(ImageFit.Contain)
              .verticalAlign(ImageSpanAlignment.CENTER)
              .margin({ left: 1, right: 1 })
          } else {
            Span(seg.text)
          }
        }, (seg: InlineSegment, si: number) => `seg_${si}_${seg.kind}_${seg.text.slice(0, 10)}`)
      }
      .fontSize(this.fontSizeVp)
      .lineHeight(this.lineHeightVp)
      .fontWeight(this.fontWeightVal)
      .fontColor(this.textColor)
      .copyOption(this.copyable ? CopyOptions.LocalDevice : CopyOptions.None)
      .width('100%')
    } else {
      Text(this.fallbackText)
        .fontSize(this.fontSizeVp)
        .lineHeight(this.lineHeightVp)
        .fontWeight(this.fontWeightVal)
        .fontColor(this.textColor)
        .copyOption(this.copyable ? CopyOptions.LocalDevice : CopyOptions.None)
        .width('100%')
    }
  }
}

@Component
struct BridgeFallbackImage {
  @Prop @Watch('onUrlChanged') imageUrl: string = '';
  @Prop caption: string = '';
  @Prop compactTile: boolean = false;
  @Prop tileSizeVp: number = 148;
  @Prop badgeText: string = '';
  onTap: () => void = () => {};

  @State private resolvedSrc: string = '';
  @State private triedBridge: boolean = false;
  @State private failed: boolean = false;

  aboutToAppear(): void {
    this.syncUrl();
  }

  onUrlChanged(): void {
    this.syncUrl();
  }

  private syncUrl(): void {
    this.resolvedSrc = this.imageUrl;
    this.triedBridge = false;
    this.failed = false;
  }

  private handleError(): void {
    if (!this.triedBridge && this.imageUrl.startsWith('https://www.uscardforum.com')) {
      this.triedBridge = true;
      WebApiBridge.getInstance().fetchSameOriginImageDataUri(this.imageUrl).then((dataUri: string) => {
        if (dataUri.startsWith('data:image/')) {
          this.resolvedSrc = dataUri;
          this.failed = false;
        } else {
          this.failed = true;
        }
      }).catch(() => {
        this.failed = true;
      });
    } else {
      this.failed = true;
    }
  }

  build() {
    if (this.compactTile) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        if (this.failed) {
          Column() {
            Text('图片加载失败')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width(this.tileSizeVp)
          .height(this.tileSizeVp)
          .justifyContent(FlexAlign.Center)
          .borderRadius(10)
          .backgroundColor($r('app.color.elevated_bg'))
        } else {
          Image(this.resolvedSrc)
            .width(this.tileSizeVp)
            .height(this.tileSizeVp)
            .objectFit(ImageFit.Cover)
            .borderRadius(10)
            .backgroundColor($r('app.color.elevated_bg'))
            .border({ width: 0.5, color: $r('app.color.border_subtle') })
            .onError(() => {
              this.handleError();
            })
        }

        if (this.badgeText.length > 0) {
          Text(this.badgeText)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .margin({ right: 6, bottom: 6 })
            .borderRadius(8)
            .backgroundColor('#99000000')
        }
      }
      .width(this.tileSizeVp)
      .height(this.tileSizeVp)
      .onClick(() => {
        this.onTap();
      })
    } else if (this.failed) {
      Row({ space: 8 }) {
        Text('图片暂不可用，点击尝试查看原图')
          .fontSize(12)
          .fontColor($r('app.color.accent_primary'))
      }
      .width('100%')
      .padding(12)
      .borderRadius(10)
      .backgroundColor($r('app.color.elevated_bg'))
      .onClick(() => {
        this.onTap();
      })
    } else {
      Column({ space: 4 }) {
        Image(this.resolvedSrc)
          .width('100%')
          .constraintSize({ maxHeight: 280 })
          .objectFit(ImageFit.Contain)
          .borderRadius(10)
          .backgroundColor($r('app.color.elevated_bg'))
          .onError(() => {
            this.handleError();
          })
          .onClick(() => {
            this.onTap();
          })
        if (this.caption.length > 0) {
          Text(this.caption)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}

@Component
struct CollapsibleDetailsBlock {
  @Prop title: string = '展开详情';
  @Prop bodyText: string = '';
  @Prop segments: InlineSegment[] = [];
  @Prop links: InlineLink[] = [];
  @Prop fontScale: number = 1.0;
  onLinkTap: (url: string) => void = () => {};
  @State private expanded: boolean = false;

  build() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        Text(this.expanded ? '▾' : '▸')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.accent_primary'))
        Text(this.title.length > 0 ? this.title : '点击展开隐藏内容')
          .fontSize(Math.round(14 * this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
      }
      .width('100%')
      .onClick(() => {
        this.expanded = !this.expanded;
      })

      if (this.expanded) {
        if (this.bodyText.length > 0 || this.segments.length > 0) {
          RichEmojiText({
            segments: this.segments,
            fallbackText: this.bodyText,
            fontSizeVp: Math.round(14 * this.fontScale),
            lineHeightVp: Math.round(21 * this.fontScale),
            textColor: $r('app.color.text_secondary')
          })
        }
        if (this.links.length > 0) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.links, (lnk: InlineLink) => {
              Text(lnk.label)
                .fontSize(12)
                .fontColor($r('app.color.accent_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .margin({ right: 6, top: 4 })
                .borderRadius(8)
                .backgroundColor($r('app.color.surface_tint'))
                .onClick(() => {
                  this.onLinkTap(lnk.url);
                })
            }, (lnk: InlineLink) => lnk.url)
          }
          .width('100%')
        }
      }
    }
    .width('100%')
    .padding(10)
    .borderRadius(10)
    .backgroundColor($r('app.color.quote_bg'))
    .border({ width: 0.8, color: $r('app.color.border_subtle') })
  }
}

@Component
export struct PostContentRenderer {
  @Prop @Watch('onCookedHtmlChanged') cookedHtml: string = '';
  @Prop fontScale: number = 1.0;
  onLinkTap: (url: string) => void = () => {};
  onImageTap: (images: ImageGalleryItem[], initialIndex: number) => void = () => {};
  onQuoteFloorTap: (topicId: number, postNumber: number) => void = () => {};

  @State private blocks: ContentBlock[] = [];
  private allImages: ImageGalleryItem[] = [];

  aboutToAppear(): void {
    this.reparse();
  }

  onCookedHtmlChanged(): void {
    this.reparse();
  }

  private reparse(): void {
    this.blocks = parseDiscourseCookedHtml(this.cookedHtml);
    this.allImages = collectAllPostImages(this.blocks);
  }

  private openGalleryAtUrl(url: string, fallbackCaption: string): void {
    if (this.allImages.length === 0) {
      this.onImageTap([{ url: url, caption: fallbackCaption }], 0);
      return;
    }
    let idx = 0;
    for (let i = 0; i < this.allImages.length; i++) {
      if (this.allImages[i].url === url) {
        idx = i;
        break;
      }
    }
    this.onImageTap(this.allImages, idx);
  }

  private headingFontSize(level: number): number {
    const base = level <= 1 ? 18 : (level === 2 ? 16 : 14.5);
    return Math.round(base * this.fontScale);
  }

  build() {
    Column({ space: 6 }) {
      ForEach(this.blocks, (blk: ContentBlock, idx: number) => {
        if (blk.kind === 'paragraph') {
          Column({ space: 4 }) {
            RichEmojiText({
              segments: blk.segments,
              fallbackText: blk.text,
              fontSizeVp: Math.round(14.5 * this.fontScale),
              lineHeightVp: Math.round(21 * this.fontScale),
              textColor: $r('app.color.text_primary')
            })
            if (blk.links.length > 0) {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(blk.links, (lnk: InlineLink) => {
                  Text(`↗ ${lnk.label}`)
                    .fontSize(12)
                    .fontColor($r('app.color.accent_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .constraintSize({ maxWidth: 260 })
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .margin({ right: 6, top: 2 })
                    .borderRadius(8)
                    .backgroundColor($r('app.color.surface_tint'))
                    .onClick(() => {
                      this.onLinkTap(lnk.url);
                    })
                }, (lnk: InlineLink) => `${idx}_${lnk.url}`)
              }
              .width('100%')
            }
          }
          .width('100%')
        } else if (blk.kind === 'heading') {
          RichEmojiText({
            segments: blk.segments,
            fallbackText: blk.text,
            fontSizeVp: this.headingFontSize(blk.headingLevel),
            lineHeightVp: Math.round(this.headingFontSize(blk.headingLevel) * 1.4),
            fontWeightVal: FontWeight.Bold,
            textColor: $r('app.color.text_primary'),
            copyable: false
          })
            .padding({ top: 3 })
        } else if (blk.kind === 'quote') {
          Column({ space: 5 }) {
            if (blk.quoteAuthor.length > 0) {
              Row({ space: 6 }) {
                if (blk.quoteAvatarUrl.length > 0) {
                  AvatarBadge({
                    imageUrl: blk.quoteAvatarUrl,
                    username: blk.quoteAuthor,
                    avatarSize: 18
                  })
                }
                Text(blk.quotePostNumber > 0 ? `@${blk.quoteAuthor} (#${blk.quotePostNumber}楼)` : `@${blk.quoteAuthor}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.accent_primary'))
              }
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                if (blk.quotePostNumber > 0) {
                  this.onQuoteFloorTap(blk.quoteTopicId, blk.quotePostNumber);
                }
              })
            }
            if (blk.text.length > 0 || blk.segments.length > 0) {
              RichEmojiText({
                segments: blk.segments,
                fallbackText: blk.text,
                fontSizeVp: Math.round(13.5 * this.fontScale),
                lineHeightVp: Math.round(19.5 * this.fontScale),
                textColor: $r('app.color.text_secondary'),
                copyable: false
              })
            }
            if (blk.images.length > 0) {
              Scroll() {
                Row({ space: 6 }) {
                  ForEach(blk.images, (qImg: ImageGalleryItem, qi: number) => {
                    BridgeFallbackImage({
                      imageUrl: qImg.url,
                      caption: qImg.caption,
                      compactTile: true,
                      tileSizeVp: 96,
                      badgeText: blk.images.length > 1 ? `${qi + 1}/${blk.images.length}` : '',
                      onTap: () => {
                        this.openGalleryAtUrl(qImg.url, qImg.caption);
                      }
                    })
                  }, (qImg: ImageGalleryItem, qi: number) => `qimg_${idx}_${qi}_${qImg.url}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .align(Alignment.Start)
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 10, right: 10, top: 8, bottom: 8 })
          .borderRadius({ topRight: 10, bottomRight: 10, topLeft: 4, bottomLeft: 4 })
          .backgroundColor($r('app.color.quote_bg'))
          .border({ width: { left: 3, right: 0, top: 0, bottom: 0 }, color: $r('app.color.accent_primary') })
        } else if (blk.kind === 'code') {
          Scroll() {
            Text(blk.text)
              .fontSize(Math.round(12.5 * this.fontScale))
              .lineHeight(Math.round(18 * this.fontScale))
              .fontFamily('monospace')
              .fontColor($r('app.color.text_primary'))
              .copyOption(CopyOptions.LocalDevice)
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.Start)
          .width('100%')
          .padding(10)
          .borderRadius(10)
          .backgroundColor($r('app.color.code_bg'))
        } else if (blk.kind === 'image_gallery') {
          // Multi-image single-row horizontal scrollable gallery! Tap any tile to swipe fullscreen!
          Scroll() {
            Row({ space: 8 }) {
              ForEach(blk.images, (imgItem: ImageGalleryItem, gi: number) => {
                BridgeFallbackImage({
                  imageUrl: imgItem.url,
                  caption: imgItem.caption,
                  compactTile: true,
                  tileSizeVp: 148,
                  badgeText: `${gi + 1}/${blk.images.length}`,
                  onTap: () => {
                    this.openGalleryAtUrl(imgItem.url, imgItem.caption);
                  }
                })
              }, (imgItem: ImageGalleryItem, gi: number) => `gal_${idx}_${gi}_${imgItem.url}`)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .align(Alignment.Start)
          .width('100%')
        } else if (blk.kind === 'image') {
          BridgeFallbackImage({
            imageUrl: blk.url,
            caption: blk.title,
            compactTile: false,
            onTap: () => {
              this.openGalleryAtUrl(blk.url, blk.title);
            }
          })
        } else if (blk.kind === 'list') {
          Column({ space: 4 }) {
            ForEach(blk.items, (line: string, li: number) => {
              Text(line)
                .fontSize(Math.round(14 * this.fontScale))
                .lineHeight(Math.round(20 * this.fontScale))
                .fontColor($r('app.color.text_primary'))
                .copyOption(CopyOptions.LocalDevice)
                .width('100%')
            }, (line: string, li: number) => `${idx}_li_${li}_${line.slice(0, 12)}`)
          }
          .width('100%')
          .padding({ left: 6 })
        } else if (blk.kind === 'details') {
          CollapsibleDetailsBlock({
            title: blk.title,
            bodyText: blk.text,
            segments: blk.segments,
            links: blk.links,
            fontScale: this.fontScale,
            onLinkTap: this.onLinkTap
          })
        } else if (blk.kind === 'onebox') {
          Column({ space: 4 }) {
            Text(blk.title || blk.url)
              .fontSize(13.5)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.accent_primary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            if (blk.text.length > 0) {
              Text(blk.text)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            if (blk.url.length > 0) {
              Text(blk.url)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
          }
          .width('100%')
          .padding(10)
          .borderRadius(10)
          .backgroundColor($r('app.color.elevated_bg'))
          .border({ width: 0.5, color: $r('app.color.border_subtle') })
          .onClick(() => {
            if (blk.url.length > 0) {
              this.onLinkTap(blk.url);
            }
          })
        } else if (blk.kind === 'divider') {
          Divider()
            .strokeWidth(0.8)
            .color($r('app.color.border_subtle'))
            .margin({ top: 3, bottom: 3 })
        }
      }, (blk: ContentBlock, idx: number) => `${idx}_${blk.kind}_${blk.segments.length}_${blk.images.length}_${blk.text.slice(0, 14)}_${blk.url.slice(0, 14)}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
