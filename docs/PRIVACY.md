# 隐私与权限 · Privacy and permissions

[返回中文说明](../README.md) · [Back to English](../README.en.md)

## 查询时发生了什么

1. 手动输入时，按回车才提交。使用 Safari 扩展时，只有点「影分快查」菜单项才发送选中文字。系统服务读取本次服务请求中的选区。请只选片名，别选含个人信息的段落。
2. Safari 扩展经本机消息和 `filmpeek://lookup?title=…` 把片名交给 Mac 应用。其他能调用这个 URL 的程序也可以发起查询。系统可能记录链接，不要用它传递秘密。
3. 匹配时会向 Wikidata、豆瓣发送片名和检索变体。补充编号时可能向 Rotten Tomatoes 和 Metacritic 发送原名或别名。按需加载各站条目，首次使用 IMDb 时会从官方数据集下载评分文件。查新片需要联网。
4. 如配置 MDBList，应用会向其 HTTPS 接口发送 IMDb 编号和个人密钥。密钥保存在本机钥匙串。接口请求将密钥作为查询参数发送，应用禁用该请求的磁盘缓存及重定向。请勿公开请求 URL。
5. 豆瓣小窗和备用读取使用本应用的 WebKit 网站数据存储。网页和嵌入内容可能使用 Cookie 或加载第三方资源。应用不导入 Safari 登录信息。关闭自动详情或网页备用读取不会关闭豆瓣的片名与摘要请求。

没有 FilmPeek 账号、开发者中转服务器或内置分析 SDK。连接各网站时，对方仍可看到来自设备的请求和 IP 地址。

## 权限

- Safari 扩展声明 `contextMenus`、`nativeMessaging` 与 `activeTab`。可临时访问操作时的当前页面。没有全站常驻脚本，没有请求历史记录或 Cookie 权限。
- 纯修饰键组合仅订阅系统修饰键状态变化。利用键鼠活动总计数排除搭配其他键、鼠标点击或滚动的操作，不保存打字内容。录入快捷键时只在设置窗口读取组合。普通组合通过 macOS 的全局快捷键接口注册。
- 部分 Mac 会要求输入监控权限。只在你需要纯修饰键且信任本机构建时决定是否允许，也可改用含字母的组合或系统服务。应用不会自动开启此权限。
- 默认隐藏菜单栏图标，不自动注册登录项。选择登录时启动后，macOS 可能要求在系统设置确认。

## 本机保留什么

| 内容 | 存放与清理 |
| --- | --- |
| 片名、候选、编号、评分、上次结果 | `~/Library/Application Support/FilmPeek/cache.sqlite` 及 SQLite 辅助文件。设置 → 数据与隐私 → 清除查询缓存 |
| IMDb 评分索引 | 同一目录的 `imdb-ratings.sqlite`。退出后可单独删除，下次需要时会重新下载 |
| 可选的 MDBList 密钥 | 登录钥匙串，服务 `com.yaooop.FilmPeek`、账号 `mdblist`。在数据与隐私中点「移除」 |
| 偏好与网页 | macOS 偏好设置和 WebKit 管理的网站数据，独立于查询缓存 |

评分一天内优先复用，尝试更新失败时可能继续显示最多约 30 天内写入的旧缓存。候选通常复用七天，站点映射一小时，上次评分一天。这些时间控制读取，不保证到期即从磁盘删除。清除查询缓存不会删除设置、网站数据、密钥或 IMDb 索引。卸载应用也可能保留这些内容。

## English

Press Return to submit a title. The Safari extension passes a selection through native messaging and a local `filmpeek://lookup` URL only when you choose the menu item. Other applications can also initiate lookups with this URL. The OS may log URLs. Do not submit secrets.

- **Network.** Title variants go to Wikidata and Douban. Original titles or aliases can reach Rotten Tomatoes and Metacritic during matching. The client requests detail pages as needed. The IMDb index downloads directly to your Mac. Optional MDBList receives the IMDb ID and your key over HTTPS. The API key is sent in a query parameter. Disk caching and redirects are disabled for this request. Never post request URLs containing a key.
- **Web views.** Embedded pages use the app's persistent WebKit store. Websites may set cookies and fetch other resources. The app does not import Safari sessions. Turning off the Douban window and fallback reader still allows title and summary requests.
- **Permissions.** Safari uses `contextMenus`, `activeTab` and `nativeMessaging`. It does not inject a permanent content script or ask for history or cookie access. The shortcut observer listens only to modifier changes and compares aggregate keyboard and mouse activity counts to reject accidental triggers. It does not log what you type. Custom shortcut recording is local to Settings. Some Macs require Input Monitoring for modifier-only shortcuts. A standard combination with a letter or macOS Services provides an alternative.
- **Storage.** In `~/Library/Application Support/FilmPeek/`, `cache.sqlite` stores searches and results, and `imdb-ratings.sqlite` holds the local IMDb index. Typical reuse windows are seven days for candidates, one hour for identity matches and one day for scores and the last result. A stale score may be used if refreshing fails. Expiration governs reuse, not physical deletion.
- **Removal.** Settings → 数据与隐私 → 清除查询缓存 clears lookups. The IMDb file, preferences, WebKit data and Keychain item are separate. Remove the optional key with 移除 before uninstalling. Quit before manually removing the IMDb index. Login is opt-in. FilmPeek operates without a developer-hosted relay, user accounts or analytics SDK. Providers can still see requests and IP addresses.

The developer tool `FilmProbe` prints titles, IDs and links. Redact its output and local file paths before sharing diagnostics.
