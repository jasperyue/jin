# 发布 Jin

## 本地打包

```sh
bash scripts/package-dmg.sh
```

在 Apple Silicon Mac 上，`dist/` 会生成 `Jin.app`、`Jin-<版本号>-arm64.dmg` 和对应的 `.sha256` 文件。发布前请挂载镜像，检查应用和 Applications 链接，在目标 Mac 上验证菜单交互。应用要求 macOS 13 或更新版本，使用 ad-hoc 签名，未经过 Apple 公证。

## Homebrew 发布前提

- 在 Apple Silicon Mac 上安装 Xcode 命令行工具和 GitHub CLI，运行 `gh auth login`。账号需要对应用仓库和 `jasperyue/homebrew-tap` 都有写权限。
- 脚本从 `git remote get-url origin` 读取 GitHub 应用仓库。仓库须属于 `jasperyue`，并且拉取和推送地址须指向同一仓库。支持 HTTPS 和 SSH。
- 脚本更新 [jasperyue/homebrew-tap 中的 Casks/jin.rb](https://github.com/jasperyue/homebrew-tap/blob/main/Casks/jin.rb)。
- cask 须使用 `cask "jin" do`、`app "Jin.app"`、一个三段式 `version` 和一个小写十六进制 `sha256`。下载地址须与 `origin` 一致，保留 Ruby 版本插值。

```ruby
  url "https://github.com/jasperyue/jin/releases/download/v#{version}/Jin-#{version}-arm64.dmg"
```

## 发布新版本

1. 更新根目录 `VERSION`，递增 `BUILD_NUMBER`，编写 `docs/RELEASE-v版本号.md`。
2. 运行 `python3 -B scripts/test-release-cask.py` 检查 cask 更新逻辑。提交所有源码和发布说明，保持工作区干净。
3. 运行 `bash scripts/release-homebrew.sh --dry-run` 核对目标仓库、版本和文件名。此预览仅检查本地信息，不需要登录或安装 GitHub CLI。
4. 确认可以对外发布后，运行 `bash scripts/release-homebrew.sh`。

脚本先检查远端 cask 和 tap 写权限，然后构建、测试并验证 DMG，推送当前分支和版本标签，创建 GitHub Release 草稿。脚本会下载上传的文件，核对 SHA-256、验证磁盘映像并检查 Ruby 语法，随后公开 Release，最后通过 GitHub Contents API 更新 cask 的版本号和校验值。其他字段保持不变。

## 恢复中断的发布

若 Release 已创建但发布流程中断，可运行以下命令继续。

```sh
bash scripts/release-homebrew.sh --resume
```

本机 HEAD 必须与远端标签指向相同提交。若草稿缺少文件，请先从原始 `dist/` 补传缺失的文件。重新打包可能改变校验值，请勿替换已发布的 DMG。

脚本会下载已有文件继续验证，跳过已匹配的 cask。若 tap 版本更高，或同版本的校验值不同，脚本会拒绝更新。
