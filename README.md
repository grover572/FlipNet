# FlipNet

FlipNet 是一个 macOS 菜单栏工具，用来切换系统代理。它直接修改当前网络服务的代理设置，不接管网络流量，也不是 VPN。

## 功能

- HTTP / HTTPS、SOCKS5 和 PAC 配置
- 添加、编辑、删除及一键切换配置
- 为不同网络服务分别设置代理
- 批量检查代理是否可用并显示连接延迟
- JSON 导入、导出
- 登录时启动

配置保存在当前用户的 `UserDefaults` 中。FlipNet 启动后只显示在菜单栏，不会出现在 Dock。

## 安装

打开 `FlipNet.dmg`，把 FlipNet 拖到“应用程序”文件夹，然后从应用程序中启动。

第一次修改系统代理时，macOS 会要求管理员授权。授权会在本次运行期间复用；退出 FlipNet 后重新打开，系统可能再次询问。

## 使用

| 切换代理与测速 | 添加代理配置 |
| --- | --- |
| <img src="docs/images/flipnet-panel.png" width="336" alt="FlipNet 主面板"> | <img src="docs/images/flipnet-editor.png" width="336" alt="FlipNet 添加代理配置"> |

1. 点击菜单栏中的网络图标。
2. 选择需要修改的网络服务，例如 Wi-Fi。
3. 点击 `+` 添加代理配置。
4. 点击配置行即可切换代理，顶部开关用于启用或关闭系统代理。
5. 点击测速按钮可以同时检查所有配置。

HTTP / HTTPS 和 SOCKS5 的延迟是与代理端口建立 TCP 连接所用的时间；PAC 显示的是访问配置地址所用的时间。

## 本地构建

需要 macOS 13 或更高版本，以及 Swift 5.8。建议安装完整 Xcode。

```bash
swift run FlipNet
```

也可以用 Xcode 打开 `Package.swift`，选择 `FlipNet` scheme 运行。

生成独立 App：

```bash
make app
open .build-app/FlipNet.app
```

生成带“应用程序”快捷方式的 DMG：

```bash
make dmg
open .build-app/FlipNet.dmg
```

构建结果位于 `.build-app`。脚本使用临时签名，适合本机测试；对外分发前需要配置 Developer ID 签名和 notarization。

## 限制

- 暂不支持需要用户名和密码的代理。
- 只有遵循 macOS 系统代理设置的应用会受到影响。
- 当前版本没有 privileged helper，重新启动 App 后可能需要再次授权。
