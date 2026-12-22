import {
  buildReactionEmojiList,
  createBuiltinEmojiCatalog,
  DEFAULT_VALID_REACTIONS,
  DiscourseEmoji,
  EmojiCatalogData,
  EmojiGroup,
  resolveEmojiImageUrl
} from '../core/EmojiCatalog';
import { UscfApiService } from './UscfApiService';

export const STORAGE_EMOJI_CATALOG_REV: string = 'uscfEmojiCatalogRev';

// Singleton store caching live /emojis.json custom stickers + standard emojis and live valid_reactions.
export class EmojiStore {
  private static catalog: EmojiCatalogData = createBuiltinEmojiCatalog();
  private static validReactions: string[] = DEFAULT_VALID_REACTIONS.slice();
  private static loadedFromServer: boolean = false;
  private static loadingPromise: Promise<void> | undefined = undefined;

  public static getEmojiUrl(nameOrShortcode: string): string {
    return resolveEmojiImageUrl(nameOrShortcode, EmojiStore.catalog.urlByName);
  }

  public static getValidReactions(): string[] {
    return EmojiStore.validReactions;
  }

  public static getReactionEmojis(): DiscourseEmoji[] {
    return buildReactionEmojiList(EmojiStore.validReactions, EmojiStore.catalog.urlByName);
  }

  public static getCustomStickers(): DiscourseEmoji[] {
    return EmojiStore.catalog.customEmojis;
  }

  public static getGroups(): EmojiGroup[] {
    return EmojiStore.catalog.groups;
  }

  public static getUrlMap(): Map<string, string> {
    return EmojiStore.catalog.urlByName;
  }

  public static updateValidReactions(nextValid: string[]): void {
    if (nextValid.length === 0) {
      return;
    }
    EmojiStore.validReactions = nextValid.slice();
    // Refresh the curated reactions group in place
    for (let i = 0; i < EmojiStore.catalog.groups.length; i++) {
      if (EmojiStore.catalog.groups[i].id === 'reactions') {
        EmojiStore.catalog.groups[i] = {
          id: 'reactions',
          title: '常用回应',
          emojis: buildReactionEmojiList(EmojiStore.validReactions, EmojiStore.catalog.urlByName)
        };
        break;
      }
    }
    EmojiStore.bumpRevision();
  }

  public static searchEmojis(query: string): DiscourseEmoji[] {
    const clean = query.trim().toLowerCase();
    if (clean.length === 0) {
      return EmojiStore.catalog.customEmojis;
    }
    const out: DiscourseEmoji[] = [];
    const seen = new Set<string>();
    const groups = EmojiStore.catalog.groups;
    for (let g = 0; g < groups.length; g++) {
      const list = groups[g].emojis;
      for (let i = 0; i < list.length; i++) {
        const item = list[i];
        if (seen.has(item.name)) {
          continue;
        }
        if (item.name.toLowerCase().indexOf(clean) >= 0 || item.label.toLowerCase().indexOf(clean) >= 0) {
          seen.add(item.name);
          out.push(item);
          if (out.length >= 60) {
            return out;
          }
        }
      }
    }
    return out;
  }

  public static async ensureLoaded(): Promise<void> {
    if (EmojiStore.loadedFromServer) {
      return;
    }
    if (EmojiStore.loadingPromise) {
      return EmojiStore.loadingPromise;
    }
    EmojiStore.loadingPromise = UscfApiService.getInstance().fetchEmojisCatalog()
      .then((data: EmojiCatalogData) => {
        EmojiStore.catalog = data;
        EmojiStore.loadedFromServer = true;
        // Re-sync reaction group with any server-discovered validReactions
        EmojiStore.updateValidReactions(EmojiStore.validReactions);
      })
      .catch(() => {
        // Keep built-in official USCF catalog silently on transient error
      })
      .finally(() => {
        EmojiStore.loadingPromise = undefined;
      });
    return EmojiStore.loadingPromise;
  }

  private static bumpRevision(): void {
    const prev = AppStorage.get<number>(STORAGE_EMOJI_CATALOG_REV) ?? 0;
    AppStorage.setOrCreate(STORAGE_EMOJI_CATALOG_REV, prev + 1);
  }
}
