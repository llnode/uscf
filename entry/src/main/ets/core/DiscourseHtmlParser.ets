import { createEmptyBlock } from '../model/ContentBlock';
import type { ContentBlock, ImageGalleryItem, InlineLink, InlineSegment } from '../model/ContentBlock';
import { resolveAvatarUrl, resolveDiscourseUrl } from './DiscourseParsers';
import { normalizeEmojiUrl, resolveEmojiImageUrl } from './EmojiCatalog';

export function decodeHtmlEntities(input: string): string {
  if (input.length === 0) {
    return '';
  }
  let out = input
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&apos;/g, "'")
    .replace(/&mdash;/g, '—')
    .replace(/&ndash;/g, '–')
    .replace(/&hellip;/g, '…')
    .replace(/&ldquo;/g, '“')
    .replace(/&rdquo;/g, '”');

  out = out.replace(/&#x([0-9a-fA-F]+);/g, (_m: string, hex: string): string => {
    const code = parseInt(hex, 16);
    if (isNaN(code) || code <= 0 || code > 0x10FFFF) {
      return '';
    }
    try {
      return String.fromCodePoint(code);
    } catch (_) {
      return '';
    }
  });

  out = out.replace(/&#(\d+);/g, (_m: string, dec: string): string => {
    const code = parseInt(dec, 10);
    if (isNaN(code) || code <= 0 || code > 0x10FFFF) {
      return '';
    }
    try {
      return String.fromCodePoint(code);
    } catch (_) {
      return '';
    }
  });

  return out;
}

function getAttr(tagHtml: string, attrName: string): string {
  const doubleRe = new RegExp(`${attrName}\\s*=\\s*"([^"]*)"`, 'i');
  const m1 = tagHtml.match(doubleRe);
  if (m1 && m1[1] !== undefined) {
    return decodeHtmlEntities(m1[1]);
  }
  const singleRe = new RegExp(`${attrName}\\s*=\\s*'([^']*)'`, 'i');
  const m2 = tagHtml.match(singleRe);
  if (m2 && m2[1] !== undefined) {
    return decodeHtmlEntities(m2[1]);
  }
  return '';
}

function replaceEmojisWithAlt(html: string): string {
  return html.replace(/<img\b[^>]*class\s*=\s*["'][^"']*emoji[^"']*["'][^>]*>/gi, (imgTag: string): string => {
    const alt = getAttr(imgTag, 'alt');
    const title = getAttr(imgTag, 'title');
    return alt.length > 0 ? alt : title;
  });
}

function stripTagsKeepFlow(htmlChunk: string): string {
  const text = htmlChunk
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/p>\s*<p[^>]*>/gi, '\n\n')
    .replace(/<[^>]+>/g, '');
  const decoded = decodeHtmlEntities(text);
  return decoded.replace(/[ \t\r]+/g, ' ').replace(/\n{3,}/g, '\n\n');
}

