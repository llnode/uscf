import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const projectRoot = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const etsRoot = path.join(projectRoot, 'entry', 'src', 'main', 'ets');

// Copy pure core/model .ets modules to a temp dir as .ts so Node 24 executes the exact source files
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'uscf-tests-'));
const filesToMirror = [
  'model/DiscourseModels.ets',
  'model/ContentBlock.ets',
  'core/EmojiCatalog.ets',
  'core/DiscourseParsers.ets',
  'core/DiscourseHtmlParser.ets',
  'core/BridgeProtocol.ets',
  'core/TopicProgressStore.ets',
  'core/WorkspaceLayoutPolicy.ets',
  'core/FeedSortPolicy.ets',
  'core/AppIconPolicy.ets'
];

for (const rel of filesToMirror) {
  const srcPath = path.join(etsRoot, rel);
  const dstPath = path.join(tmpDir, rel.replace(/\.ets$/, '.ts'));
  fs.mkdirSync(path.dirname(dstPath), { recursive: true });
  let content = fs.readFileSync(srcPath, 'utf8');
  content = content.replace(/(from\s+['"]\.\.?\/[^'"]+)(['"])/g, '$1.ts$2');
  // Strip TypeScript enums in BridgeModels only if needed (Node 24 --experimental-transform-types handles enums)
  fs.writeFileSync(dstPath, content, 'utf8');
}

const parsers = await import(pathToFileURL(path.join(tmpDir, 'core/DiscourseParsers.ts')).href);
const htmlParser = await import(pathToFileURL(path.join(tmpDir, 'core/DiscourseHtmlParser.ts')).href);
const bridge = await import(pathToFileURL(path.join(tmpDir, 'core/BridgeProtocol.ts')).href);
const emojiCatalog = await import(pathToFileURL(path.join(tmpDir, 'core/EmojiCatalog.ts')).href);
const progressStore = await import(pathToFileURL(path.join(tmpDir, 'core/TopicProgressStore.ts')).href);
const layoutPolicy = await import(pathToFileURL(path.join(tmpDir, 'core/WorkspaceLayoutPolicy.ts')).href);
const feedSortPolicy = await import(pathToFileURL(path.join(tmpDir, 'core/FeedSortPolicy.ts')).href);
const iconPolicy = await import(pathToFileURL(path.join(tmpDir, 'core/AppIconPolicy.ts')).href);

let passed = 0;
function test(name, fn) {
  try {
    fn();
    passed++;
    console.log(`PASS: ${name}`);
  } catch (err) {
    console.error(`FAIL: ${name}`);
    throw err;
  }
}

test('URL resolution and pagination .json insertion', () => {
  assert.equal(parsers.resolveDiscourseUrl('/latest.json'), 'https://www.uscardforum.com/latest.json');
  assert.equal(parsers.resolveDiscourseUrl('//cdn.example.com/a.png'), 'https://cdn.example.com/a.png');
  assert.equal(parsers.resolveAvatarUrl('/user_avatar/www.uscardforum.com/alice/{size}/123.png', 96),
    'https://www-cdn.uscardforum.com/user_avatar/www.uscardforum.com/alice/96/123.png');
  // CJK usernames in Discourse avatar_template must be percent-encoded without double-encoding %XX
  assert.equal(
    parsers.resolveAvatarUrl('/user_avatar/www.uscardforum.com/皮卡丘/{size}/10945_2.png', 96),
    'https://www-cdn.uscardforum.com/user_avatar/www.uscardforum.com/%E7%9A%AE%E5%8D%A1%E4%B8%98/96/10945_2.png'
  );
  assert.equal(
    parsers.resolveAvatarUrl('/letter_avatar_proxy/v4/letter/%E4%B8%80/f0a357/{size}.png', 96),
    'https://www-cdn.uscardforum.com/letter_avatar_proxy/v4/letter/%E4%B8%80/f0a357/96.png'
  );
  assert.equal(
    parsers.encodeUrlSafely('https://www-cdn.uscardforum.com/user_avatar/www.uscardforum.com/撸卡小菜鸡/96/1.png'),
    'https://www-cdn.uscardforum.com/user_avatar/www.uscardforum.com/%E6%92%B8%E5%8D%A1%E5%B0%8F%E8%8F%9C%E9%B8%A1/96/1.png'
  );
  assert.equal(parsers.normalizeMoreTopicsUrl('/latest?no_definitions=true&page=1'),
    '/latest.json?no_definitions=true&page=1');
  assert.equal(parsers.normalizeMoreTopicsUrl('/c/credit-cards/5/l/latest.json?page=2'),
    '/c/credit-cards/5/l/latest.json?page=2');
});

