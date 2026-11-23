# 02 · 授权流程（device code）

> 本文命令均在本机 `wps365-cli 0.3.5` 实测确认。

---

## 两步走：先配凭据，再做授权

很多人把这两步混在一起，结果授权成功但读不到东西。它们解决的是不同问题：

| 步骤 | 作用 | 命令 |
|---|---|---|
| 配凭据 | 告诉工具「用哪个应用去访问」 | `auth setup` |
| 做授权 | 告诉服务端「代表哪个具体的账号」 | `auth login --device` |

---

## 第一步：配置凭据

```bash
wps365-cli auth setup
```

需要填入两个值：

- `client_id`：应用标识
- `client_secret`：应用密钥

**这两个值必须由企业管理员提供。**

管理员侧的准备方式（仅需一次）：

```bash
wps365-cli config init --new      # 在浏览器中创建新应用并完成绑定
```

走完后会拿到 `client_id`、`client_secret` 和一个 `app-id`，分发给使用者。

> 普通成员不要执行 `config init --new`。自建应用与团队文档往往不在同一组织下，后续共享关系会对不上，表现为「授权成功但什么都读不到」。

### 使用者：绑定管理员已建好的应用

```bash
wps365-cli config init --app-id <管理员给的 app-id>
```

**这条命令是普通成员的正确入口** —— 不需要「创建应用」的权限，只需要「绑定已有应用」。绑完之后再执行 `auth setup` 填凭据（或按提示交互）。

如果已绑定过、想重新绑：

```bash
wps365-cli config init --app-id <app-id> --force
```

---

## 第二步：检查当前状态

```bash
wps365-cli auth status
```

输出是 JSON，关键字段如下（部分）：

```json
{
  "client_id_configured": true,
  "client_secret_configured": true,
  "delegated": {
    "status": "expired",
    "remaining_seconds": 0,
    "access_token_expires_at": "2026-09-15T10:55:54+08:00",
    "granted_scopes": [
      "kso.drive.readwrite",
      "kso.file.read",
      "kso.file_permission.read",
      "kso.user_base.read"
    ]
  }
}
```

### 字段含义

| 字段 | 含义 | 怎么用 |
|---|---|---|
| `client_id_configured` | 凭据是否已填 | `false` → 先做 `auth setup` |
| `delegated.status` | 授权状态 | `expired` → 重新授权；正常时非此值 |
| `delegated.remaining_seconds` | 剩余有效秒数 | `0` 即已过期 |
| `delegated.granted_scopes` | **实际授予的权限范围** | 见下 |
| `delegated.has_refresh` | 是否持有 refresh token | `false` 或刷新报错 → 只能重新授权 |

### granted_scopes 是权限的书面证据

这一项直接告诉你「这个 Token 能干什么」，比猜测靠谱：

| scope | 含义 |
|---|---|
| `kso.drive.readwrite` | 云文档读写 |
| `kso.file.read` | 文件读取 |
| `kso.file_permission.read` | 文件权限信息读取 |
| `kso.user_base.read` | 用户基础信息读取 |

如果缺少你需要的 scope，说明授权时没有申请该范围，重新授权时补上即可。

---

## 第三步：执行授权

```bash
wps365-cli auth login --device
```

（`--scopes` 可省略，走默认范围；`--device` 在环境支持时会自动打开浏览器，无图形界面时同样可用。）

如果走授权码模式（需要交互终端），则**必须显式传 `--scopes`**：

```bash
wps365-cli auth login --scopes kso.drive.readwrite,kso.file.read
```

### 会发生什么

1. 终端打印**授权链接**和 **device code**；
2. 浏览器打开链接，登录目标 WPS 账号；
3. 页面确认 device code；
4. 成功后 Token 自动写入本地配置。

### 想在手机上扫码？可以先生成二维码

```bash
wps365-cli auth qrcode <授权链接>
```

`auth qrcode` 能把任意 URL 编码成二维码，输出 PNG 文件或终端 ASCII，适合在无浏览器的环境里用手机扫。

### 三个必须注意的点

| 注意点 | 原因 |
|---|---|
| device code 有时效 | 超时重跑命令，别用过期 code |
| **必须授权目标账号** | 多人共用机器时最容易授权成别人的账号，之后权限全错位 |
| 这一步必须人工完成 | 浏览器里的确认无法由脚本代替 |

---

## 第四步：确认登的是谁

```bash
wps365-cli user me
```

这是最直接的「身份验证」命令，确认当前 Token 对应哪个账号。

可选参数：

```bash
wps365-cli user me --token-type delegated   # 用户身份
wps365-cli user me --token-type app         # 应用身份
```

---

## 刷新失败了怎么办

```bash
wps365-cli auth refresh
```

如果返回 `401 invalid_grant` 或 `refresh token not found`：

**不要继续尝试修复，直接重新 `auth login --device`。**

原因：refresh token 已不存在（长期未使用，或在别处重新授权过，旧的会被作废）。这条链路是断的，刷新永远走不通。

---

## 其他有用命令

| 命令 | 作用 |
|---|---|
| `wps365-cli auth token` | 打印当前 access token（调试用，**别贴到聊天或日志里**） |
| `wps365-cli auth logout` | 删除本地 delegated token |
| `wps365-cli auth clean` | 清空全部凭据（含 client_id 与自动生成的密钥） |
| `wps365-cli user me` | 确认当前账号 |

---

## 下一步

授权成功后**不要立刻读写数据**，先做 [03 权限自检](03-permissions.md)。

---

## TBD / 待补充

- [ ] device 流程是否强制要求 `client_secret`（不同应用模式可能不同）
- [ ] Token 有效期的准确时长与自动续期机制
- [ ] 同一台机器切换多个 WPS 账号的处理方式
