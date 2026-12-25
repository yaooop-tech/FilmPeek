# 参与开发 · Contributing

[中文首页](README.md) · [English](README.en.md) · [安装与排错 / Setup](docs/GUIDE.md)

## 反馈与改进

- 查不到片名或匹配错误时，请提供可以公开的片名、年份、电影或剧集、查询入口和正确的公开条目链接。请勿粘贴浏览记录、带密钥的请求、证书、真实用户名或整屏截图。
- 反馈界面问题时，请说明 macOS 版本、外观模式和显示缩放。涉及快捷键时请说明按下和松开的顺序。安全或隐私漏洞请走[私密反馈](SECURITY.md)。
- 从 `main` 新建分支，一次聚焦一个问题。请用自拟数据给匹配、评分范围和缓存修改加测试。修改界面时比较浅色与深色，并检查键盘、中文输入法和 VoiceOver 标签。
- 请按 MIT 许可贡献可公开的原创代码，不提交真实 API 密钥、网站数据集、抓取的完整网页、签名材料或私人配置。涉及数据源时，请说明使用条件与失效后的行为。

## Working on a change

Use [Issues](https://github.com/yaooop-tech/FilmPeek/issues/new/choose) for public bug reports and suggestions. Give a shareable title, year, movie or series, lookup method and the correct public link. Include macOS version, appearance or key press order when relevant. Follow the [security policy](SECURITY.md) for sensitive reports.

Branch from `main` and keep each change focused. Use synthetic fixtures in offline tests. Check both appearances, input methods, keyboard navigation and accessibility labels for UI changes. For new data sources, describe their terms and failure modes. Submit original code under MIT. Exclude private configuration, keys, signing material, downloaded HTML and real datasets.

## 本地验证 · Local checks

使用近期完整 Xcode，在项目根目录运行。Use a recent full Xcode and run from the project root.

```sh
swift test --scratch-path work/build
FILMPEEK_SIGN_IDENTITY=- bash script/build_and_run.sh --build-only
codesign --verify --deep --strict "outputs/影分快查.app"
```

- `Sources/FilmCore` handles titles, identifiers, network requests, ratings and caches. `Sources/FilmShortcut` handles modifier sequences. `Sources/FilmPeek` contains AppKit windows and SwiftUI views. `SafariExtension` contains the selection menu and native handler.
- `--build-only` creates the app without installing or launching it. `FILMPEEK_SIGN_IDENTITY=-` excludes the Safari extension. See [setup](docs/GUIDE.md#english) for testing Safari with your own signing identity. Avoid changing global Xcode settings for a test.
- `swift run --scratch-path work/build FilmProbe "危笑 Smile" --catalog-only` performs a **live network lookup**. Only use public examples. The test suite does not need a network connection.
- 用 Icon Composer 编辑 [AppIcon.icon](Resources/AppIcon.icon)。在带 Icon Composer 的新版 Xcode 上运行 `bash script/build_icon.sh --export` 更新静态图标和预览。The normal build uses the layered source on Xcode 26 or newer and the checked-in icon with standalone Command Line Tools or older Xcode.