test('Internal USCF topic link extraction', () => {
  const p1 = parsers.parseInternalTopicLink('https://www.uscardforum.com/t/topic/288888/42');
  assert.deepEqual(p1, { topicId: 288888, postNumber: 42 });
  const p2 = parsers.parseInternalTopicLink('/t/chase-sapphire-dp/12345');
  assert.deepEqual(p2, { topicId: 12345, postNumber: 1 });
  assert.equal(parsers.parseInternalTopicLink('https://www.chase.com/t/123'), undefined);
});

test('Trust level badges and compact counters', () => {
  assert.equal(parsers.getTrustLevelMeta(0).label, '新手');
  assert.equal(parsers.getTrustLevelMeta(1).label, '银卡');
  assert.equal(parsers.getTrustLevelMeta(2).label, '金卡');
  assert.equal(parsers.getTrustLevelMeta(3).label, '白金');
  assert.equal(parsers.getTrustLevelMeta(4).label, '钛金');
  assert.equal(parsers.formatCompactCount(950), '950');
  assert.equal(parsers.formatCompactCount(1500), '1.5k');
  assert.equal(parsers.formatCompactCount(20000), '2w');
});

test('Relative time formatting', () => {
  const now = Date.parse('2026-12-22T06:00:00.000Z');
  assert.equal(parsers.formatRelativeTime('2026-12-22T05:59:30.000Z', now), '刚刚');
  assert.equal(parsers.formatRelativeTime('2026-12-22T05:45:00.000Z', now), '15分钟前');
  assert.equal(parsers.formatRelativeTime('2026-12-22T02:00:00.000Z', now), '4小时前');
  assert.equal(parsers.formatRelativeTime('2026-12-19T06:00:00.000Z', now), '3天前');
  assert.equal(parsers.formatRelativeTime('2025-05-01T18:00:00.000Z', now), '2025-05-01');
});

test('Parse categories JSON including subcategories', () => {
  const json = JSON.stringify({
    category_list: {
      categories: [
        {
          id: 5,
          name: '玩卡',
          slug: 'credit-cards',
          color: '0088CC',
          text_color: 'FFFFFF',
          topic_count: 12345,
          post_count: 99999,
          description_text: '信用卡申请、开卡奖励与 DP',
          subcategory_list: [
            {
              id: 51,
              name: 'Chase',
              slug: 'chase',
              color: '1D4ED8',
              topic_count: 800,
              post_count: 9000,
              parent_category_id: 5
            }
          ]
        }
      ]
    }
  });
  const cats = parsers.parseCategoriesJson(json);
  assert.equal(cats.length, 1);
  assert.equal(cats[0].color, '#0088CC');
  assert.equal(cats[0].subcategories.length, 1);
  assert.equal(cats[0].subcategories[0].name, 'Chase');
  const map = parsers.flattenCategoryMap(cats);
  assert.equal(map.get(51)?.slug, 'chase');
});

test('Parse topic list JSON with posters and pagination', () => {
  const json = JSON.stringify({
    users: [
      { id: 101, username: 'titanium_op', name: 'OP', avatar_template: '/user_avatar/www.uscardforum.com/titanium_op/{size}/1.png', trust_level: 4 }
    ],
    topic_list: {
      can_create_topic: true,
      more_topics_url: '/latest?no_definitions=true&page=1',
      topics: [
        {
          id: 300001,
          title: 'Chase CSR 最新 DP 汇总',
          slug: 'chase-csr-dp',
          posts_count: 185,
          reply_count: 184,
          views: 15200,
          like_count: 92,
          category_id: 5,
          pinned: true,
          tags: ['chase', 'dp'],
          excerpt: '测试 <b>加粗</b> &amp; 汇总',
          posters: [{ user_id: 101, description: 'Original Poster, Most Recent Poster' }]
        }
      ]
    }
  });
  const res = parsers.parseTopicListJson(json);
  assert.equal(res.canCreateTopic, true);
  assert.equal(res.moreTopicsUrl, '/latest.json?no_definitions=true&page=1');
  assert.equal(res.topics.length, 1);
  assert.equal(res.topics[0].authorUsername, 'titanium_op');
  assert.equal(res.topics[0].excerpt, '测试 加粗 & 汇总');
  assert.deepEqual(res.topics[0].tags, ['chase', 'dp']);
});