// Parses inline prose preserving ALL Discourse emojis & custom stickers (<img class="emoji ...">) as structured InlineSegment[]!
export function parseInlineSegments(fragment: string): InlineSegment[] {
  const segments: InlineSegment[] = [];
  const emojiTagRe = /<img\b[^>]*class\s*=\s*["'][^"']*emoji[^"']*["'][^>]*>/gi;
  let lastIdx = 0;
  let emojiCount = 0;
  let hasRealText = false;
  let match: RegExpExecArray | null = emojiTagRe.exec(fragment);

  while (match !== null) {
    if (match.index > lastIdx) {
      const beforeText = stripTagsKeepFlow(fragment.substring(lastIdx, match.index));
      if (beforeText.length > 0) {
        if (beforeText.trim().length > 0) {
          hasRealText = true;
        }
        segments.push({
          kind: 'text',
          text: beforeText,
          url: '',
          onlyEmoji: false,
          custom: false
        });
      }
    }

    const tag = match[0];
    const cls = getAttr(tag, 'class').toLowerCase();
    const rawSrc = getAttr(tag, 'src');
    const alt = getAttr(tag, 'alt') || getAttr(tag, 'title');
    const resolvedUrl = rawSrc.length > 0 ? normalizeEmojiUrl(rawSrc) : resolveEmojiImageUrl(alt);
    if (resolvedUrl.length > 0) {
      emojiCount++;
      segments.push({
        kind: 'emoji',
        text: alt,
        url: resolvedUrl,
        onlyEmoji: cls.indexOf('only-emoji') >= 0,
        custom: cls.indexOf('emoji-custom') >= 0 || resolvedUrl.indexOf('/original/') >= 0
      });
    } else if (alt.length > 0) {
      hasRealText = true;
      segments.push({
        kind: 'text',
        text: alt,
        url: '',
        onlyEmoji: false,
        custom: false
      });
    }

    lastIdx = match.index + tag.length;
    match = emojiTagRe.exec(fragment);
  }

  if (lastIdx < fragment.length) {
    const tailText = stripTagsKeepFlow(fragment.substring(lastIdx));
    if (tailText.length > 0) {
      if (tailText.trim().length > 0) {
        hasRealText = true;
      }
      segments.push({
        kind: 'text',
        text: tailText,
        url: '',
        onlyEmoji: false,
        custom: false
      });
    }
  }

  // Trim leading/trailing pure whitespace segments cleanly
  while (segments.length > 0 && segments[0].kind === 'text') {
    const trimmedStart = segments[0].text.replace(/^\s+/, '');
    if (trimmedStart.length === 0) {
      segments.shift();
    } else {
      segments[0].text = trimmedStart;
      break;
    }
  }
  while (segments.length > 0 && segments[segments.length - 1].kind === 'text') {
    const last = segments[segments.length - 1];
    const trimmedEnd = last.text.replace(/\s+$/, '');
    if (trimmedEnd.length === 0) {
      segments.pop();
    } else {
      last.text = trimmedEnd;
      break;
    }
  }

  // If paragraph contains ONLY emojis/stickers (no text) and <= 4 emojis, mark them large sticker style
  if (!hasRealText && emojiCount > 0 && emojiCount <= 4) {
    for (let i = 0; i < segments.length; i++) {
      if (segments[i].kind === 'emoji') {
        segments[i].onlyEmoji = true;
      }
    }
  }

  return segments;
}

// Converts raw Markdown text containing :shortcode: tokens into InlineSegment[] (used for live Composer Preview!)
export function parseShortcodePreviewSegments(rawText: string, dynamicMap?: Map<string, string>): InlineSegment[] {
  const segments: InlineSegment[] = [];
  if (rawText.length === 0) {
    return segments;
  }
  const re = /:([a-zA-Z0-9_+-]{2,32}):/g;
  let lastIdx = 0;
  let match: RegExpExecArray | null = re.exec(rawText);
  while (match !== null) {
    if (match.index > lastIdx) {
      segments.push({
        kind: 'text',
        text: rawText.substring(lastIdx, match.index),
        url: '',
        onlyEmoji: false,
        custom: false
      });
    }
    const name = match[1];
    const url = resolveEmojiImageUrl(name, dynamicMap);
    segments.push({
      kind: 'emoji',
      text: match[0],
      url: url,
      onlyEmoji: false,
      custom: url.indexOf('/original/') >= 0
    });
    lastIdx = match.index + match[0].length;
    match = re.exec(rawText);
  }
  if (lastIdx < rawText.length) {
    segments.push({
      kind: 'text',
      text: rawText.substring(lastIdx),
      url: '',
      onlyEmoji: false,
      custom: false
    });
  }
  return segments;
}

function extractInlineLinks(fragment: string): InlineLink[] {
  const links: InlineLink[] = [];
  const seen = new Set<string>();
  const re = /<a\b([^>]*)>([\s\S]*?)<\/a>/gi;
  let match: RegExpExecArray | null = re.exec(fragment);
  while (match !== null) {
    const attrs = match[1] || '';
    const inner = match[2] || '';
    const cls = getAttr(attrs, 'class');
    if (cls.indexOf('lightbox') >= 0 || cls.indexOf('anchor') >= 0) {
      match = re.exec(fragment);
      continue;
    }
    const href = getAttr(attrs, 'href');
    if (href.length > 0 && !href.startsWith('#') && !href.toLowerCase().startsWith('javascript:')) {
      const url = resolveDiscourseUrl(href);
      const label = cleanInlineText(inner) || url;
      if (!seen.has(url)) {
        seen.add(url);
        links.push({ label: label, url: url });
      }
    }
    match = re.exec(fragment);
  }
  return links;
}

function cleanInlineText(fragment: string): string {
  const withEmojis = replaceEmojisWithAlt(fragment);
  const text = withEmojis
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/p>\s*<p[^>]*>/gi, '\n\n')
    .replace(/<[^>]+>/g, '');
  const decoded = decodeHtmlEntities(text);
  const lines = decoded.split('\n');
  const cleanedLines: string[] = [];
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i].replace(/[ \t]+/g, ' ').trim();
    if (line.length > 0 || (cleanedLines.length > 0 && cleanedLines[cleanedLines.length - 1].length > 0)) {
      cleanedLines.push(line);
    }
  }
  return cleanedLines.join('\n').trim();
}

