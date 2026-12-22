# 美卡论坛（USCardForum）鸿蒙原生客户端

基于 **HarmonyOS 7（API 26+ / ArkTS / ArkUI）** 构建的 [美卡论坛（www.uscardforum.com）](https://www.uscardforum.com) 纯本地开源原生客户端。

- **包名**：`com.cex.uscf`
- **纯本地架构**：不接入任何第三方云中转、统计 SDK 或账号代理，所有会话 Cookie 与偏好设置仅保存在本机。

![USCF Bauhaus Icons](design/logo/bauhaus-card/uscf-bauhaus-4pairs-preview.png)

## 核心特性

- **鸿蒙 7 原生液态玻璃 UI（Liquid Glass）**
  - 原生 `uiMaterial.ImmersiveMaterial`（缓存单例防 GPU 着色器抖动）、悬浮液态玻璃底部 Tab 栏、可折叠排序胶囊（`类别 / 最新 / 热门 / 新帖 / 未读 / 榜单`）与顶部匹配色相防灰边状态栏渐隐。
- **单端到三栏自适应（手机 / 折叠屏 / 平板 / 2-in-1 PC）**
  - 手机端为单栏 + 悬浮底栏；折叠屏展开、平板与 PC（`>= 600vp`）自动切换为「左侧导航栏 + 中间板块/帖子列表 + 右侧帖子阅读器 / 分栏设置」三栏工作区，并支持折叠屏闭合 ↔ 展开时无缝迁移当前浏览路由。
- **高密度浏览与阅读进度记忆**
  - 首页默认对照网页版展示完整板块与子板块目录；帖子列表与跟帖高信息密度紧凑排版。
  - 本地自动记忆每个话题的上次阅读楼层（`TopicProgressStore`），列表中显示 `续#N` 徽章，再次打开自动跳转至上次楼层。
- **官网表情包与全套 Discourse 回应**
  - 动态同步 `/emojis.json` 官网专属贴纸（含 GIF 动图）与 Twemoji，正文图文混排原位渲染。
  - 支持长按喜欢或点击 `😊+` 弹出官方 34 种回应表情选择器，单行左对齐展示。
- **多图单行画廊与全屏左右滑动看图**
  - 多图跟帖自动合并为单行可横向滑动的缩略图画廊，点击进入原生 `Swiper` 全屏看图器，支持左右滑动切换与缩略图直达。
- **完整发帖 / 回帖与相册插图上传**
  - 支持相册选图、本地画质压缩与 `/uploads.json` 多图上传，自动插入 Markdown 并提供实时预览与官方贴纸面板。
- **4 组包豪斯浅/深色动态桌面图标（共 8 枚）**
  - 内置 **B4 经典航旅（默认 B4 Light）**、**B1 包豪斯卡片**、**B2 极简双卡**、**B3 博朗蓝条** 4 组浅/深色图标对。
  - 支持在 **设置 → 应用图标** 中自由切换，并在启动应用与系统深浅模式变化时自动切换浅/深色桌面图标（基于 HarmonyOS API 26 `bundleManager.setAlternateIcon`）。
- **低功耗防发热优化**
  - 隐藏的同源 ArkWeb 默认停泊在 1.5KB 静态 `/robots.txt` 且容器缩至 `1vp × 1vp`，彻底停止后台 Discourse Ember SPA 与 MessageBus 轮询发热；应用退到后台自动调用 `controller.onInactive()` 休眠内核。

## 技术架构

由于 `www.uscardforum.com` 基于 Discourse 且启用了 Cloudflare Managed Challenge，纯原生 HTTP 请求会被拦截。本客户端采用 **全原生 ArkUI 渲染 + 单实例低功耗 ArkWeb 同源 API 桥接**：

- 所有列表、楼层、引用、表格、折叠块、贴纸、画廊与设置均由原生 ArkUI 组件渲染。
- 单实例 ArkWeb 仅用于保持同源 Cookie / CSRF 会话与在必要时展示官方登录页或 Cloudflare 人机验证；ArkTS 与 Web 间通过每次请求独立的随机 `token` + `requestId` 通信。

## 本地测试与构建

### 1. 环境要求

- Node.js 24+（用于运行纯 ArkTS 核心逻辑单元测试）
- HarmonyOS Command Line Tools / DevEco Studio（HarmonyOS SDK API 26 / `hvigorw`）

### 2. 运行单元测试

```bash
node --experimental-transform-types tests/run_tests.mjs
```

### 3. 编译未签名 HAP

```bash
hvigorw clean assembleHap --no-daemon
```

编译产物位于：`entry/build/default/outputs/default/entry-default-unsigned.hap`。可通过本地开发者证书签名或 Qmart 安装体验。

## 免责声明

本项目为社区爱好者开发的非官方开源第三方客户端，与美卡论坛（USCardForum）官方无隶属关系。请遵守论坛使用条款与社区规范。

## License

[MIT License](LICENSE)