test('Parse topic detail JSON with stream, likes, and bookmark_id', () => {
  const json = JSON.stringify({
    id: 300001,
    title: 'Amex 白金报销指南',
    slug: 'amex-plat',
    category_id: 5,
    posts_count: 250,
    views: 9800,
    details: { can_create_post: true, created_by: { username: 'lz_user' } },
    post_stream: {
      stream: [1001, 1002, 1003, 1004],
      posts: [
        {
          id: 1001,
          post_number: 1,
          username: 'lz_user',
          name: '楼主',
          avatar_template: '/avatar/{size}.png',
          cooked: '<p>主楼内容</p>',
          trust_level: 3,
          bookmarked: true,
          bookmark_id: 7788,
          actions_summary: [{ id: 2, count: 18, acted: true, can_act: true }]
        }
      ]
    }
  });
  const detail = parsers.parseTopicDetailJson(json);
  assert.equal(detail.authorUsername, 'lz_user');
  assert.deepEqual(detail.stream, [1001, 1002, 1003, 1004]);
  assert.equal(detail.posts[0].liked, true);
  assert.equal(detail.posts[0].likeCount, 18);
  assert.equal(detail.posts[0].bookmarked, true);
  assert.equal(detail.posts[0].bookmarkId, 7788);
});

test('Parse Discourse cooked HTML into structured native ContentBlocks', () => {
  const cooked = `
    <p>欢迎来看 <strong>Amex</strong> DP <img src="/images/emoji/twemoji/joy.png" class="emoji" alt=":joy:">，详情参考 <a href="/t/topic/12345/6">原帖链接</a>。</p>
    <aside class="quote no-group" data-username="bob" data-post="12" data-topic="300001">
      <div class="title">bob:</div>
      <blockquote><p>这是引用的高楼 DP 内容</p></blockquote>
    </aside>
    <details><summary>点击展开 Referral 代码</summary><p>隐藏内容 <code>ABC-123</code></p></details>
    <pre><code>curl https://example.com</code></pre>
    <p><a class="lightbox" href="/uploads/default/original/1X/card.png" title="卡片截图"><img src="/uploads/default/optimized/1X/card.png" alt="card"></a></p>
    <ul><li>第一条</li><li>第二条</li></ul>
    <table><tr><th>卡名</th><th>年费</th></tr><tr><td>CSR</td><td>$550</td></tr></table>
  `;
  const blocks = htmlParser.parseDiscourseCookedHtml(cooked);
  const kinds = blocks.map(b => b.kind);
  assert.ok(kinds.includes('paragraph'));
  assert.ok(kinds.includes('quote'));
  assert.ok(kinds.includes('details'));
  assert.ok(kinds.includes('code'));
  assert.ok(kinds.includes('image'));
  assert.ok(kinds.includes('list'));

  const para = blocks.find(b => b.kind === 'paragraph');
  assert.ok(para.text.includes(':joy:'));
  assert.equal(para.links[0].url, 'https://www.uscardforum.com/t/topic/12345/6');

  const quote = blocks.find(b => b.kind === 'quote');
  assert.equal(quote.quoteAuthor, 'bob');
  assert.equal(quote.quotePostNumber, 12);
  assert.ok(quote.text.includes('高楼 DP'));

  const details = blocks.find(b => b.kind === 'details');
  assert.equal(details.title, '点击展开 Referral 代码');
  assert.ok(details.text.includes('ABC-123'));

  const img = blocks.find(b => b.kind === 'image');
  assert.equal(img.url, 'https://www.uscardforum.com/uploads/default/original/1X/card.png');
  assert.equal(img.title, '卡片截图');
  // Single lightbox with different original/optimized URLs must NOT duplicate into an image_gallery
  assert.equal(blocks.filter(b => b.kind === 'image' || b.kind === 'image_gallery').length, 1);

  const genericImgBlocks = htmlParser.parseDiscourseCookedHtml('<p><a class="lightbox" href="/uploads/a.png" title="image"><img src="/uploads/a.png" alt="image"></a></p>');
  assert.equal(genericImgBlocks.length, 1);
  assert.equal(genericImgBlocks[0].title, '');
});

