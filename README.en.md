<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/icon-Dark.png">
    <img src="docs/images/icon-Default.png" width="60" alt="">
  </picture>
</p>

<h1 align="center">FilmPeek · 影分快查</h1>
<p align="center"><strong>Select a movie or TV title on your Mac. Right-click to compare four ratings.</strong></p>

<p align="center">
  <a href="https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0/FilmPeek-X-Safari-60fps.mp4">
    <img src="docs/images/filmpeek-demo.webp" width="656" alt="The cursor selects 盗梦空间 (Inception) in a post on X and chooses 影分快查. FilmPeek shows IMDb, Douban, Rotten Tomatoes and Metacritic scores. Clicking the Douban row opens the film page.">
  </a>
  <br><sub>12-second simulation with a fictional post on X, real lookup results and shorter wait times.</sub>
</p>

<p align="center">
  <a href="https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0-safari-beta.1/FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg"><b>Download Safari beta DMG</b></a> ·
  <a href="docs/SAFARI-BETA.md#english">Enable the menu</a> ·
  <a href="https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0/FilmPeek-X-Safari-60fps.mp4">HD demo</a> ·
  <a href="README.md">简体中文</a>
</p>

Select 盗梦空间 (*Inception*) in a post on X and choose **影分快查** from Safari’s context menu. Click anywhere on the Douban row to visit the film page. In any app, press **Control and Option** together, release both, type a title and press Return. The interface is in Simplified Chinese.

## Build and install

The [Safari beta](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0-safari-beta.1) runs on macOS 14+ with Safari 17+, on Apple silicon and Intel. No developer tools are required. This beta has no Developer ID signature or Apple notarization. macOS may block the first launch. [Verify the download](docs/SAFARI-BETA.md#verify-the-download) and review the [safety notes](docs/SAFARI-BETA.md#english) before opening it.

1. Open the DMG, drag **影分快查** into Applications, eject the disk and launch the app once from Applications. If your development-signed copy already has a working Safari menu, you can keep it.
2. In Safari → Settings → Advanced, enable **Show features for web developers**. Under Developer, enable **Allow unsigned extensions**.
3. In Extensions, check **影分快查**. Select a title on a regular web page and right-click the selection.

**Safari resets “Allow unsigned extensions” each time you quit.** This setting affects all of Safari. Turn it off after testing. The global shortcut and Services → 查看影视评分 work with this setting off.

[Beta setup and troubleshooting](docs/SAFARI-BETA.md#english) · [General guide](docs/GUIDE.md#english) · [Privacy](docs/PRIVACY.md#english)

<details>
<summary>Build v0.7.0 from source</summary>

Use recent Apple Command Line Tools or Xcode. The source script handles extension signing separately from the beta DMG.

1. If you don't already have the tools, run `xcode-select --install` in Terminal and finish Apple's installer.
2. In a directory without an existing FilmPeek-0.7.0 folder, run the following. The script builds locally, installs to Applications, and opens 影分快查.

```sh
git clone --depth 1 --branch v0.7.0 https://github.com/yaooop-tech/FilmPeek.git FilmPeek-0.7.0 &&
cd FilmPeek-0.7.0 &&
bash script/build_and_run.sh --install
```

Alternatively, [download and extract the source ZIP](https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0/FilmPeek-0.7.0-source.zip). Type `cd ` in Terminal, drag the extracted folder into the window, press Return and run `bash script/build_and_run.sh --install`. You do not need to turn off Gatekeeper.

> **Building the Safari extension from source**  The script bundles a Safari extension when it finds a usable Apple Development signing identity. Open the gear → 查询 → 打开 Safari 扩展设置, then enable 影分快查 in Safari. Without that extension, select a title and use the macOS Services menu → 查看影视评分 wherever text services are supported. [Build options and help](docs/GUIDE.md)

</details>

## Use FilmPeek

| Action | How |
| --- | --- |
| Search from any app | Hold **Control + Option** together, then release both. Enter a title and press Return. No third key is needed. |
| Pick a version | Search for `三体`, then use ↑ or ↓ and Return or click a row. Try `三体 (2023)` to specify a year. |
| Match across languages | Try `危笑 Smile`, `不够善良的我们`, or `Blade Runner 2049`. Simplified and Traditional Chinese, original titles and mixed selections are supported. |
| Open a source | Click a matched row. The Douban detail window can be moved, resized and closed independently. Disable auto-open in 查询 if you only need scores. |
| Refresh or switch | Right-click the title. Right-click a rating for available reading options. Hover for status and scope. |
| Dismiss | Press Esc or click outside. Close the separate Douban window when you finish reading. |
| Reopen settings | Click the gear, press Command + comma in FilmPeek, or right-click the title → 设置. Reopen 影分快查 from Applications if the icon is hidden. |

<details>
<summary>See screenshots of search, title selection and the scorecard</summary>

<table>
  <tr><td align="center" width="50%"><strong>1. Search　2. Pick the right version</strong></td>
  <td align="center" width="50%"><strong>3. Compare and open a source</strong></td></tr>
  <tr><td align="center" valign="middle">
    <img src="docs/images/search.png" width="224" alt="Search with settings button"><br><br>
    <img src="docs/images/choose.png" width="224" alt="Disambiguation by year and type">
  </td><td align="center" valign="middle">
    <img src="docs/images/ratings.png" width="224" alt="The four-source scorecard">
  </td></tr>
</table>

<sub>These app screenshots use a fictional title and illustrative scores.</sub>

</details>

### What the numbers mean

IMDb and Douban use 10-point audience ratings. Rotten Tomatoes® shows the percentage of positive critic reviews. Metacritic shows the critics’ Metascore out of 100. The app preserves each scale. A dash means no reliable score is available yet. A matched link can still be opened. Hover over IMDb to check for a series-wide score on a season. Availability depends on regional access, verification, site changes and catalog coverage.

## Settings and background behavior

<p align="center"><img src="docs/images/settings.png" width="490" alt="General settings and shortcut preferences"></p>

- **通用 · General.** 显示菜单栏图标 restores the icon. 登录时启动 enables launch at login. Both are off by default. Click the shortcut to record a combination including Control or Command. Modifier-only shortcuts require two or more modifiers.
- **查询 · Lookup.** Configure the Safari entry, macOS Services, automatic Douban details and webpage fallback.
- **数据与隐私 · Data & privacy.** Update the IMDb index, clear the local lookup cache or manage an optional MDBList key in Keychain. Titles are sent to external catalogs. [Network and storage details](docs/PRIVACY.md)
- **Standby.** With a hidden icon and a working global shortcut, close every window and wait about five seconds. FilmPeek releases the UI and web processes, leaving one event-driven process. A minimized page is still open. Quitting stops the shortcut.

## Project

The app is intended for personal, non-commercial lookup. The original code uses the [MIT license](LICENSE). Logos, trademarks, datasets and access to third-party services have separate conditions. See [third-party notices](THIRD_PARTY_NOTICES.md) and [Wikidata licensing](https://www.wikidata.org/wiki/Wikidata:Licensing). Information courtesy of IMDb (https://www.imdb.com). Used with permission.

[Installation, updates and removal](docs/GUIDE.md) · [Report an issue](https://github.com/yaooop-tech/FilmPeek/issues/new/choose) · [Contribute](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md)
