export type ContentBlockKind =
  'paragraph'
  | 'heading'
  | 'quote'
  | 'code'
  | 'image'
  | 'image_gallery'
  | 'list'
  | 'details'
  | 'onebox'
  | 'divider';

export interface InlineLink {
  label: string;
  url: string;
}

export interface InlineSegment {
  kind: 'text' | 'emoji';
  text: string;
  url: string;
  onlyEmoji: boolean;
  custom: boolean;
}

export interface ImageGalleryItem {
  url: string;
  caption: string;
}

export interface ContentBlock {
  kind: ContentBlockKind;
  text: string;
  segments: InlineSegment[];
  title: string;
  url: string;
  images: ImageGalleryItem[];
  items: string[];
  links: InlineLink[];
  quoteAuthor: string;
  quoteAvatarUrl: string;
  quotePostNumber: number;
  quoteTopicId: number;
  headingLevel: number;
}

export function createEmptyBlock(kind: ContentBlockKind): ContentBlock {
  return {
    kind: kind,
    text: '',
    segments: [],
    title: '',
    url: '',
    images: [],
    items: [],
    links: [],
    quoteAuthor: '',
    quoteAvatarUrl: '',
    quotePostNumber: 0,
    quoteTopicId: 0,
    headingLevel: 2
  };
}