test('Multi-image replies merge into a single horizontal image_gallery and collectAllPostImages preserves order', () => {
  const multiPhotoHtml = `
    <p>实测三张卡片开箱：</p>
    <p>
      <div class="lightbox-wrapper"><a class="lightbox" href="/uploads/default/original/1X/p1.jpg" title="卡片正面"><img src="/uploads/default/optimized/1X/p1.jpg"></a></div>
      <div class="lightbox-wrapper"><a class="lightbox" href="/uploads/default/original/1X/p2.jpg" title="卡片背面"><img src="/uploads/default/optimized/1X/p2.jpg"></a></div>
      <div class="lightbox-wrapper"><a class="lightbox" href="/uploads/default/original/1X/p3.jpg" title="IMG_001.JPG"><img src="/uploads/default/optimized/1X/p3.jpg"></a></div>
    </p>
    <aside class="quote no-group" data-username="皮卡丘" data-post="5" data-topic="547430">
      <div class="title"><img src="/user_avatar/www.uscardforum.com/皮卡丘/48/10945_2.png" class="avatar"> 皮卡丘:</div>
      <blockquote><p>楼上好评 <a class="lightbox" href="/uploads/default/original/1X/q1.png"><img src="/uploads/default/optimized/1X/q1.png"></a></p></blockquote>
    </aside>
  `;
  const blocks = htmlParser.parseDiscourseCookedHtml(multiPhotoHtml);
  const gallery = blocks.find(b => b.kind === 'image_gallery');
  assert.ok(gallery, 'Expected consecutive images to merge into image_gallery');
  assert.equal(gallery.images.length, 3);
  assert.equal(gallery.images[0].url, 'https://www.uscardforum.com/uploads/default/original/1X/p1.jpg');
  assert.equal(gallery.images[0].caption, '卡片正面');
  assert.equal(gallery.images[2].caption, '');

  const quote = blocks.find(b => b.kind === 'quote');
  assert.equal(
    quote.quoteAvatarUrl,
    'https://www-cdn.uscardforum.com/user_avatar/www.uscardforum.com/%E7%9A%AE%E5%8D%A1%E4%B8%98/48/10945_2.png'
  );
  assert.equal(quote.images.length, 1);

  const allImgs = htmlParser.collectAllPostImages(blocks);
  assert.equal(allImgs.length, 4);
  assert.equal(allImgs[3].url, 'https://www.uscardforum.com/uploads/default/original/1X/q1.png');
});

test('Parse notifications without @ prefix on grouped counts and handle reactions', () => {
  const json = JSON.stringify({
    notifications: [
      { id: 1, notification_type: 2, read: false, created_at: '2026-12-20T00:00:00Z', topic_id: 10, post_number: 2, data: { display_username: '6 个回复', topic_title: '保号帖子' } },
      { id: 2, notification_type: 25, read: false, created_at: '2026-12-20T00:00:00Z', topic_id: 11, post_number: 3, data: { display_username: 'Vincent_77', topic_title: 'MR 转点' } }
    ]
  });
  const list = parsers.parseNotificationsJson(json);
  assert.equal(list[0].summaryText, '6 个回复 · 保号帖子');
  assert.equal(list[1].summaryText, '@Vincent_77 回应了你的帖子 · MR 转点');
});

test('BridgeProtocol detects Cloudflare challenge and parses envelopes', () => {
  assert.equal(bridge.detectCloudflareChallenge(403, 'text/html; charset=UTF-8', '<html><title>Just a moment...</title></html>'), true);
  assert.equal(bridge.detectCloudflareChallenge(200, 'application/json', '{"topic_list":{}}'), false);

  const cfRes = bridge.parseBridgeHttpResult(JSON.stringify({
    ok: false,
    status: 403,
    contentType: 'text/html',
    body: '<script src="https://challenges.cloudflare.com/turnstile"></script>',
    challengeDetected: false,
    errorMessage: 'HTTP 403'
  }));
  assert.equal(cfRes.challengeDetected, true);
  assert.equal(cfRes.ok, false);

  const readyRes = bridge.parseBridgeReadinessResult(JSON.stringify({
    ready: true,
    challengeDetected: false,
    onTargetOrigin: true,
    url: 'https://www.uscardforum.com/',
    title: '美卡论坛',
    csrfToken: 'tok_xyz',
    loggedIn: true,
    errorMessage: ''
  }));
  assert.equal(readyRes.ready, true);
  assert.equal(readyRes.loggedIn, true);
  assert.equal(readyRes.csrfToken, 'tok_xyz');

  const guestReadyRes = bridge.parseBridgeReadinessResult(JSON.stringify({
    ready: true,
    challengeDetected: false,
    onTargetOrigin: true,
    url: 'https://www.uscardforum.com/',
    title: '美卡论坛',
    csrfToken: '',
    loggedIn: false,
    errorMessage: ''
  }));
  assert.equal(guestReadyRes.ready, true);
  assert.equal(guestReadyRes.loggedIn, false);

  const probeScript = bridge.buildReadinessProbeScript('tok1', 'req1');
  assert.ok(probeScript.includes('/site/basic-info.json'));
  assert.ok(probeScript.includes('/latest.json?no_definitions=true&page=0'));

  const chunkScript = bridge.buildUploadChunkScript('up1', 'QUJD', true);
  assert.ok(chunkScript.includes('__uscfUploads'));
  const uploadScript = bridge.buildMultipartUploadScript('tok1', 'req2', 'up1', 'photo.jpg', 'image/jpeg', 'csrf_1');
  assert.ok(uploadScript.includes("fetch('/uploads.json'"));
  assert.ok(uploadScript.includes('FormData'));
});