function isEmojiOrMetaImage(tag: string, src: string): boolean {
  const cls = getAttr(tag, 'class').toLowerCase();
  if (cls.indexOf('emoji') >= 0 || cls.indexOf('avatar') >= 0 || cls.indexOf('site-icon') >= 0) {
    return true;
  }
  if (src.indexOf('/images/emoji/') >= 0 || src.indexOf('/user_avatar/') >= 0) {
    return true;
  }
  return false;
}

function normalizeImageCaption(raw: string): string {
  const clean = raw.trim();
  if (clean.length === 0) {
    return '';
  }
  if (/^(image|img|photo|picture|unnamed|screenshot|cleanshot|wechatimg)([\s_-]*[a-z0-9.:-]+)?(\.[a-z0-9]{2,5})?$/i.test(clean)) {
    return '';
  }
  if (/^\d{3,4}\s*[×x]\s*\d{3,4}/i.test(clean)) {
    return '';
  }
  return clean;
}

function extractImagesFromFragment(fragment: string): ContentBlock[] {
  const imgs: ContentBlock[] = [];
  const seen = new Set<string>();

  // Lightbox wrappers first (contain full-res href + alt)
  const lbRe = /<a\b([^>]*class\s*=\s*["'][^"']*lightbox[^"']*["'][^>]*)>([\s\S]*?)<\/a>/gi;
  let m: RegExpExecArray | null = lbRe.exec(fragment);
  while (m !== null) {
    const aAttrs = m[1] || '';
    const inner = m[2] || '';
    const fullHref = getAttr(aAttrs, 'href');
    const title = getAttr(aAttrs, 'title');
    const imgMatch = inner.match(/<img\b[^>]*>/i);
    const imgSrc = imgMatch ? getAttr(imgMatch[0], 'src') : '';
    const imgAlt = imgMatch ? getAttr(imgMatch[0], 'alt') : '';
    const targetUrl = resolveDiscourseUrl(fullHref || imgSrc);
    if (targetUrl.length > 0 && !seen.has(targetUrl)) {
      seen.add(targetUrl);
      const blk = createEmptyBlock('image');
      blk.url = targetUrl;
      blk.title = normalizeImageCaption(title || imgAlt);
      imgs.push(blk);
    }
    if (imgSrc.length > 0) {
      seen.add(resolveDiscourseUrl(imgSrc));
    }
    m = lbRe.exec(fragment);
  }

  // Standalone images outside lightbox wrappers (avoid duplicating lightbox's optimized <img>)
  const withoutLightbox = fragment.replace(/<a\b[^>]*class\s*=\s*["'][^"']*lightbox[^"']*["'][^>]*>[\s\S]*?<\/a>/gi, '');
  const imgRe = /<img\b[^>]*>/gi;
  let im: RegExpExecArray | null = imgRe.exec(withoutLightbox);
  while (im !== null) {
    const tag = im[0];
    const src = getAttr(tag, 'src');
    if (src.length > 0 && !isEmojiOrMetaImage(tag, src)) {
      const resolved = resolveDiscourseUrl(src);
      if (!seen.has(resolved)) {
        seen.add(resolved);
        const blk = createEmptyBlock('image');
        blk.url = resolved;
        blk.title = normalizeImageCaption(getAttr(tag, 'alt') || getAttr(tag, 'title'));
        imgs.push(blk);
      }
    }
    im = imgRe.exec(withoutLightbox);
  }

  return imgs;
}

function parseQuoteBlock(fullTag: string, attrs: string, inner: string): ContentBlock {
  const blk = createEmptyBlock('quote');
  blk.quoteAuthor = getAttr(attrs, 'data-username');
  blk.quotePostNumber = Number(getAttr(attrs, 'data-post')) || 0;
  blk.quoteTopicId = Number(getAttr(attrs, 'data-topic')) || 0;

  // Extract quoted author's avatar from Discourse <div class="title"><img class="avatar" src="...">...</div>
  const titleMatch = fullTag.match(/<div\b[^>]*class\s*=\s*["'][^"']*title[^"']*["'][^>]*>([\s\S]*?)<\/div>/i);
  if (titleMatch && titleMatch[1]) {
    const avatarImg = titleMatch[1].match(/<img\b[^>]*class\s*=\s*["'][^"']*avatar[^"']*["'][^>]*>/i);
    if (avatarImg) {
      const avSrc = getAttr(avatarImg[0], 'src');
      if (avSrc.length > 0) {
        blk.quoteAvatarUrl = resolveAvatarUrl(avSrc, 48);
      }
    }
    if (blk.quoteAuthor.length === 0) {
      blk.quoteAuthor = cleanInlineText(titleMatch[1]).replace(/:$/, '').trim();
    }
  }

  // Remove the .title header inside Discourse <aside class="quote">
  const bodyWithoutTitle = inner.replace(/<div\b[^>]*class\s*=\s*["'][^"']*title[^"']*["'][^>]*>[\s\S]*?<\/div>/i, '');
  const sanitizedQuote = bodyWithoutTitle
    .replace(/<div\b[^>]*class\s*=\s*["'][^"']*meta[^"']*["'][^>]*>[\s\S]*?<\/div>/gi, '')
    .replace(/<span\b[^>]*class\s*=\s*["'][^"']*informations[^"']*["'][^>]*>[\s\S]*?<\/span>/gi, '');
  const quoteImgs = extractImagesFromFragment(sanitizedQuote);
  for (let i = 0; i < quoteImgs.length; i++) {
    blk.images.push({ url: quoteImgs[i].url, caption: quoteImgs[i].title });
  }
  const withoutLightbox = sanitizedQuote.replace(/<a\b[^>]*class\s*=\s*["'][^"']*lightbox[^"']*["'][^>]*>[\s\S]*?<\/a>/gi, '');
  blk.text = cleanInlineText(withoutLightbox);
  blk.segments = parseInlineSegments(withoutLightbox);
  blk.links = extractInlineLinks(withoutLightbox);
  return blk;
}

function parseOneboxBlock(attrs: string, inner: string): ContentBlock {
  const blk = createEmptyBlock('onebox');
  const srcUrl = getAttr(attrs, 'data-onebox-src');
  const linkMatch = inner.match(/<a\b[^>]*href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)<\/a>/i);
  blk.url = resolveDiscourseUrl(srcUrl || (linkMatch ? decodeHtmlEntities(linkMatch[1]) : ''));

  const hMatch = inner.match(/<h[34][^>]*>([\s\S]*?)<\/h[34]>/i);
  blk.title = hMatch ? cleanInlineText(hMatch[1]) : (linkMatch ? cleanInlineText(linkMatch[2]) : blk.url);

  const pMatch = inner.match(/<p[^>]*>([\s\S]*?)<\/p>/i);
  blk.text = pMatch ? cleanInlineText(pMatch[1]) : '';
  return blk;
}

function parseTableAsList(tableInner: string): ContentBlock {
  const blk = createEmptyBlock('list');
  const rows: string[] = [];
  const trRe = /<tr\b[^>]*>([\s\S]*?)<\/tr>/gi;
  let rm: RegExpExecArray | null = trRe.exec(tableInner);
  while (rm !== null) {
    const rowHtml = rm[1] || '';
    const cells: string[] = [];
    const cellRe = /<t[hd]\b[^>]*>([\s\S]*?)<\/t[hd]>/gi;
    let cm: RegExpExecArray | null = cellRe.exec(rowHtml);
    while (cm !== null) {
      cells.push(cleanInlineText(cm[1] || ''));
      cm = cellRe.exec(rowHtml);
    }
    if (cells.length > 0) {
      rows.push(cells.join(' | '));
    }
    rm = trRe.exec(tableInner);
  }
  blk.items = rows;
  blk.text = rows.join('\n');
  return blk;
}

interface TokenMatch {
  start: number;
  end: number;
  block: ContentBlock;
  extraBlocks: ContentBlock[];
}

function findNextSpecialBlock(html: string, fromIndex: number): TokenMatch | undefined {
  const slice = html.substring(fromIndex);
  const patterns: RegExp[] = [
    /<aside\b([^>]*class\s*=\s*["'][^"']*quote[^"']*["'][^>]*)>([\s\S]*?)<\/aside>/i,
    /<aside\b([^>]*class\s*=\s*["'][^"']*onebox[^"']*["'][^>]*)>([\s\S]*?)<\/aside>/i,
    /<details\b[^>]*>([\s\S]*?)<\/details>/i,
    /<pre\b[^>]*>\s*<code\b[^>]*>([\s\S]*?)<\/code>\s*<\/pre>/i,
    /<pre\b[^>]*>([\s\S]*?)<\/pre>/i,
    /<blockquote\b[^>]*>([\s\S]*?)<\/blockquote>/i,
    /<(ul|ol)\b[^>]*>([\s\S]*?)<\/\1>/i,
    /<table\b[^>]*>([\s\S]*?)<\/table>/i,
    /<h([1-4])\b[^>]*>([\s\S]*?)<\/h\1>/i,
    /<hr\b[^>]*\/?>/i
  ];

  let bestIndex = -1;
  let bestPatternIdx = -1;
  let bestMatch: RegExpExecArray | null = null;

  for (let i = 0; i < patterns.length; i++) {
    const m = patterns[i].exec(slice);
    if (m !== null && (bestIndex === -1 || m.index < bestIndex)) {
      bestIndex = m.index;
      bestPatternIdx = i;
      bestMatch = m;
    }
  }

  if (bestMatch === null || bestIndex < 0) {
    return undefined;
  }

  const absStart = fromIndex + bestIndex;
  const absEnd = absStart + bestMatch[0].length;
  const extraBlocks: ContentBlock[] = [];

  if (bestPatternIdx === 0) {
    return {
      start: absStart,
      end: absEnd,
      block: parseQuoteBlock(bestMatch[0], bestMatch[1] || '', bestMatch[2] || ''),
      extraBlocks: extraBlocks
    };
  }
  if (bestPatternIdx === 1) {
    return {
      start: absStart,
      end: absEnd,
      block: parseOneboxBlock(bestMatch[1] || '', bestMatch[2] || ''),
      extraBlocks: extraBlocks
    };
  }
  if (bestPatternIdx === 2) {
    const inner = bestMatch[1] || '';
    const sumMatch = inner.match(/<summary\b[^>]*>([\s\S]*?)<\/summary>/i);
    const title = sumMatch ? cleanInlineText(sumMatch[1]) : '展开详情';
    const bodyHtml = sumMatch ? inner.replace(sumMatch[0], '') : inner;
    const blk = createEmptyBlock('details');
    blk.title = title;
    blk.text = cleanInlineText(bodyHtml);
    blk.segments = parseInlineSegments(bodyHtml);
    blk.links = extractInlineLinks(bodyHtml);
    const imgs = extractImagesFromFragment(bodyHtml);
    for (let k = 0; k < imgs.length; k++) {
      extraBlocks.push(imgs[k]);
    }
    return { start: absStart, end: absEnd, block: blk, extraBlocks: extraBlocks };
  }
  if (bestPatternIdx === 3 || bestPatternIdx === 4) {
    const blk = createEmptyBlock('code');
    blk.text = decodeHtmlEntities((bestMatch[1] || '').replace(/<[^>]+>/g, '')).trim();
    return { start: absStart, end: absEnd, block: blk, extraBlocks: extraBlocks };
  }
  if (bestPatternIdx === 5) {
    const blk = createEmptyBlock('quote');
    blk.text = cleanInlineText(bestMatch[1] || '');
    blk.segments = parseInlineSegments(bestMatch[1] || '');
    blk.links = extractInlineLinks(bestMatch[1] || '');
    return { start: absStart, end: absEnd, block: blk, extraBlocks: extraBlocks };
  }
  if (bestPatternIdx === 6) {
    const isOrdered = (bestMatch[1] || '').toLowerCase() === 'ol';
    const listInner = bestMatch[2] || '';
    const items: string[] = [];
    const liRe = /<li\b[^>]*>([\s\S]*?)<\/li>/gi;
    let lm: RegExpExecArray | null = liRe.exec(listInner);
    let idx = 1;
    while (lm !== null) {
      const txt = cleanInlineText(lm[1] || '');
      if (txt.length > 0) {
        items.push(isOrdered ? `${idx}. ${txt}` : `• ${txt}`);
        idx++;
      }
      lm = liRe.exec(listInner);
    }
    const blk = createEmptyBlock('list');
    blk.items = items;
    blk.text = items.join('\n');
    blk.links = extractInlineLinks(listInner);
    return { start: absStart, end: absEnd, block: blk, extraBlocks: extraBlocks };
  }
  if (bestPatternIdx === 7) {
    return {
      start: absStart,
      end: absEnd,
      block: parseTableAsList(bestMatch[1] || ''),
      extraBlocks: extraBlocks
    };
  }
  if (bestPatternIdx === 8) {
    const blk = createEmptyBlock('heading');
    blk.headingLevel = Number(bestMatch[1]) || 2;
    blk.text = cleanInlineText(bestMatch[2] || '');
    blk.segments = parseInlineSegments(bestMatch[2] || '');
    return { start: absStart, end: absEnd, block: blk, extraBlocks: extraBlocks };
  }

  return {
    start: absStart,
    end: absEnd,
    block: createEmptyBlock('divider'),
    extraBlocks: extraBlocks
  };
}

function appendProseFragment(fragment: string, out: ContentBlock[]): void {
  if (fragment.trim().length === 0) {
    return;
  }
  // Remove lightbox meta divs so image dimensions don't pollute prose text
  const sanitized = fragment
    .replace(/<div\b[^>]*class\s*=\s*["'][^"']*meta[^"']*["'][^>]*>[\s\S]*?<\/div>/gi, '')
    .replace(/<span\b[^>]*class\s*=\s*["'][^"']*informations[^"']*["'][^>]*>[\s\S]*?<\/span>/gi, '');

  const imgs = extractImagesFromFragment(sanitized);
  const withoutLightbox = sanitized.replace(/<a\b[^>]*class\s*=\s*["'][^"']*lightbox[^"']*["'][^>]*>[\s\S]*?<\/a>/gi, '');

  const paragraphs = withoutLightbox.split(/<\/p>/i);
  for (let i = 0; i < paragraphs.length; i++) {
    const part = paragraphs[i];
    const txt = cleanInlineText(part);
    const segments = parseInlineSegments(part);
    const links = extractInlineLinks(part);
    if (txt.length > 0 || segments.length > 0) {
      const blk = createEmptyBlock('paragraph');
      blk.text = txt;
      blk.segments = segments;
      blk.links = links;
      out.push(blk);
    }
  }

  for (let i = 0; i < imgs.length; i++) {
    out.push(imgs[i]);
  }
}

// Merges consecutive standalone 'image' blocks into a single horizontal 'image_gallery' row
// so multi-photo replies render compactly on ONE scrollable line.
export function mergeImageBlocksIntoGalleries(blocks: ContentBlock[]): ContentBlock[] {
  const merged: ContentBlock[] = [];
  let i = 0;
  while (i < blocks.length) {
    if (blocks[i].kind === 'image') {
      const run: ImageGalleryItem[] = [];
      let j = i;
      while (j < blocks.length && blocks[j].kind === 'image') {
        run.push({ url: blocks[j].url, caption: blocks[j].title });
        j++;
      }
      if (run.length >= 2) {
        const gallery = createEmptyBlock('image_gallery');
        gallery.images = run;
        merged.push(gallery);
      } else {
        merged.push(blocks[i]);
      }
      i = j;
    } else {
      merged.push(blocks[i]);
      i++;
    }
  }
  return merged;
}

// Collects every image across a parsed post (single images, galleries, quote images) in display order
// so tapping any image lets the user swipe left/right across all images in the post!
export function collectAllPostImages(blocks: ContentBlock[]): ImageGalleryItem[] {
  const out: ImageGalleryItem[] = [];
  const seen = new Set<string>();
  for (let i = 0; i < blocks.length; i++) {
    const b = blocks[i];
    if (b.kind === 'image' && b.url.length > 0) {
      if (!seen.has(b.url)) {
        seen.add(b.url);
        out.push({ url: b.url, caption: b.title });
      }
    } else if ((b.kind === 'image_gallery' || b.kind === 'quote') && b.images.length > 0) {
      for (let k = 0; k < b.images.length; k++) {
        const it = b.images[k];
        if (it.url.length > 0 && !seen.has(it.url)) {
          seen.add(it.url);
          out.push(it);
        }
      }
    }
  }
  return out;
}

export function parseDiscourseCookedHtml(cookedHtml: string): ContentBlock[] {
  if (cookedHtml.trim().length === 0) {
    return [];
  }
  const out: ContentBlock[] = [];
  let cursor = 0;

  while (cursor < cookedHtml.length) {
    const found = findNextSpecialBlock(cookedHtml, cursor);
    if (!found) {
      appendProseFragment(cookedHtml.substring(cursor), out);
      break;
    }
    if (found.start > cursor) {
      appendProseFragment(cookedHtml.substring(cursor, found.start), out);
    }
    const blk = found.block;
    if (blk.kind === 'divider' || blk.text.length > 0 || blk.segments.length > 0 || blk.title.length > 0 || blk.items.length > 0 || blk.url.length > 0 || blk.images.length > 0) {
      out.push(blk);
    }
    for (let j = 0; j < found.extraBlocks.length; j++) {
      out.push(found.extraBlocks[j]);
    }
    cursor = found.end;
  }

  return mergeImageBlocksIntoGalleries(out);
}
