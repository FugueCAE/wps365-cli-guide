# 01 · 安装与前提

## 系统要求

| 项 | 要求 | 检查命令 |
|---|---|---|
| 操作系统 | Linux / macOS（Windows 建议 WSL） | `uname -a` |
| Shell | bash / zsh | `echo $SHELL` |
| 网络 | 可访问 WPS 服务 | `curl -I https://open.wps.cn` |

---

## 安装

```bash
which wps365-cli
wps365-cli --version
```

**期望输出**：可执行路径（常见为 `~/.local/bin/wps365-cli`）与版本号。

> `TBD`：安装包获取渠道尚未在本仓库验证。请从官方发布渠道获取，或参考项目的构建说明自行编译。**不要从未经验证的第三方地址下载可执行文件。**

### 已安装的话，用自带命令升级

```bash
wps365-cli update
```

它会从官方 CDN 拉取新版本。这比手动下载替换更安全，也说明「更新渠道」不需要自己维护。

如果提示 `command not found`，检查 `~/.local/bin` 是否在 `PATH` 中：

```bash
echo $PATH | tr ':' '\n' | grep -i local
```

不在的话加进 shell 配置：

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

---

## 配置目录

```bash
ls -l ~/.config/wps365-cli/
```

这个目录存放 Client ID 与 Token。**它是你的身份凭证，不要打包分享给他人，也不要提交到任何仓库。**

建议收紧权限：

```bash
chmod 600 ~/.config/wps365-cli/*
```

---

## 下一步

装好之后进入 [02 授权流程](02-auth.md)。

---

## TBD / 待补充

- [ ] 官方安装方式的准确地址
- [ ] 各发行版的依赖差异（是否需要额外系统库）
- [ ] 版本兼容性梯度（哪个版本起支持 device 授权）