test('TopicProgressStore persists per-topic reading floors with LRU and resume priority', () => {
  const map = progressStore.parseTopicFloorMap('');
  assert.equal(progressStore.upsertTopicFloor(map, 553860, 42, 1000), true);
  assert.equal(progressStore.upsertTopicFloor(map, 554592, 15, 2000), true);
  const serialized = progressStore.serializeTopicFloorMap(map);
  const restored = progressStore.parseTopicFloorMap(serialized);
  assert.equal(restored.get(553860)?.floor, 42);
  assert.equal(restored.get(554592)?.floor, 15);

  assert.equal(progressStore.resolveResumeFloor(42, 10), 42);
  assert.equal(progressStore.resolveResumeFloor(0, 18), 18);
  assert.equal(progressStore.resolveResumeFloor(0, 0), 1);
});

test('WorkspaceLayoutPolicy computes Qnews/Qly 1/3-column responsive layouts and draggable list width clamping', () => {
  const phone = layoutPolicy.computeWorkspaceMetrics(390);
  assert.equal(phone.splitMode, false);
  assert.equal(phone.showSidebar, false);
  assert.equal(phone.showBottomDock, true);

  const compactFoldable = layoutPolicy.computeWorkspaceMetrics(640);
  assert.equal(compactFoldable.splitMode, true);
  assert.equal(compactFoldable.showSidebar, true);
  assert.equal(compactFoldable.showBottomDock, false);
  assert.equal(compactFoldable.compactRail, true);
  assert.equal(compactFoldable.sidebarWidth, 80);
  assert.ok(compactFoldable.listPaneWidth >= 204);
  assert.ok(compactFoldable.readerPaneWidth >= 260);

  const foldableIconOnly = layoutPolicy.computeWorkspaceMetrics(748, 0, false);
  assert.equal(foldableIconOnly.splitMode, true);
  assert.equal(foldableIconOnly.compactRail, true);
  assert.equal(foldableIconOnly.sidebarWidth, 68);
  assert.ok(foldableIconOnly.listPaneWidth >= 236 && foldableIconOnly.listPaneWidth <= 420);
  assert.ok(foldableIconOnly.readerPaneWidth >= 300);

  const tabletLandscape = layoutPolicy.computeWorkspaceMetrics(1120);
  assert.equal(tabletLandscape.splitMode, true);
  assert.equal(tabletLandscape.compactRail, true);
  assert.equal(tabletLandscape.sidebarWidth, 80);

  // Qly draggable width respects custom preferred width and clamps cleanly to responsive bounds
  const customWide = layoutPolicy.computeWorkspaceMetrics(1120, 420);
  assert.equal(customWide.listPaneWidth, 420);
  const clampedTooSmall = layoutPolicy.computeWorkspaceMetrics(1120, 90);
  assert.equal(clampedTooSmall.listPaneWidth, clampedTooSmall.minListWidth);
  const clampedTooLarge = layoutPolicy.computeWorkspaceMetrics(1120, 999);
  assert.equal(clampedTooLarge.listPaneWidth, clampedTooLarge.maxListWidth);
  assert.ok(clampedTooLarge.readerPaneWidth >= 360);
});

