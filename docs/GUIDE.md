# 安装与排错 · Setup and troubleshooting

[中文首页](../README.md) · [English guide](#english) · [隐私与权限](PRIVACY.md)

## 在 Mac 上安装

### Safari 测试版 DMG

[下载测试版](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0-safari-beta.1)，支持 macOS 14+、Safari 17+、Apple 芯片和 Intel，已包含 Safari 扩展。按[安装与启用指南](SAFARI-BETA.md)核对文件、安装并开启右键菜单。测试版未公证，首次打开可能被拦截。Safari 的「允许未签名的扩展」开关会在完全退出后重置。测试结束后请关闭。

### 从源码安装

v0.7.0 源码可在本机编译。只用快捷键与系统服务时无需开发者证书或 API 密钥。

1. 在「终端」运行 `xcode-select --install`，按提示装好 Apple 命令行工具。如果已有近期版本的命令行工具或 Xcode，跳过这一步。
2. 从 [v0.7.0 发布页](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0) 下载 `FilmPeek-0.7.0-source.zip`。如需检查下载是否完整，将同名的 `.zip.sha256` 文件与 ZIP 放在同一文件夹。在终端输入 `cd` 和一个空格，把该文件夹拖进去，按回车，再运行 `shasum -a 256 -c FilmPeek-0.7.0-source.zip.sha256`。若未显示 `OK`，先核对文件名与版本，重新下载后再试。
3. 解压 ZIP。再次用 `cd` 加空格和拖放的方式，进入含有 `Package.swift` 和 `script` 的文件夹。运行下面的命令。编译完成后会打开 `/Applications/影分快查.app`。

```sh
bash script/build_and_run.sh --install
```

| 需要什么 | 怎么选 |
| --- | --- |
| 只用快捷键与系统服务 | 脚本找不到 Apple Development 签名身份时会自动采用此方式。也可显式运行 `FILMPEEK_SIGN_IDENTITY=- bash script/build_and_run.sh --install`。 |
| Safari 一级右键入口 | 需要本机已有可用的 Apple Development 证书及对应私钥。脚本会选用找到的第一个身份。看到 `Safari extension included` 后，在查询框点齿轮 → 查询 → 打开 Safari 扩展设置，勾选「影分快查」。 |
| 没有写入「应用程序」的权限 | 运行 `bash script/build_and_run.sh --build-only`。退出旧版，把 `outputs/影分快查.app` 复制到个人目录下的 `~/Applications` 并打开。手动替换前请自行备份。 |

## 第一次查询

- 同时按下 **Control + Option** 并全部松开，输入 `危笑 Smile`，回车。遇到同名作品，用 ↑ ↓ 和回车选择，也可以补上年份，如 `三体 (2023)`。
- 也可选中网页上的片名，右键选「影分快查」或「服务 → 查看影视评分」。每次只选一部作品，最多 120 个字。片名会发给外部目录，避免选中私人内容。[了解数据流向](PRIVACY.md)
- 点击已匹配的评分行打开原站。按 Esc 或点击外部收起浮卡。豆瓣详情小窗独立保留。只看分数时，可以关闭「查询 → 查询后自动打开豆瓣详情」。

## 常见问题

| 现象 | 处理方式 |
| --- | --- |
| 菜单栏没有图标，找不到设置 | 默认隐藏。从「应用程序」打开影分快查，点击查询框的齿轮或按 ⌘ 加逗号。进入「通用 → 显示菜单栏图标」恢复。 |
| 快捷键没反应 | 先打开应用，检查「通用 → 全局快捷键」。按下两个键时不要再按其他键、点击或滚动。若提示权限，可自行选择允许输入监控并点「重新检测」，也可点组合键改成带字母的快捷键，如 ⌃⌥K。Esc 取消录入。 |
| Safari 右键没有入口 | 测试版先重新勾选「设置 → 开发者 → 允许未签名的扩展」。再看「查询」页是否提示未包含扩展。若已包含，检查 Safari 当前用户场景下的扩展开关，并先在普通窗口测试。[Apple 扩展指南](https://support.apple.com/zh-cn/102343) |
| 「服务」里没有菜单项 | 在「系统设置 → 键盘 → 键盘快捷键 → 服务」启用「查看影视评分」。部分网页不支持文本服务，可改用快捷键。[Apple 服务指南](https://support.apple.com/zh-cn/guide/mac-help/mchlp1012/mac) |
| 搜不到、版本不对或显示「—」 | 换用原名或加年份，剧集可尝试指定季度。悬停评分行看原因，右键片名可刷新。首次 IMDb 查询需下载并建立本地索引，也可到「数据与隐私 → 更新 IMDb 评分」。网站可能尚未收录、需要验证或暂时不可用。 |
| 关了浮卡还在运行 | 隐藏图标并启用可用的全局快捷键后，关闭全部窗口，等待约 5 秒。最小化的豆瓣页面仍在运行，索引更新也会推迟待机。完全退出会停用快捷键。重启后需打开一次应用，或在「通用」开启「登录时启动」。 |

## 更新与卸载

**更新测试版**　先备份旧版，按[测试版指南](SAFARI-BETA.md)替换应用并重新确认扩展。

**更新源码版**　从[发布页](https://github.com/yaooop-tech/FilmPeek/releases/latest)下载新版，解压至新文件夹后再运行安装命令。`--install` 会停止当前用户运行的影分快查，并把「应用程序」中的旧版移至本次源码目录的 `work/install-backup.*/`。要回退，先退出新版，再用备份恢复应用。应用备份不含个人设置或查询数据。删除源码目录前请另存需要的备份。

**卸载**　在「通用」关闭登录启动。如需清除记录或可选密钥，先到「数据与隐私」清除查询缓存、移除 MDBList 密钥。点「退出影分快查」，将应用移到废纸篓。偏好、网页数据和本地索引可能保留，详见[本机数据说明](PRIVACY.md)。

---

## English

[English overview](../README.en.md) · [Privacy and permissions](PRIVACY.md#english)

### Install on macOS 14 or later

The [Safari beta DMG](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0-safari-beta.1) includes the extension for Safari 17+ on Apple silicon and Intel. [Read the beta guide](SAFARI-BETA.md#english) for verification, setup and troubleshooting. This beta is not notarized and macOS may block the first launch. Safari resets **Allow unsigned extensions** on quit. Turn it off after testing.

### Build from source

You can also build v0.7.0 on your Mac. The interface is in Simplified Chinese. Keyboard search and macOS Services work without a developer certificate or API key.

1. If you don’t have recent Apple Command Line Tools or Xcode, run `xcode-select --install` in Terminal and complete the installer.
2. Download `FilmPeek-0.7.0-source.zip` from the [v0.7.0 release](https://github.com/yaooop-tech/FilmPeek/releases/tag/v0.7.0). To check the download, put its `.zip.sha256` file beside the ZIP. Type `cd` and a space in Terminal, drag the containing folder into the window and press Return. Run `shasum -a 256 -c FilmPeek-0.7.0-source.zip.sha256`. If it doesn’t report `OK`, check the filenames and version, then download both files again.
3. Extract the ZIP. Use the same `cd` and drag method to enter the folder containing `Package.swift` and `script`. Run the following command to build, install and open `/Applications/影分快查.app`.

```sh
bash script/build_and_run.sh --install
```

| Build option | Steps |
| --- | --- |
| Keyboard and Services | Automatic when no Apple Development identity is available. To request this build explicitly, run `FILMPEEK_SIGN_IDENTITY=- bash script/build_and_run.sh --install`. |
| Safari context menu | The script uses the first available Apple Development signing identity, which requires its matching private key. When the build prints `Safari extension included`, open the gear → 查询 → 打开 Safari 扩展设置 and enable 影分快查. |
| No write access to Applications | Run `bash script/build_and_run.sh --build-only`. Quit any running copy, back up the old app yourself, then copy `outputs/影分快查.app` to `~/Applications` and open it there. |

### First lookup

- Press **Control + Option** together and release both. Type `Smile (2022)` and press Return. Use ↑, ↓ and Return to choose between matches.
- Alternatively, select one title of up to 120 characters and right-click → 影分快查 or Services → 查看影视评分. The app sends titles to external catalogs. Keep private text out of the selection. [See the privacy guide](PRIVACY.md#english).
- Click a matched row to open the source page. Press Esc or click outside to dismiss the card. The separate Douban page stays open. Turn off 查询 → 查询后自动打开豆瓣详情 for scores only.

### Troubleshooting

| Symptom | What to try |
| --- | --- |
| No menu bar icon | Hidden by default. Open 影分快查 from Applications. Click the gear or press Command + comma. Turn on 通用 → 显示菜单栏图标 to restore it. |
| Shortcut does nothing | Launch FilmPeek and check 通用 → 全局快捷键. Avoid other keys, clicks and scrolling while holding the shortcut. If prompted, you can allow Input Monitoring and click 重新检测, or click the shortcut and record a combination with a letter such as ⌃⌥K. Esc cancels recording. |
| No Safari entry | For the beta, recheck Settings → Developer → Allow unsigned extensions. Check 查询 for a missing extension notice. If bundled, check the active Safari profile and try a regular window. [Apple’s extension guide](https://support.apple.com/102343) |
| No Services entry | Enable 查看影视评分 in System Settings → Keyboard → Keyboard Shortcuts → Services. Some pages don’t support text services. Try the shortcut instead. [Apple’s Services guide](https://support.apple.com/guide/mac-help/mchlp1012/mac) |
| Wrong title or missing score | Try the original title, year or season. Hover for status. Right-click the title → 刷新评分 to refresh. The first IMDb lookup downloads a local index. Retry via 数据与隐私 → 更新 IMDb 评分. Catalog gaps, verification and network issues can leave a dash. |
| App still running | Hide the icon, enable a working global shortcut and close all windows. Allow about five seconds for standby. Minimized pages stay open and index updates delay standby. Quitting stops the shortcut. After restarting your Mac, open the app or enable 通用 → 登录时启动 for future logins. |

### Update or remove

**Update the beta** by backing up and replacing the old app, then [checking the extension again](SAFARI-BETA.md#english).

**Update a source build** by extracting the [latest source release](https://github.com/yaooop-tech/FilmPeek/releases/latest) into a fresh folder and rerunning the install command. The script stops your running copies and moves the previous app from `/Applications` into `work/install-backup.*/` inside the new source folder. Quit the new app before restoring the backup. It contains the app only. Keep it separately if you plan to delete the source folder.

**Remove.** Disable launch at login in 通用. To remove searches and the optional MDBList key, use 数据与隐私 → 清除查询缓存 and 移除 before uninstalling. Click 退出影分快查 and move the app to Trash. Preferences, WebKit data and the IMDb index may remain. [See storage details](PRIVACY.md#english).
