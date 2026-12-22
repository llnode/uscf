export interface FeedSortChipSpec {
  id: string;
  label: string;
}

export interface SortBarLayoutResult {
  inlineChips: FeedSortChipSpec[];
  overflowChips: FeedSortChipSpec[];
  collapsed: boolean;
  dropdownLabel: string;
  dropdownActive: boolean;
}

// Homepage top modes matching www.uscardforum.com (default = categories)
export const HOME_SORT_SPECS: FeedSortChipSpec[] = [
  { id: 'categories', label: '类别' },
  { id: 'latest', label: '最新' },
  { id: 'hot', label: '热门' },
  { id: 'new', label: '新帖' },
  { id: 'unread', label: '未读' },
  { id: 'top', label: '榜单' }
];

// Category topic list sort modes matching www.uscardforum.com/c/{slug}/{id}/l/{sort}
export const CATEGORY_SORT_SPECS: FeedSortChipSpec[] = [
  { id: 'latest', label: '最新' },
  { id: 'hot', label: '热门' },
  { id: 'new', label: '新帖' },
  { id: 'unread', label: '未读' },
  { id: 'top', label: '榜单' }
];

const CHIP_WIDTH_VP: number = 46;
const DROPDOWN_CHIP_WIDTH_VP: number = 58;
const PILL_CHROME_VP: number = 12;

export function findSortLabel(specs: FeedSortChipSpec[], id: string, fallback: string = '更多'): string {
  for (let i = 0; i < specs.length; i++) {
    if (specs[i].id === id) {
      return specs[i].label;
    }
  }
  return fallback;
}

// Tiktoq-style adaptive segmented pill calculation:
// - If all primary chips fit in `availableWidthVp`, render every chip inline.
// - Otherwise fold excess chips behind a trailing `更多▾` (or `[activeLabel]▾` when the active chip is folded
//   or when space only permits a single compact dropdown capsule), so clicking opens a Liquid Glass popup with ALL choices.
export function computeSortBarLayout(
  availableWidthVp: number,
  specs: FeedSortChipSpec[],
  activeId: string,
  primaryVisibleCap: number = 4
): SortBarLayoutResult {
  const safeW = isNaN(availableWidthVp) || availableWidthVp <= 0 ? 220 : availableWidthVp;
  const fullCount = specs.length;
  const fullNeeded = PILL_CHROME_VP + fullCount * CHIP_WIDTH_VP;

  if (safeW >= fullNeeded) {
    return {
      inlineChips: specs.slice(),
      overflowChips: [],
      collapsed: false,
      dropdownLabel: '',
      dropdownActive: false
    };
  }

  // Reserve room for trailing dropdown trigger; calculate how many leading inline chips fit cleanly
  const spaceForInline = safeW - PILL_CHROME_VP - DROPDOWN_CHIP_WIDTH_VP;
  const maxFit = Math.max(0, Math.min(primaryVisibleCap, Math.floor(spaceForInline / CHIP_WIDTH_VP)));

  // If space is very tight (< 2 inline chips + dropdown, e.g. CategoryTopicsView right side inside 272vp split column),
  // collapse cleanly into a single crisp Tiktoq selector capsule `[activeLabel] ▾` showing ALL choices on tap!
  const inlineCount = maxFit >= 2 ? maxFit : 0;
  const inlineChips = specs.slice(0, inlineCount);
  const overflowChips = specs.slice(inlineCount);

  let activeInInline = false;
  for (let i = 0; i < inlineChips.length; i++) {
    if (inlineChips[i].id === activeId) {
      activeInInline = true;
      break;
    }
  }

  const activeLabel = findSortLabel(specs, activeId, specs.length > 0 ? specs[0].label : '全部');
  const dropdownActive = !activeInInline;
  const dropdownLabel = inlineCount === 0
    ? activeLabel
    : (dropdownActive ? activeLabel : '更多');

  return {
    inlineChips: inlineChips,
    overflowChips: overflowChips,
    collapsed: true,
    dropdownLabel: dropdownLabel,
    dropdownActive: dropdownActive
  };
}