test('EmojiCatalog normalizes CDN URLs, parses /emojis.json, and resolves all 34 reactions', () => {
  assert.equal(
    emojiCatalog.normalizeEmojiUrl('//uscardforum-files.s3.dualstack.us-west-2.amazonaws.com/original/3X/2/0/test.png'),
    'https://asset-cdn.uscardforum.com/original/3X/2/0/test.png'
  );
  assert.equal(
    emojiCatalog.normalizeEmojiUrl('/images/emoji/twemoji/joy.png?v=16'),
    'https://www-cdn.uscardforum.com/images/emoji/twemoji/joy.png?v=16'
  );
  assert.equal(emojiCatalog.DEFAULT_VALID_REACTIONS.length, 34);
  assert.equal(emojiCatalog.BUILTIN_CUSTOM_EMOJIS.length, 16);
  assert.ok(emojiCatalog.resolveEmojiImageUrl(':yaoming:').startsWith('https://asset-cdn.uscardforum.com/'));
  assert.equal(
    emojiCatalog.resolveEmojiImageUrl(':distorted_face:'),
    'https://www-cdn.uscardforum.com/images/emoji/twemoji/distorted_face.png?v=16'
  );

  const parsed = emojiCatalog.parseEmojisCatalogJson(JSON.stringify({
    default: [
      { name: 'yaoming', url: '//uscardforum-files.s3.dualstack.us-west-2.amazonaws.com/original/3X/2/0/20854a782c784b51b8d7cf43a4b8075bbe4b9664.png' }
    ],
    'smileys_&_emotion': [
      { name: 'grinning_face', url: '/images/emoji/twemoji/grinning_face.png?v=16' }
    ]
  }));
  assert.ok(parsed.urlByName.get('yaoming')?.startsWith('https://asset-cdn.uscardforum.com/'));
  assert.equal(parsed.urlByName.get('grinning_face'), 'https://www-cdn.uscardforum.com/images/emoji/twemoji/grinning_face.png?v=16');
});

test('DiscourseHtmlParser preserves inline custom stickers, only-emoji mode, and shortcode preview', () => {
  const mixed = '<p>恭喜楼主 <img src="https://asset-cdn.uscardforum.com/original/3X/2/0/20854a782c784b51b8d7cf43a4b8075bbe4b9664.png?v=16" class="emoji emoji-custom" alt=":yaoming:"> 血赚！</p>';
  const blocks = htmlParser.parseDiscourseCookedHtml(mixed);
  assert.equal(blocks.length, 1);
  assert.equal(blocks[0].segments.length, 3);
  assert.equal(blocks[0].segments[1].kind, 'emoji');
  assert.equal(blocks[0].segments[1].custom, true);
  assert.equal(blocks[0].segments[1].onlyEmoji, false);

  const stickerOnly = '<p><img src="https://asset-cdn.uscardforum.com/original/3X/0/7/07761cc344dcfae09bc73f8805cae1e90600fdf8.gif?v=16" class="emoji emoji-custom only-emoji" alt=":mobaidalao:"></p>';
  const stkBlocks = htmlParser.parseDiscourseCookedHtml(stickerOnly);
  assert.equal(stkBlocks.length, 1);
  assert.equal(stkBlocks[0].segments.length, 1);
  assert.equal(stkBlocks[0].segments[0].onlyEmoji, true);

  const prevSegs = htmlParser.parseShortcodePreviewSegments('真不错 :doge: :666:');
  assert.equal(prevSegs.filter(s => s.kind === 'emoji').length, 2);
});

test('DiscourseParsers extracts multi-reactions, current_user_reaction, and valid_reactions', () => {
  const json = JSON.stringify({
    id: 554592,
    title: '多表情测试贴',
    slug: 'rx-test',
    category_id: 5,
    posts_count: 10,
    views: 500,
    valid_reactions: ['heart', 'yaoming', 'troll', '666'],
    details: { can_create_post: true, created_by: { username: 'alice' } },
    post_stream: {
      stream: [9517902],
      posts: [
        {
          id: 9517902,
          post_number: 1,
          username: 'alice',
          cooked: '<p>Hello</p>',
          reactions: [
            { id: 'heart', type: 'emoji', count: 79 },
            { id: 'yaoming', type: 'emoji', count: 26 },
            { id: 'troll', type: 'emoji', count: 17 }
          ],
          current_user_reaction: { id: 'yaoming', type: 'emoji', can_undo: true },
          current_user_used_main_reaction: false,
          reaction_users_count: 122,
          actions_summary: [{ id: 2, count: 79 }]
        }
      ]
    }
  });
  const detail = parsers.parseTopicDetailJson(json);
  assert.deepEqual(detail.validReactions, ['heart', 'yaoming', 'troll', '666']);
  assert.equal(detail.posts[0].reactions.length, 3);
  assert.equal(detail.posts[0].reactions[1].id, 'yaoming');
  assert.equal(detail.posts[0].reactions[1].count, 26);
  assert.equal(detail.posts[0].currentUserReaction?.id, 'yaoming');
  assert.equal(detail.posts[0].reactionUsersCount, 122);
});

