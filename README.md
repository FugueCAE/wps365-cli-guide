# wps365-cli-guide

> WPS 365 命令行工具（`wps365-cli`）对接实战指南：安装、授权、权限分层、排错。
> 面向需要在脚本或 AI 助手中读写 WPS 云文档 / 表格的开发与运维人员。

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## 这个仓库解决什么问题

`wps365-cli` 本身能用，但对接过程中有四类问题官方文档通常一句话带过，实际会卡住半天：

| 问题 | 表现 | 本文档位置 |
|---|---|---|
| **Token 会过期，且刷新不一定有用** | 报 `401 invalid_grant`，反复 refresh 全部失败 | [docs/04](docs/04-troubleshooting.md) |
| **权限是分层的，不是一次性给齐** | 能登录但读不到文档，或列表为空 | [docs/03](docs/03-permissions.md) |
| **`404` 不代表文档不存在** | 无权限时服务端可能返回 not found | [docs/04](docs/04-troubleshooting.md) |
| **三种链接长得不一样，用途完全不同** | 拿到后台链接给别人，对方根本打不开 | [docs/05](docs/05-links.md) |

---

## ⚠️ 先确认这件事，否则后面全是白做

**云文档、日历类接口受「企业套餐权益点」限制，不是有账号就能调。**

授权成功、scope 显示齐全（含 `kso.drive.readwrite`）之后，`drive list`、`drive file search`、`drive doclib list`、`calendar list` 仍可能统一返回：

```
403 kso: PermissionDenied err: ErrPrivileges: interface_company_doc
hint: 企业套餐权益不足 …… 这不是 OAuth scope 问题
```

**这个 403 与个人权限、OAuth scope 都无关，是当前企业未开通该接口对应的「权益点」。** 授权时申请到 scope 也不能绕过。

实测（0.3.5，某企业账号，已授权且 scope 齐全）：

| 命令 | 结果 | 缺失权益点 |
|---|---|---|
| `user me` | ✅ | — |
| `user search` | ✅ | — |
| `drive list` | ❌ 403 | `interface_company_doc` |
| `drive file search` | ❌ 403 | `interface_company_doc` |
| `drive doclib list` | ❌ 403 | `interface_team_manage` |
| `calendar list` | ❌ 403 | `interface_update_user_schedule` |

> **重要提醒：不要用「我买的是高级版」来推断一定能用。**
> 报错里点名的套餐是「商业高级版 / 商业旗舰版」，与常见的「高级版」未必是同一产品；即使套餐等级够，权益点也可能未单独开通。
> **唯一可靠的判断依据是报错里那句 `权益点 xxx`** —— 出现即说明缺这个权益点，与账号、scope、文档共享都无关。

详见 [docs/04 排错](docs/04-troubleshooting.md)。

---

## 三条最值钱的结论（先看这三条，能省一半时间）

**1. 遇到 `401 invalid_grant`，不要试图「修复」，直接重新做 device 授权。**

刷新 token 这条路，在 refresh token 已经丢失时永远走不通（常见于长期未使用、或在其他环境重新授权过）。反复执行 refresh 只是浪费时间。

**2. Client ID 可以共用，权限不会共用。**

同一个 Client ID 下，每个人的 Token 各自独立，能看到哪些文档取决于该文档是否共享给了他本人。所以「授权成功但看不到团队文档」通常是共享关系问题，而不是配置错误。

**3. 先分清是「认证问题」还是「权限问题」。**

- `401` = 认证问题 → 重新授权
- `403` / `404` / 空列表 = 权限问题 → 检查共享

这两类的处理方式完全不同，混在一起排查会很慢。

---

## 快速开始

```bash
# 1. 确认已安装（升级用 wps365-cli update）
which wps365-cli && wps365-cli --version

# 2. 绑定应用
#    管理员首次：  wps365-cli config init --new
#    普通成员：    wps365-cli config init --app-id <管理员给的 app-id>
wps365-cli config init --app-id <app-id>

# 3. 配置凭据（client_id / client_secret 由管理员提供）
wps365-cli auth setup

# 4. 设备码授权（会打印链接 + code，需人工在浏览器完成）
wps365-cli auth login --device

# 5. 确认登的是谁
wps365-cli user me

# 6. 零知识权限测试：直接搜文件
wps365-cli drive file search --keyword "test" --page-size 5 -o table

# 7. 一键体检
bash examples/check-auth.sh
```

详细步骤：

- [docs/01 安装与前提](docs/01-install.md)
- [docs/02 授权流程](docs/02-auth.md)
- [docs/03 权限分层与自检](docs/03-permissions.md) ← 最重要
- [docs/04 排错手册](docs/04-troubleshooting.md)
- [docs/05 链接类型辨析](docs/05-links.md)

---

## 命令总览（0.3.5 实测）

| 命令组 | 用途 |
|---|---|
| `config` | 本地配置与应用绑定（`config init` 创建/绑定应用） |
| `auth` | 授权管理（`setup` / `login` / `status` / `refresh` / `logout` / `clean` / `token` / `qrcode`） |
| `user` | 企业用户与组织架构（`user me` 确认当前账号） |
| `drive` | 云文档与文件（`list` / `doclib` / `file` / `file-content` / `file-path` / `link` / `recent-file`） |
| `airsheet` | 智能表格 |
| `dbsheet` | 多维表数据 |
| `airpage` | 智能文档 |
| `im` | 消息与群会话 |
| `mail` | 邮箱与邮件 |
| `calendar` | 日历与忙闲 |
| `meeting` | 在线会议 |
| `api` | 调用未封装的底层接口 |
| `mcp` | 以 stdio MCP server 方式暴露命令 |
| `update` | 从官方 CDN 更新自身 |

> 全局参数：`--dry-run`（只打印请求不发送）、`--jq`（内置 jq 过滤）、`--flatten`（扁平化输出）。

---

## 角色区分（重要）

| 角色 | 能做什么 | 不能做什么 |
|---|---|---|
| **管理员** | 在 WPS 开放平台创建应用、获取 Client ID、配置组织权限、为成员共享文档 | — |
| **使用者** | 用管理员提供的 Client ID 授权**自己的账号**、读写被共享的文档 | **不能自行创建应用**（自建应用与团队文档不在同一组织，共享关系会失效） |

如果你不是管理员，直接向管理员索取 Client ID 即可，不需要访问开放平台后台。

---

## 免责与状态说明

- 本仓库是**社区经验整理**，非 WPS 官方文档，不保证与所有版本一致。
- 标注 `TBD` 的内容表示**作者未在真实环境中验证**，欢迎提交 PR 补全。
- 所有命令以本机 `wps365-cli --help` 实际输出为准。**本仓库只保证流程正确，不保证每个子命令都叫这个名字。**

---

## 贡献

见 [CONTRIBUTING.md](CONTRIBUTING.md)。目前最需要补充的是：

- [ ] `TBD`：`--role-id`（编辑类角色）与 `--scope`（部门 / 指定人）的完整取值
- [ ] `TBD`：`drive link open` 返回结构中链接 URL 的字段名
- [ ] `TBD`：device 流程是否强制要求 `client_secret`（不同应用模式可能不同）
- [ ] `TBD`：跨组织共用同一 app-id 是否可用（实测结论）

---

## License

[MIT](LICENSE)
