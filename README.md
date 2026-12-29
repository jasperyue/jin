# Jin

Jin 是一款原生 macOS 菜单栏电池工具。电池下方的细线表示剩余电量，表情随电量和充电状态变化。

![Jin 在浅色和深色菜单栏中的五种电池表情](preview.png)

电量在 0–20% 时显示疲惫表情，21–79% 时微笑，80–100% 时笑弯眼。充电时闪电每秒明暗交替，每 6 秒眨一次眼。没有内置电池时显示问号。

## 安装与使用

发行包适用于 Apple Silicon Mac，要求 macOS 13 或更新版本。可通过 [Homebrew tap](https://github.com/jasperyue/homebrew-tap/blob/main/Casks/jin.rb) 安装。

```sh
brew install --cask jasperyue/tap/jin
open -a Jin
```

也可以从 [GitHub Releases](https://github.com/jasperyue/jin/releases/latest) 下载 DMG，将 `Jin.app` 拖到「应用程序」后打开。发行包使用本地签名，未经过 Apple 公证。

Jin 只在菜单栏显示图标。点击图标可以查看供电状态和时间估算、切换百分比显示或启用登录启动。应用跟随系统首选语言，支持简体中文、繁体中文和英文。

## 构建

安装 Xcode 或含 Swift 的 Command Line Tools，在仓库根目录运行以下命令。

```sh
bash scripts/build.sh
open dist/Jin.app
```

`bash scripts/package-dmg.sh` 会重新构建应用，在 `dist/` 生成当前架构的 DMG 和 SHA-256 校验文件。发布步骤见[发布说明](docs/RELEASING.md)。

应用使用 Swift、AppKit 和 IOKit，无第三方依赖，无网络请求。系统通知触发电量刷新，无定时轮询。仅在充电动画运行时保留三张图像，停止充电、休眠或开启「减少动态效果」时释放。构建脚本单独编译并运行 [测试](Tests/main.swift)，发行包仅包含运行所需的代码与资源。

## 应用图标

「关于 Jin」和 Finder 使用 [AppIcon.icns](Resources/AppIcon.icns)，包含 16、32、128 点各自的 1× 和 2× 图层。淡黄色图标改编自 [Battery Buddy 的图标](https://batterybuddy.app/images/Icon3x-p-500.png)。菜单栏的电量表情和充电动画由 [BatteryArt.swift](Sources/BatteryArt.swift) 独立绘制。

项目代码采用 [MIT 许可证](LICENSE)。第三方图标的授权请另行确认。
