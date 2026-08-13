# FlipNet

一个原生 macOS 菜单栏系统代理切换工具。支持：

- HTTP / HTTPS、SOCKS5、PAC 配置
- 添加、编辑、删除和快速选择代理
- 对指定网络服务开启或关闭系统代理
- 读取 macOS 当前代理状态
- 本地持久化代理配置
- JSON 配置导入、导出
- 登录时自动启动
- 识别当前系统代理是否匹配所选配置
- 并发测试所有代理的连接可用性和延迟

## 环境要求

- macOS 13 或更高版本
- Swift 5.8 或更高版本
- 完整开发体验建议安装 Xcode 14.3 或更高版本

## 开发运行

```bash
swift run FlipNet
```

也可以在 Xcode 中打开 `Package.swift`，选择 `FlipNet` scheme 后运行。

第一次修改代理时，macOS 会弹出管理员授权窗口。FlipNet 使用原生
`SystemConfiguration` 修改设置；普通状态读取不需要管理员权限。

## 当前 MVP 边界

- 配置存储在当前用户的 `UserDefaults` 中。
- 暂不支持需要用户名和密码的代理。
- App 运行期间会复用管理员授权；重新启动后 macOS 仍可能要求再次验证。正式分发版应迁移到签名的 privileged helper/XPC。
- HTTP / HTTPS 与 SOCKS 测速表示目标代理端口的 TCP 建连耗时；PAC 测试配置 URL 的访问耗时。
- 系统代理只影响遵循 macOS 系统代理设置的应用，并不等同于 VPN。

## 构建独立 App

安装完整 Xcode并选中对应开发者目录后执行：

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
make app
open .build-app/FlipNet.app
```

生成的 App 位于 `.build-app/FlipNet.app`，已设置 `LSUIElement = true`，不会显示 Dock 图标。
脚本默认使用临时签名，适合本机测试。发布前还需配置：

生成可拖入“应用程序”的 DMG：

```bash
make dmg
open .build-app/FlipNet.dmg
```

- Developer ID 签名
- Notarization
- 正式的 privileged helper