test('FeedSortPolicy collapses Tiktoq sort pill gracefully across widths', () => {
  const wide = feedSortPolicy.computeSortBarLayout(340, feedSortPolicy.HOME_SORT_SPECS, 'categories');
  assert.equal(wide.collapsed, false);
  assert.equal(wide.inlineChips.length, 6);

  const medium = feedSortPolicy.computeSortBarLayout(190, feedSortPolicy.HOME_SORT_SPECS, 'unread');
  assert.equal(medium.collapsed, true);
  assert.equal(medium.inlineChips.length, 2);
  assert.equal(medium.dropdownActive, true);
  assert.equal(medium.dropdownLabel, '未读');

  const narrowCat = feedSortPolicy.computeSortBarLayout(110, feedSortPolicy.CATEGORY_SORT_SPECS, 'hot');
  assert.equal(narrowCat.collapsed, true);
  assert.equal(narrowCat.inlineChips.length, 0);
  assert.equal(narrowCat.dropdownActive, true);
  assert.equal(narrowCat.dropdownLabel, '热门');
});

test('AppIconPolicy resolves 4 Light/Dark pairs defaulting to B4 Light and matches AppScope/app.json5', () => {
  assert.equal(iconPolicy.USCF_ICON_PAIRS.length, 4);
  assert.equal(iconPolicy.DEFAULT_USCF_ICON_PAIR, 'b4');
  assert.equal(iconPolicy.DEFAULT_USCF_ICON_MODE, 'system');

  // Default B4 Light maps to '' (AppScope/app.json5 default app_icon)
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b4', 'system', false), '');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b4', 'system', true), 'uscf_b4_dark');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b4', 'light', true), '');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b4', 'dark', false), 'uscf_b4_dark');

  // Other 3 pairs map to their Light / Dark alternate icons
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b1', 'system', false), 'uscf_b1_light');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b1', 'system', true), 'uscf_b1_dark');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b2', 'system', false), 'uscf_b2_light');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b2', 'system', true), 'uscf_b2_dark');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b3', 'system', false), 'uscf_b3_light');
  assert.equal(iconPolicy.resolveTargetAlternateIconName('b3', 'system', true), 'uscf_b3_dark');

  // Verify every non-empty alternate icon name is registered in AppScope/app.json5 & media PNG exists
  const appJson = JSON.parse(fs.readFileSync(path.join(projectRoot, 'AppScope', 'app.json5'), 'utf8'));
  const altIcons = appJson.app.alternateIcons || [];
  assert.equal(altIcons.length, 7);
  const altNames = new Set(altIcons.map(it => it.name));
  for (const pair of iconPolicy.USCF_ICON_PAIRS) {
    if (pair.lightIconName.length > 0) {
      assert.ok(altNames.has(pair.lightIconName), `Missing light alternateIcon ${pair.lightIconName}`);
    }
    if (pair.darkIconName.length > 0) {
      assert.ok(altNames.has(pair.darkIconName), `Missing dark alternateIcon ${pair.darkIconName}`);
    }
    const lightPng = path.join(projectRoot, 'AppScope', 'resources', 'base', 'media', `app_icon_${pair.id}_light.png`);
    const darkPng = path.join(projectRoot, 'AppScope', 'resources', 'base', 'media', `app_icon_${pair.id}_dark.png`);
    assert.ok(fs.existsSync(lightPng), `Missing ${lightPng}`);
    assert.ok(fs.existsSync(darkPng), `Missing ${darkPng}`);
  }
});

