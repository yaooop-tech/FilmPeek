# 更新记录 · Changelog

## [0.7.0 · Safari Beta 1](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0-safari-beta.1)

- 新增适用于 Apple 芯片和 Intel 的 DMG，内含 Safari 一级右键扩展及中英文安装指南。应用和扩展版本仍是 0.7.0（构建 9）。
- 仅供测试，未公证。完全退出 Safari 后需重新允许未签名扩展。[启用方法](docs/SAFARI-BETA.md)
- The universal DMG includes the Safari context menu extension and bilingual instructions. Both bundles remain at 0.7.0 (build 9). This test package is not notarized. [Allow unsigned extensions again after Safari quits](docs/SAFARI-BETA.md#english).

## [0.7.0](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0) · 首次开源 / First public release

- 输入片名、选中网页文字，或用系统服务查询。默认全局快捷键为同时按下并松开 ⌃⌥。
- 评分浮卡汇集 IMDb、豆瓣、Rotten Tomatoes 与 Metacritic。整行可点击，豆瓣详情独立显示。
- 修正数字片名、紧邻的中英文、繁简转换与分季缓存。重名候选可用方向键和回车选择。
- 设置按「通用」「查询」「数据与隐私」分组，菜单栏图标可以隐藏。关闭窗口后可进入轻量待机。
- 新增分层场记板图标和同款静态图标。安装脚本支持独立命令行工具，已有应用会备份。
- 发布源码、校验文件、中英文指南、原生界面截图和离线测试。[安装与限制](docs/GUIDE.md)

### English

- Search with the configurable Control + Option shortcut, macOS Services or the optional Safari menu.
- Compare four ratings, open a source by clicking anywhere on a matched row and move the Douban detail window independently.
- Improved numeric titles, adjacent Chinese and English names, Traditional Chinese matching, season caching and keyboard selection.
- Grouped settings and windowless standby when the menu icon is hidden and the shortcut is active.
- Added a layered clapperboard icon with a static fallback. The installer supports standalone Command Line Tools and backs up the previous app.
- Source ZIP, checksum, bilingual guides, native screenshots and offline tests. [Setup and limitations](docs/GUIDE.md#english)
