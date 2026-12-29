<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/icon-Dark.png">
    <img src="docs/images/icon-Default.png" width="60" alt="">
  </picture>
</p>

<h1 align="center">FilmPeek · 影分快查</h1>
<p align="center"><strong>在 Mac 上选中电影或剧集名称，右键查看四站评分。</strong></p>

<p align="center">
  <a href="https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0/FilmPeek-X-Safari-60fps.mp4">
    <img src="docs/images/filmpeek-demo.webp" width="656" alt="在 X 的帖子里选中「盗梦空间」，右键点「影分快查」，对照 IMDb、豆瓣、烂番茄和 Metacritic 的评分，再点豆瓣一行打开影片页。">
  </a>
  <br><sub>12 秒模拟演示。X 帖子为虚构示例，评分来自实际查询，已缩短等待时间。</sub>
</p>

<p align="center">
  <a href="https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0-safari-beta.1/FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg"><b>下载 Safari 测试版 DMG</b></a> ·
  <a href="docs/SAFARI-BETA.md">启用右键菜单</a> ·
  <a href="https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0/FilmPeek-X-Safari-60fps.mp4">高清演示</a> ·
  <a href="README.en.md">English</a>
</p>

选中帖子里的「盗梦空间」，右键点「影分快查」。点击豆瓣评分行的任意位置，就能打开电影详情页。也可以在任意应用里同时按下 **Control 和 Option**，全部松开后输入片名并回车。

## 在你的 Mac 上安装