test('Liquid Glass is always default-enabled without hardware/API gates or global kill-switches', () => {
  const readEts = (rel) => fs.readFileSync(path.join(etsRoot, rel), 'utf8');
  const stripComments = (src) => src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
  const moduleJson = JSON.parse(fs.readFileSync(path.join(projectRoot, 'entry', 'src', 'main', 'module.json5'), 'utf8'));
  const metadata = moduleJson.module?.metadata || [];
  assert.ok(
    metadata.some((item) => item.name === 'ohos.arkui.UIMaterial.state' && item.value === 'enable'),
    'entry/src/main/module.json5 must declare ohos.arkui.UIMaterial.state = "enable"'
  );

  const glassKit = readEts('components/UscfGlassKit.ets');
  const glassKitCode = stripComments(glassKit);
  assert.ok(glassKitCode.includes('export const HAS_SYSTEM_GLASS: boolean = true;'));
  assert.ok(glassKitCode.includes('return HAS_SYSTEM_GLASS;'));
  assert.ok(glassKitCode.includes('private materialGetter?: () => uiMaterial.ImmersiveMaterial | undefined;'));
  assert.ok(glassKitCode.includes('() => createHeaderGlassMaterial(key)'));
  assert.ok(glassKitCode.includes('() => createOverlayGlassMaterial()'));
  assert.ok(glassKitCode.includes('export function menuGlassOptions(): ContextMenuOptions | undefined'));
  assert.ok(glassKitCode.includes('.barFloatingStyle({'));

  // Forbidden hardware/API gates and global kill-switches in glass kit
  const forbiddenKitTokens = [
    'deviceInfo',
    'sdkApiVersion',
    'apiAvailable',
    'isImmersiveMaterialSupported',
    'getMaterialInfo',
    'MaterialState.DISABLE',
    'getGlobalMaterialLevel',
    'MaterialLevel.SMOOTH',
    'hdsMaterial',
    'getSystemMaterialTypes',
    'cachedGlassSupport',
    'systemGlassDisabled',
    'glassFallbackTriggered',
    'runtimeFailed'
  ];
  for (const token of forbiddenKitTokens) {
    assert.ok(!glassKitCode.includes(token), `UscfGlassKit.ets must not contain forbidden gate/kill-switch: ${token}`);
  }

  // Every material constructor call in UscfGlassKit.ets must be guarded by try/catch
  const newMatMatches = glassKitCode.match(/new uiMaterial\.ImmersiveMaterial\(/g) || [];
  assert.ok(newMatMatches.length >= 4);
  const tryMatches = glassKitCode.match(/try\s*\{/g) || [];
  assert.ok(tryMatches.length >= newMatMatches.length + 1, 'Material constructors and applyNormalAttribute must use try/catch');

  // Ensure all UI surfaces stay default-enabled without probing gates
  const uiFiles = [
    'components/TiktoqSortPill.ets',
    'components/PostItemView.ets',
    'components/Modals.ets',
    'pages/HomeTab.ets',
    'pages/TopicDetailView.ets',
    'pages/Index.ets',
    'pages/CategoryTopicsView.ets',
    'pages/CategoriesTab.ets',
    'pages/MeTab.ets',
    'pages/NotificationsTab.ets',
    'pages/SearchTab.ets',
    'pages/SettingsView.ets',
    'pages/UserProfileView.ets'
  ];
  const forbiddenUiTokens = [
    'isSystemGlassSupported',
    'sdkApiVersion',
    'apiAvailable',
    'isImmersiveMaterialSupported',
    'getMaterialInfo',
    'MaterialState.DISABLE',
    'getGlobalMaterialLevel',
    'MaterialLevel.SMOOTH',
    'hdsMaterial',
    'getSystemMaterialTypes'
  ];
  for (const rel of uiFiles) {
    const code = stripComments(readEts(rel));
    for (const token of forbiddenUiTokens) {
      assert.ok(!code.includes(token), `${rel} must not gate liquid glass with ${token}`);
    }
  }

  // Verify key liquid glass surfaces remain wired
  assert.ok(stripComments(readEts('components/TiktoqSortPill.ets')).includes('systemMaterial: createMenuGlassMaterial()'));
  assert.ok(stripComments(readEts('components/TiktoqSortPill.ets')).includes('headerGlassModifier(this.glassStyleIndex)'));
  assert.ok(stripComments(readEts('components/PostItemView.ets')).includes('systemMaterial: createMenuGlassMaterial()'));
  assert.ok(stripComments(readEts('pages/HomeTab.ets')).includes('menuGlassOptions()'));
  assert.ok(stripComments(readEts('pages/HomeTab.ets')).includes('LiquidGlassFab({'));
  assert.ok(stripComments(readEts('pages/TopicDetailView.ets')).includes('menuGlassOptions()'));
  assert.ok(stripComments(readEts('pages/TopicDetailView.ets')).includes('LiquidGlassBackdrop({'));
  assert.ok(stripComments(readEts('pages/Index.ets')).includes('FloatingGlassTabDock({'));
  assert.ok((stripComments(readEts('pages/Index.ets')).match(/headerGlassModifier\(this\.glassStyleIndex\)/g) || []).length >= 2);
  assert.ok(stripComments(readEts('components/Modals.ets')).includes('LiquidGlassButton({'));

  // Default glass style stays enabled (THIN = 1)
  assert.ok(stripComments(readEts('service/AppPreferences.ets')).includes('export const DEFAULT_GLASS_STYLE_INDEX: number = 1;'));
  assert.ok(!stripComments(readEts('pages/SettingsView.ets')).includes('.enabled(false)'));
});

fs.rmSync(tmpDir, { recursive: true, force: true });
console.log(`\nALL ${passed} UNIT TESTS PASSED.`);
