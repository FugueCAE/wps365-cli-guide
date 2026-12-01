# 01 · 安装与前提

## 系统要求

| 项 | 要求 | 检查命令 |
|---|---|---|
| 操作系统 | Windows / macOS / Linux，均为原生支持，不需要 WSL | `uname -a` 或 `ver` |
| Shell | bash / zsh（Windows 用 PowerShell 或 cmd） | `echo $SHELL` |
| 网络 | 可访问 `open.wps.cn` / `openapi.wps.cn` | `curl -I https://open.wps.cn` |
| 额外依赖 | 无。发行包是单个静态二进制 | — |

---

## 安装

先确认是否已装：

```bash
which wps365-cli
wps365-cli --version
```

**期望输出**：可执行路径（常见为 `~/.local/bin/wps365-cli`）与版本号。

### 官方发行包（`wps365-open/cli` Releases，0.3.6 实测）

| 平台 | 包名 |
|---|---|
| Windows x64 | `wps365-cli-x86_64-pc-windows-gnu.zip` |
| Windows arm64 | `wps365-cli-aarch64-pc-windows-gnu.zip` |
| macOS Apple Silicon | `wps365-cli-aarch64-apple-darwin.tar.gz` |
| macOS Intel | `wps365-cli-x86_64-apple-darwin.tar.gz` |
| Linux x64 | `wps365-cli-x86_64-unknown-linux-gnu.tar.gz` |
| Linux arm64 | `wps365-cli-aarch64-unknown-linux-gnu.tar.gz` |

下载地址形如：

```
https://github.com/wps365-open/cli/releases/download/v0.3.6/wps365-cli-aarch64-apple-darwin.tar.gz
```

> 只从该官方仓库或其 Releases 页面取包。**不要从未经验证的第三方地址下载可执行文件。**

### macOS 落地（本机实测可跑）

```bash
mkdir -p ~/.local/bin
curl -sL -o /tmp/wpscli.tar.gz \
  https://github.com/wps365-open/cli/releases/download/v0.3.6/wps365-cli-aarch64-apple-darwin.tar.gz
tar -xzf /tmp/wpscli.tar.gz -C /tmp
mv /tmp/wps365-cli ~/.local/bin/wps365-cli
chmod +x ~/.local/bin/wps365-cli
~/.local/bin/wps365-cli --version      # wps365-cli version 0.3.6
```

包内只有一个 Mach-O arm64 二进制，没有安装器。若系统拦截未签名程序：

```bash
xattr -d com.apple.quarantine ~/.local/bin/wps365-cli
```

### Windows 落地

解压 zip，把 `wps365-cli.exe` 放进 `%USERPROFILE%\.local\bin\`，确认该目录在 `PATH` 中即可。无需 WSL，也无需额外运行库。

### 已安装的话，用自带命令升级

```bash
wps365-cli update
```

它会从官方 CDN 拉取新版本，比手动下载替换更省事。手动装过之后 `update` 同样可用。

### `command not found`

检查 `~/.local/bin` 是否在 `PATH`：

```bash
echo $PATH | tr ':' '\n' | grep -i local
```

不在则加进 shell 配置：

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

（macOS 用 zsh 的话写进 `~/.zshrc`。）

---

## 配置目录（三平台不同）

| 平台 | 路径 | 查看命令 |
|---|---|---|
| Windows | `%APPDATA%\wps365-cli` | `wps365-cli config path` |
| macOS | `~/Library/Application Support/wps365-cli` | 同左 |
| Linux | `~/.config/wps365-cli` | 同左 |

这个目录存放 Client ID、Client Secret 与 Token。**它是你的身份凭证，不要打包分享给他人，也不要提交到任何仓库。**

建议收紧权限：

```bash
chmod 700 ~/.config/wps365-cli   # macOS 对应 ~/Library/Application Support/wps365-cli
chmod 600 ~/.config/wps365-cli/*
```

---

## 平台差异（2026-12-01 三端实测）

同一账号、同一企业、同一条 0.3.6 下，**三个平台能碰的对象完全一致**；差别只在包装形态与配置位置，以及 macOS 上几个专属细节：

1. **不要用 `--token-type app`。** `config init` 会顺带生成 app token，但 scope 未授予，调 `airsheet` / `drive` 一律 `403 invalid_scope (kso.drive.readwrite)`，`user me` 报 `incompatible with operation security`。固定走 delegated。
2. **`user list` 报 `invalid_scope: kso.contact.read`。** 设备码登录不带 `--scopes` 时通讯录类接口没有范围，重新授权补上即可，与套餐无关。
3. **没有 WPS 云盘本地同步目录。** Windows 客户端才会建 `WPS Cloud/WPSDrive` 目录；macOS 上不存在这份本地副本，文件类需求只能等 `drive` 接口恢复。
4. **别把内置 `wpscli` 当成本工具。** WPS Office 安装包自带 `/Applications/wpsoffice.app/Contents/MacOS/wpscli`（1.1.0），只做本地格式转换（PDF↔Office、图片、CAD、拆分合并、水印、加密），没有云文档接口。两个程序名字不同，可以共存。

> 权益点结论跨平台不变：`airsheet` / `dbsheet` / `airpage get` / `user me` 可用；`drive` 系 403、`drive doclib` 403、`airpage block` 对 `.md` 类型拒绝。

---

## 下一步

装好之后进入 [02 授权流程](02-auth.md)。

---

## TBD / 待补充

- [x] 官方安装方式的准确地址：`wps365-open/cli` 的 Releases 页面（四平台包齐备，macOS arm64 已实测）
- [x] 各平台的依赖差异：均为静态单二进制，无额外依赖；Windows 原生可用，不必 WSL
- [ ] 版本兼容性梯度（哪个版本起支持 device 授权）
