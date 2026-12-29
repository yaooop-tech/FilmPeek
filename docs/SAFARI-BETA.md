# FilmPeek 0.7.0 · Safari Beta 1

[中文](#中文) · [English](#english) · [GitHub Releases](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0-safari-beta.1)

**[下载通用版 DMG · Download for Mac](https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0-safari-beta.1/FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg)** · [SHA-256](https://github.com/yaooop-tech/FilmPeek/releases/download/v0.7.0-safari-beta.1/FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg.sha256)

## 中文

**用途**　选中网页里的片名，在右键菜单第一层点「影分快查」，查看 IMDb、豆瓣、烂番茄和 Metacritic 的评分。此版本已内置 Safari 扩展，不需要 Xcode、开发者账号或 API 密钥。

**测试版限制**　适用 macOS 14 及以上、Safari 17 及以上，支持 Apple 芯片和 Intel。主程序和扩展仅有本地临时签名（ad hoc），没有 Developer ID 签名，也未经 Apple 公证。macOS 可能拦截首次打开。Safari 的测试开关对整个浏览器生效，完全退出 Safari 后会重置。只在信任来源并愿意测试时开启。

### 1. 安装到「应用程序」

1. 从 GitHub 发布页下载 **FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg**。GitHub 的「Source code」是开发用源码。下载同名校验文件，按下方方法核对。
2. 如果已装过影分快查，先在应用设置里退出旧版，将旧应用压缩备份。只保留一个可启动的应用副本，以免菜单唤起旧版。如果你的开发签名版已能显示一级右键，建议保留原版。
3. 双击 DMG，将「影分快查」拖到 **Applications（应用程序）**，再推出安装盘。请从「应用程序」打开一次「影分快查」。看到片名输入框即表示主程序已经启动，菜单栏图标默认隐藏。
4. **仅在首次打开遇到无法验证开发者或无法检查恶意软件的提示时**，确认文件来源与校验值无误并信任该版本，再前往「系统设置 → 隐私与安全性」，找到影分快查，点「仍要打开」并确认。看不到按钮时，先回到「应用程序」尝试打开一次，再立即检查。若提示损坏、含恶意软件，校验失败或设备策略禁止，请停止安装。请勿关闭系统安全保护。

### 2. 启用 Safari 一级右键

1. 打开 **Safari 浏览器 → 设置**（⌘,），在「高级」底部勾选「显示网页开发者功能」。
2. 在同一个设置窗口切到 **开发者**，勾选「允许未签名的扩展」，按提示完成系统认证。不要点「添加临时扩展」，应用已经内置扩展。
3. 切到 **扩展**，勾选「影分快查」。使用其他用户场景时，到「用户场景 → 当前场景 → 扩展」单独启用。先在普通窗口试用。
4. 在 Safari 打开这份在线指南或发布页，选中下面一行的四个字，然后右键点 **影分快查**。浮卡应显示《盗梦空间》（Inception，2010）。点击已匹配的评分行可打开对应网站。

> 盗梦空间

**每次完全退出 Safari 后**，下次打开时重新执行第 2 步，再检查第 3 步。无需重新安装。测试结束后，在「扩展」取消勾选「影分快查」，在「开发者」关闭「允许未签名的扩展」。

### 3. 常见问题

- **没有「开发者」标签**　先确认已在 Safari 的「高级」勾选开发者功能。这里用的是 Safari 浏览器的设置，与 macOS 的系统设置分开。
- **列表里找不到扩展**　确认安装盘已推出，打开「应用程序」里的影分快查。点齿轮 → 查询 → 打开 Safari 扩展设置。如果提示不含扩展，请检查是否打开了其他版本。完全退出并重开 Safari 后，再允许未签名扩展。
- **有扩展却没菜单**　先选中可复制的网页正文，再在选区上右键。检查当前用户场景和网站权限，换普通网页重试。无痕窗口可能需另行允许。图片、浏览器工具栏及接管右键的网站不适合作为首次测试。
- **点了没反应**　请一次只选一个片名，最多 120 个字符。确认本机只安装了一个可启动副本，然后从「应用程序」重新打开它。首次 IMDb 查询需下载并建立本地索引。网络和网站限制可能使部分分数暂缺。
- **不想启用测试开关**　同时按下 Control 和 Option 再全部松开，输入片名后回车。也可用「右键 → 服务 → 查看影视评分」。纯修饰键快捷键可能需要输入监控权限，可在「通用」改为带字母的快捷键（如 ⌃⌥K）。Safari 菜单无需输入监控。
- **更新或移除**　先关闭测试扩展，退出应用。更新时备份并替换旧版，再按上面的步骤启用。卸载时可先在设置里关闭登录启动、清除缓存和可选密钥，再退出应用并将其移到废纸篓。偏好设置和 IMDb 索引可能保留。

**隐私**　只有点击「影分快查」菜单项时，扩展才会把选中的文字交给应用。查询会访问外部影视网站，请勿选中私人内容。仅供个人非商业查询。

### 核对下载

把 DMG 和同名的 `.dmg.sha256` 文件都放在「下载」文件夹，保持原文件名。在「终端」粘贴以下命令并回车。看到 `OK` 表示文件与发布的校验值一致。若显示失败，先停止安装，核对文件名并重新下载。

```sh
cd ~/Downloads && shasum -a 256 -c FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg.sha256
```

[Apple 首次打开说明](https://support.apple.com/zh-cn/102445) · [Safari 扩展与用户场景](https://support.apple.com/zh-cn/102343) · [隐私与权限](https://github.com/yaooop-tech/FilmPeek/blob/main/docs/PRIVACY.md)

---

## English

Select a movie or TV title on a web page, then right-click and choose **影分快查** to compare IMDb, Douban, Rotten Tomatoes and Metacritic. The Safari extension is included. You do not need Xcode, a developer account or an API key. The app and menu use Simplified Chinese, even on an English Mac.

**Beta limits**

For macOS 14 or later and Safari 17 or later, on Apple silicon or Intel. The app and extension use ad hoc signatures. They have no Developer ID signature or Apple notarization. macOS may block the first launch. Safari’s testing switch applies to the entire browser and resets when Safari quits. Enable it only if you trust the source and wish to test.

### 1. Install the app

1. Download **FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg** and the matching checksum file. GitHub’s “Source code” archives are for developers. Verify the download as described below.
2. If you have an older copy, quit it from FilmPeek settings and back it up as a ZIP. Keep only one installed copy. If your development-signed copy already has a working Safari menu, we recommend keeping it.
3. Open the DMG and drag **影分快查** to **Applications**. Eject the disk image. Launch 影分快查 once from Applications. A title search field should appear. The menu bar icon is hidden by default.
4. **If macOS only reports an unidentified developer or an inability to check for malicious software**, first verify the source and checksum. If you trust the build, open **System Settings → Privacy & Security**, find 影分快查, click **Open Anyway** and confirm. If the button is missing, try opening the app once from Applications, then check again right away. Stop if the checksum fails, macOS reports damage or malware, or your organization blocks installation. Keep system security enabled.

### 2. Enable the top-level Safari menu

1. Choose **Safari → Settings** (⌘,). In **Advanced**, select **Show features for web developers**.
2. In the same window, open **Developer**, select **Allow unsigned extensions** and authenticate if prompted. Skip “Add Temporary Extension”. FilmPeek already includes the extension.
3. Open **Extensions** and check **影分快查**. For a separate Safari profile, enable it under **Profiles → your profile → Extensions**. Start in a regular window.
4. In a regular Safari tab, open this guide online or visit the release page. Select the four Chinese characters below and right-click the selection. Choose **影分快查**. Look for *Inception* (2010) in the floating scorecard. Click a matched rating row to open the film on that site.

> 盗梦空间

**After quitting Safari**, repeat step 2 and check step 3 the next time you open it. You can leave the app installed. When finished testing, uncheck 影分快查 under Extensions and turn off Allow unsigned extensions under Developer.

### 3. Troubleshooting

- **Developer tab missing**  Check the Advanced option in Safari Settings. This switch is separate from macOS System Settings.
- **Extension missing**  Eject the DMG and launch 影分快查 from Applications. Click the gear → 查询 (Lookup) → 打开 Safari 扩展设置 (Open Safari Extension Settings). A missing-extension notice usually means you opened another build. If you relaunch Safari, allow unsigned extensions again.
- **No right-click menu**  Select ordinary, copyable text and right-click inside the selection. Check the active profile and site permissions. Private windows have separate permissions. Try a different web page if a site replaces the context menu. Images and the browser toolbar are unsuitable for this test.
- **No result**  Select one title of up to 120 characters. Keep one installed copy and open it from Applications. The first IMDb lookup downloads and builds a local index. Network or site restrictions may leave scores unavailable.
- **Prefer to leave testing off**  Press Control and Option together, release both, type a title and press Return. You can also use the contextual menu under Services → 查看影视评分. If the modifier-only shortcut requests Input Monitoring, choose a letter shortcut such as ⌃⌥K in 通用 (General) instead. The Safari menu itself does not need Input Monitoring.
- **Update or remove**  Disable the test extension and quit FilmPeek. To update, back up and replace the old app, then repeat setup. To uninstall, first disable login launch and clear any optional key or cache if desired. Quit the app and move it to Trash. Preferences and the IMDb index may remain.

**Privacy**  The extension sends selected text to the app only when you click 影分快查. Lookups contact external catalogs. Avoid selecting private information. For personal, noncommercial lookups only.

### Verify the download

Save the DMG and the matching `.dmg.sha256` file to Downloads with their original names. Run this in Terminal. Look for `OK`. If it fails, stop, check both names and download again.

```sh
cd ~/Downloads && shasum -a 256 -c FilmPeek-0.7.0-Safari-Beta.1-Universal.dmg.sha256
```

[Apple’s first-launch guidance](https://support.apple.com/en-us/102445) · [Safari settings and profiles](https://support.apple.com/en-us/102343) · [Privacy and permissions](https://github.com/yaooop-tech/FilmPeek/blob/main/docs/PRIVACY.md#english)

[Apple · Testing Safari web extensions](https://developer.apple.com/documentation/safariservices/running-your-safari-web-extension#Configure-Safari-in-macOS-to-run-unsigned-extensions) · [Distribution for beta testing](https://developer.apple.com/documentation/safariservices/distributing-your-safari-web-extension)