**[Safari 测试版](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0-safari-beta.1)** 适用于 macOS 14+、Safari 17+，支持 Apple 芯片和 Intel，无需编译。测试版没有 Developer ID 签名，未经 Apple 公证。首次打开可能被 macOS 拦截。请先[核对下载并阅读安全提示](docs/SAFARI-BETA.md#核对下载)。

1. 打开 DMG，拖动「影分快查」到「应用程序」，推出安装盘，再从「应用程序」打开一次。已安装开发签名版且右键可用的用户可以保留原版。
2. 在 Safari「设置 → 高级」勾选「显示网页开发者功能」，再到「开发者」勾选「允许未签名的扩展」。
3. 在「扩展」勾选「影分快查」。在普通网页选中片名并右键试用。

**完全退出 Safari 后，需重新允许未签名扩展。** 此测试开关对整个 Safari 生效，测试结束后请关闭。不启用也能用快捷键或「右键 → 服务 → 查看影视评分」。

[中英文安装与排错](docs/SAFARI-BETA.md) · [通用使用指南](docs/GUIDE.md) · [隐私与权限](docs/PRIVACY.md)

<details>
<summary>从 v0.7.0 源码自行编译</summary>

需要近期 Apple 命令行工具或 Xcode。源码脚本和上方 DMG 的扩展打包方式不同。

1. 打开「终端」。如果没装过开发工具，运行 `xcode-select --install`，按系统提示完成安装。已有工具可跳过。
2. 复制以下命令。它会下载固定版本，在本机编译并打开「应用程序」里的影分快查。已有同名项目目录时请换个空目录操作。

```sh
git clone --depth 1 --branch v0.7.0 https://github.com/yaooop-tech/FilmPeek.git FilmPeek-0.7.0 &&
cd FilmPeek-0.7.0 &&
bash script/build_and_run.sh --install
```

也可以[下载源码 ZIP](https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0/FilmPeek-0.7.0-source.zip)并解压。在终端输入 `cd `（保留空格），把解压后的文件夹拖进去，回车后运行 `bash script/build_and_run.sh --install`。整个过程无需把密钥交给项目，也无需关闭系统安全保护。

> **从源码构建 Safari 扩展。** 脚本找到可用的 Apple Development 签名身份时才会打包 Safari 扩展。打开「影分快查 → 齿轮 → 查询 → 打开 Safari 扩展设置」并启用。没有扩展时，在支持选区的页面用「右键 → 服务 → 查看影视评分」。[查看两种构建方式](docs/GUIDE.md)

</details>

## 第一次使用

| 要做什么 | 操作 |
| --- | --- |
| 查询片名 | 按下并松开 **⌃⌥**，输入 `危笑 Smile`，回车。无需加字母或空格 |
| 选对版本 | 输入 `三体`，按年份和类型点选，或用 ↑ ↓ 和回车。也可以直接输入 `三体 (2023)` |
| 查询其他语言 | 可试 `不够善良的我们`、`千と千尋の神隠し` 或 `Blade Runner 2049`。支持简繁体和中英文混排 |
| 读原站内容 | 点击任意一条已匹配的评分行。独立豆瓣小窗可单独拖动、缩放和关闭 |
| 换片或刷新 | 右键点片名。右键点评分行可打开可用的网页读取选项。悬停看评分范围和失败原因 |
| 收起浮卡 | 按 Esc 或点击外部。豆瓣小窗独立保留。只需评分时可在「查询」关掉自动详情 |
| 恢复图标或改快捷键 | 点搜索框的齿轮或按 ⌘ 加逗号，进入「通用」。也可从「应用程序」重新打开影分快查 |

<details>
<summary>查看搜索框、同名作品选择和评分卡截图</summary>

<table>
  <tr>
    <td align="center" width="50%"><strong>① 输入片名　② 选择版本</strong></td>
    <td align="center" width="50%"><strong>③ 查看评分，点整行进入官网</strong></td>
  </tr>
  <tr>
    <td align="center" valign="middle">
      <img src="docs/images/search.png" width="224" alt="片名输入框，右侧齿轮可进入设置"><br><br>
      <img src="docs/images/choose.png" width="224" alt="按年份和类型选择同名作品">
    </td>
    <td align="center" valign="middle"><img src="docs/images/ratings.png" width="224" alt="包含中外片名、年份、时长、类型和四站图标分数的原生评分卡"></td>
  </tr>
</table>

<sub>这组应用截图使用虚构片名和示例分数。界面目前使用简体中文。</sub>

</details>

### 分数怎么看

| 来源 | 显示内容 |
| --- | --- |
| IMDb | 用户评分，十分制。首次需要时下载官方非商业数据集并在本机建索引 |
| 豆瓣 | 用户评分，十分制。优先读条目摘要，缺失时可尝试网页备用读取 |
| Rotten Tomatoes® | 影评人新鲜度，百分比。与观众评分分别计算 |
| Metacritic | 影评人 Metascore，百分制 |

四站使用不同量尺，直接保留原值。**「—」表示暂时没有可靠分数。** 已有链接仍可点击。同一剧集在各站可能按整剧或单季收录，悬停 IMDb 行可查看是否引用整剧评分。网站变更、地区、连接速度和验证都会影响结果。默认查询无需 API Key，MDBList 可选。

## 设置与待机

<p align="center"><img src="docs/images/settings.png" width="490" alt="通用设置中的菜单栏图标、登录时启动和自定义快捷键"></p>

- **通用**　图标默认隐藏。点击组合键后按下新组合，再全部松开。快捷键需包含 Control 或 Command。仅使用修饰键时至少要有两个。
- **查询**　配置 Safari、系统服务、独立豆瓣详情和备用读取。
- **数据与隐私**　更新 IMDb、清除查询缓存、管理钥匙串中的可选密钥。查询会将片名发给外部目录。[查看联网与存储细节](docs/PRIVACY.md)
- **轻量待机**　图标隐藏、全局快捷键可用且所有窗口关闭约 5 秒后，应用会释放界面和网页，保留一个等待事件的进程。最小化的豆瓣页面仍占内存。完全退出会停用快捷键。登录启动默认关闭。

## 适用范围与贡献

<p align="center">
  <a href="https://github.com/yaooop-tech/FilmPeek/actions/workflows/macos.yml"><img src="https://github.com/yaooop-tech/FilmPeek/actions/workflows/macos.yml/badge.svg" alt="macOS 构建与测试"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-24262a" alt="macOS 14 或更新版本">
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138" alt="Swift 5.9 或更新版本">
  <a href="LICENSE"><img src="https://img.shields.io/badge/code-MIT-26734D" alt="MIT 代码许可"></a>
</p>

本工具面向个人非商业查片。源码采用 [MIT 许可](LICENSE)。四站图标、商标、网站数据和接口各有使用条件，详见[第三方声明](THIRD_PARTY_NOTICES.md)。片名和编号部分来自 [Wikidata](https://www.wikidata.org/wiki/Wikidata:Licensing)。Information courtesy of IMDb (https://www.imdb.com). Used with permission.

[安装、更新与卸载](docs/GUIDE.md) · [提交问题](https://github.com/yaooop-tech/FilmPeek/issues/new/choose) · [贡献指南](CONTRIBUTING.md) · [安全反馈](SECURITY.md) · [更新记录](CHANGELOG.md)
