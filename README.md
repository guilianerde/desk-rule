# desk-rule

Desk Rule 是基于 RustDesk 的点对点远程桌面。主控端直接连接被控端的 IPv4 或 IPv6 地址，默认使用 TCP 21118。只要两台设备之间已有 IP 路由，就可以使用局域网、Tailscale 或其他 VPN。

应用保留远程画面、鼠标、键盘、设备身份校验，以及临时密码和可选永久密码。连接路径移除了 RustDesk 的 ID 注册、打洞、中继和在线查询。桌面会话只允许控制所需的协议消息。

## 下载安装

前往 [GitHub Releases 下载页面](https://github.com/guilianerde/desk-rule/releases)，选择适合设备的 Android、Windows 或 macOS 测试版。安装要求及签名说明请参阅发布页面。

iOS 版通过 TestFlight 或 App Store 安装。未签名的 `Runner.app` 构建产物用于 CI 验证，不能直接安装到普通 iPhone。

## 使用

1. 两台设备都打开 Desk Rule。macOS 被控端需要在系统设置中允许 Desk Rule 使用「屏幕录制」和「辅助功能」。
2. 在被控端点 **Start sharing**，把可达 IP、界面显示的 **Fingerprint** 和 **Temporary password** 提供给主控端。
3. 在主控端输入被控端 IP 和指纹，点 **Connect**，按提示输入临时密码。裸 IPv4 或 IPv6 默认使用 21118，也可填写 `IPv4:端口` 或 `[IPv6]:端口`。
4. 在被控端点 **Stop sharing** 可关闭监听并结束已有会话。

共享默认关闭。首次连接前要从被控端核对指纹，Desk Rule 会在发送登录信息之前验证身份并加密 TCP 会话。

需要免重复输入时，可在被控端设置永久密码，主控端首次登录时勾选 **Remember password**。保存的密码凭据仅在该地址重新连接到相同设备指纹时使用；更换指纹后需重新输入密码。

## 从源码构建

源码需要 `libs/hbb_common`。如果源码来自 Git，运行 `git submodule update --init --recursive`。本项目使用的上游 RustDesk 基线是 `fdffc37bb067d14389350937effa3269b52b656d`，对应的 hbb_common 是 `fae47e024dd83cef6aaecde0aa7d11731df11649`。

安装 Rust、C/C++ 工具链和原生依赖 `libvpx`、`libyuv`、`aom`、`opus`。使用 vcpkg 时设置 `VCPKG_ROOT`，使用对应架构的依赖。原生桌面构建可复用仓库中的 Sciter UI：

```sh
python3 res/inline-sciter.py
cargo build --locked --release --features inline --bin desk-rule
```

把平台对应的 [Sciter 运行库](https://github.com/c-smile/sciter-sdk) 放在二进制旁。macOS 应用包也可以把 `libsciter.dylib` 放在 `Contents/Frameworks`。Flutter 源码保留原有 Rust bridge 接口，Flutter 构建仍需要项目原有的生成绑定。

### Android ARM64 开发测试包

Android 的适配目前在 `android-core` 分支，尚未完成真机互控验收。运行 **Desk Rule Android** 工作流可构建 `desk-rule-android-arm64-test.apk`。该开发测试包使用 Desk Rule 专用测试证书签名，应用 ID 为 `org.desk_rule.android`。首次从旧调试签名版本迁移时需卸载旧应用，会清除应用数据；此后由同一证书签名的版本可以覆盖安装。

工作流从 GitHub Actions Secrets `DESK_RULE_ANDROID_KEYSTORE_B64` 和 `DESK_RULE_ANDROID_KEYSTORE_PASSWORD` 读取测试密钥。请在安全位置备份密钥文件及密码；失去密钥后无法用新证书覆盖升级已有安装。此自签名证书仅用于测试，不代表 Google Play 或其他平台的发布认证。

在 Android 上打开 **Allow remote control**，并同意系统投屏授权。需要操作手机时，再打开 **Allow touch and keyboard control**，在辅助功能设置中启用 **Desk Rule input**。电脑通过手机可达的 IP、指纹和临时密码连接，默认 TCP 21118。停止应用内共享或系统投屏后，应检查远程画面停止、会话断开且端口关闭。

Flutter 构建可用 `python3 -m zipfile -e res/flutter-bridge.zip .` 恢复已生成的绑定；来源与校验值见 [res/flutter-bridge.md](res/flutter-bridge.md)。Android 构建步骤见 [.github/workflows/android-core.yml](.github/workflows/android-core.yml)。

### iOS 测试版

运行 **Desk Rule iOS** 工作流会先检查并测试直连 UI，再在 macOS runner 上生成无签名的 arm64 `Runner.app`。首次启用 App Store 发布时，在 GitHub 的 `ios-release` environment 中配置以下 Secrets：

- `IOS_BUILD_CERTIFICATE_BASE64`
- `IOS_BUILD_CERTIFICATE_PASSWORD`
- `IOS_PROVISIONING_PROFILE_BASE64`
- `APP_STORE_CONNECT_API_KEY`
- `APP_STORE_CONNECT_API_ISSUER_ID`
- `APP_STORE_CONNECT_API_KEY_ID`

配置后，手动运行该工作流并启用 `publish`，会生成签名 IPA、上传构建产物到 App Store Connect，并从 TestFlight 邀请测试人员安装。iOS 控制端需要 iOS 15 或更高版本。

### Windows x64 便携包

在 Windows 上准备 Visual Studio 的 x64 C++ Build Tools、Rust MSVC 工具链、Python 3、LLVM 和已运行过 `bootstrap-vcpkg.bat` 的 vcpkg。vcpkg 可以使用 `vcpkg.json` 中记录的上游基线。然后在源码目录的 PowerShell 中运行：

```powershell
.\scripts\build-windows.ps1 -VcpkgRoot C:\vcpkg
```

生成的 `target/windows-portable/desk-rule-windows-x64.zip` 解压后可直接打开 `desk-rule.exe`。请让 `sciter.dll` 留在同一目录。如果 Windows 防火墙挡住了入站连接，请在 Windows 上允许这台主控设备访问 TCP 21118。GitHub 仓库也可手动运行 **Desk Rule for Windows** 工作流生成同一个便携包。

运行直连协议测试：

```sh
cargo test --locked --lib direct::tests
```

上游代码和本项目的许可见 [LICENCE](LICENCE)。
