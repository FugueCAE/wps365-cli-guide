# 04 · 排错手册

> 按报错原文查找。先分清「认证问题」还是「权限问题」，这两类的修法完全不同。

---

## 快速分辨

| 报错 | 类别 | 第一动作 |
|---|---|---|
| `401` / `invalid_grant` | 认证 | 重新 device 授权 |
| `403` / `permission denied` / `无权限` | 权限 | 检查文档共享 |
| `404` / `not found` | 权限（多数情况） | 检查共享，再确认链接 |
| 返回空列表 | 权限 | 检查共享对象是否本人 |
| `command not found` | 环境 | 检查安装与 PATH |
| `400000003 Command not found` | 对象类型 / 命令组 | `.xlsx` 改用 `airsheet` |
| `unsupported office type` | 对象类型 | 该类型不支持这组接口，换通道 |
| `code: 0` 但位置写错 | 参数 | 字段用 `row_from` / `col_from`，写完读回 |
| `400 invalid op_type` | 参数 | `op_type` 只写 `cell_operation_type_formula` |
| `403` + `invalid_scope` | 授权范围（不是套餐） | 改用 delegated；确需该范围重授权补 `--scopes` |
| `client_id invalid` | 配置 | 找管理员核对 Client ID |

---

## 逐条说明

### `401 invalid_grant`

**原因**：Token 已失效，且用于刷新的 refresh token 也已不存在。常见于长期未使用，或在其他环境重新授权过（旧 refresh token 会被作废）。

**处理**：重新授权，**不要反复 refresh**。

```bash
wps365-cli auth login --device
```

> 这是本篇最重要的一条经验：`401` 不是「坏了」，是「凭证彻底过期了」。修复不存在，只能重走授权。

---

### `refresh token not found`

与上一条同源，处理方式相同。

---

### `403` 但提示「企业套餐权益不足」——这是最常见的真凶

报错长这样：

```
api request failed with status 403: {"code":403000001,"message":"kso: PermissionDenied err: ErrPrivileges: interface_company_doc"}
hint: 企业套餐权益不足（权益点 interface_company_doc）。请联系企业管理员开通【商业高级版】或【商业旗舰版】；
      这不是 OAuth scope 问题，auth login 或仅在开发者后台开通接口权限无法解决。
```

**这个 403 和个人权限、OAuth scope 都无关。** 是企业的 WPS 套餐版本不包含该接口对应的「权益点」。

CLI 自己会把答案打在 hint 里，**看到「权益点」三个字就直接找企业管理员，不要再折腾授权**。

#### 已实测的权益点对照（`wps365-cli 0.3.5 / 0.3.6`，某企业账号）

| 命令 | 结果 | 缺失权益点 |
|---|---|---|
| `user me` / `user search` | ✅ 可用 | — |
| `dbsheet schema get` / `record-page list` | ✅ 可用 | — |
| `airsheet worksheet list` / `data get` / `data update` | ✅ 可用 | — |
| `airpage get`（仅元信息） | ✅ 可用 | — |
| `airpage block get`（对 `.md`） | ❌ 500 `unsupported office type: md` | — |
| `drive list` / `drive file search` / `file-content get` | ❌ 403 | `interface_company_doc` |
| `drive doclib list` | ❌ 403 | `interface_team_manage` |
| `calendar list` | ❌ 403 | `interface_update_user_schedule` |

**结论：通讯录、多维表、`.xlsx` 在线表格通常可用；云文档、团队文档库、日历三组各自挂着一个权益点，普遍受限。文档类对象（`.md` / `.docx`）没有绕过路径，表格类对象照常读写。**

#### 别把「一组红」当成「全废」

同一台机器、同一条有效 token、同一分钟内，`dbsheet` 可以正常返回数据，同时 `drive` 全组 403。这两件事并不矛盾：**权益点按接口组挂，不按账号挂。**

所以看到 403 之后，先确认红的是哪一组：

```bash
wps365-cli dbsheet schema get <任意多维表 file-id> -o json   # 多维表
wps365-cli user me -o table                                  # 通讯录
wps365-cli drive file search --keyword "test" --page-size 5  # 云盘
```

- 只有第三组红 → **套餐侧问题**，表格类工作照常可以干，文件类走替代通道或等续费；
- 三组全红 → 回到认证层排查（见 [02 授权](02-auth.md)）；
- 第一组也红 → 先看它的报错原文，可能不是权益点，而是文件 ID 或文档权限。

#### 套餐在期与到期，同一条命令的两种结果

| 阶段 | `drive file` 的 rename / batch-copy | `dbsheet` 读写 |
|---|---|---|
| 套餐有效期内 | ✅ 成功执行 | ✅ |
| 套餐到期后 | ❌ 403 `interface_company_doc` | ✅ 不受影响 |

这组对比的价值在于：**期间没有改动任何授权配置、没有换机器、没有换账号。** 如果「用不了」是配置问题，不会只随套餐到期而出现、且只影响云盘这一组。

### 已持「高级版」却仍报 403 时，按这个顺序查

这是很容易误判的一种情况：企业确实买了高级版套餐，但接口依然返回权益不足。可能原因不止「套餐等级不够」，逐条排除：

| # | 检查项 | 怎么查 | 为什么 |
|---|---|---|---|
| 1 | **套餐产品名称是否对得上** | 让管理员核对合同 / 后台显示的套餐全名 | 报错点名的「商业高级版 / 商业旗舰版」可能与俗称的「高级版」不是同一产品线 |
| 2 | **权益点是否已开通** | 管理员在开放平台后台查看该权益点状态 | 套餐包含 ≠ 权益点已开通，部分权益点需单独启用 |
| 3 | **授权账号所属企业与持套餐企业是否同一家** | `wps365-cli user me -o table` 看 `company_id` | 一人多企业时最容易串，授权的是 A 公司账号却在用 B 公司的套餐 |
| 4 | **CLI 绑定的应用是否属于同一企业** | `wps365-cli auth status` 看 app 与 client_id | 应用绑定错企业，接口会按绑定方的权益判定 |
| 5 | **是否被误判为 scope 问题** | 看 `granted_scopes` 是否包含所需项 | scope 齐全仍 403，就不要再往 scope 上查 |

> **判断口径：只要报错里出现 `权益点 xxx` 字样，就说明是套餐/权益侧的问题，不是账号和共享的问题。** 剩下的工作交给企业管理员，个人层面没有可操作空间。

---

### `400000003 Command not found`——多半是用错了命令组

拿 `.xlsx` 在线表格去调多维表接口时会得到这个，看着像接口不存在，实际是对象类型和命令组不匹配：

```bash
wps365-cli dbsheet schema get <xlsx 的 file-id>      # ❌ 400000003 Command not found
wps365-cli airsheet worksheet list <xlsx 的 file-id> # ✅
```

判断依据是先看文件后缀：`.xlsx` → `airsheet`；多维表 → `dbsheet`。

---

### `500 unsupported office type: md`

用 `airpage block` 系列操作非 OTL 文档时报这个：

```
{"code":500000004,"msg":"unsupported office type: md"}
```

含义是该文件类型不被 airpage 的块结构接口接受。**注意 `airpage get` 对同一文件是成功的**——它走的是通用文件元信息，不能说明内容接口可用。

`.md` 属于云盘文件，正文读写只能走 `drive`（受权益点限制）；`.xlsx` 请改用 `airsheet`。

---

### `code: 0`，但内容写到了 A1

`airsheet data update` 返回 `{"code":0}`，读回却发现内容出现在 A1 而不是目标单元格，说明 body 里用了 `row` / `col`。

`--help` 的示例本身是错的：

```
[{"row":0,"col":0,"op_type":"cell_operation_type_formula","formula":"hello"}]   ← 服务端不认，按 0,0 处理
```

服务端只认 `row_from` / `row_to` / `col_from` / `col_to`：

```
[{"op_type":"cell_operation_type_formula","row_from":29,"row_to":29,"col_from":0,"col_to":0,"formula":"..."}]
```

两条必守：字段用 `*_from` / `*_to`；**写完立刻 `data get` 读回校验，`code: 0` 不能证明位置正确。**

---

### `400 invalid op_type`

`--range-data-body` 里的 `op_type` 只有四个合法取值：

```
cell_operation_type_formula    ← 写文本/公式都走这个
cell_operation_type_picture
cell_operation_type_format
cell_operation_type_merge
```

写 `"formula"`、`"value"` 之类都会被服务端打回 `{"code":400000002,"msg":"invalid op_type"}`。字段名看着像随手能猜，实际必须用完整枚举。

正确写法：

```
'[{"op_type":"cell_operation_type_formula","row_from":40,"row_to":40,"col_from":0,"col_to":0,"formula":"内容"}]'
```

---

### `403` + `invalid_scope`

```
{"code":400000003,"message":"kso: PermissionDenied access_token verify err: invalid_scope
 {"desc":"The requested scope is invalid, unknown, or malformed. The request scopes 'kso.drive.readwrite' has not been granted or is not allowed to be requested."}}
```

这**不是**套餐权益点问题，是当前 token 没拿到对应授权范围。两种情况：

1. **硬用 `--token-type app`。** `config init` 生成的 app token 只是空壳，scope 未授予，调表格/云盘都会报这个，`user me` 更直接报 `compatible with operation security` 一类的拒绝。改用 delegated（去掉 `--token-type`，默认就是 delegated）。
2. **登录时没申请该范围。** 例如 `user list` 需要 `kso.contact.read`，设备码登录不带 `--scopes` 时通讯录类接口就没有这个范围。重新授权时显式补：

```bash
wps365-cli auth login --device --scopes kso.contact.read
```

判断口径：报错里有 `权益点 interface_xxx` → 套餐问题；只有 `invalid_scope` + scope 名 → 授权范围问题。两者处理方式完全不同。

---

### `403` 但没有「权益点」提示

这才是真正的文档权限问题。

**处理**：让文档所有者或管理员把该文档**单独共享给这个账号**（注意是共享给「授权时用的那个账号」）。

---

### `404` / `not found`

**这条要特别小心：404 有时不是「文档不存在」，而是无权限时的伪装。**

部分系统为了不让外部探测「某个文档是否存在」，在无权限时统一返回 not found。

**排查顺序**：

1. 确认链接本身正确（见 [05 链接类型](05-links.md)）；
2. 确认文档确实存在；
3. 让管理员共享后重试 —— 如果共享之后 404 消失，说明之前是权限问题。

---

### 列表为空

**原因**：认证通过了，但这个账号没有任何文档权限。

**排查顺序**：

1. 共享对象是否是「授权时用的那个账号」（不是同名同姓的另一个人）；
2. 共享范围是否包含该账号（而不是只共享给某个群）；
3. 账号与文档是否属于同一组织；
4. 测的是不是一份真实有权限的文档。

---

### `client_id invalid`

**原因**：Client ID 填错，或对应应用已被停用。

**处理**：找管理员核对；不要自己新建应用替代。

---

### `command not found`

**原因**：未安装，或 `~/.local/bin` 不在 `PATH`。

```bash
echo $PATH | tr ':' '\n' | grep -i local
```

不在则：

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

---

## 一个通用排查顺序

遇到任何异常，按这个顺序走，不要跳步：

```
1. which wps365-cli         → 装了吗
2. auth status              → 登了吗、是谁、过期没
3. --help                   → 命令名对不对
4. 只读操作测一份已知文档    → 权限有吗
5. 报错原文                 → 对照本文分类
```

**最常犯的错是跳过第 2 步直接怀疑命令写错了。** 实际上大部分「命令没反应」都是 Token 已经过期。

---

## TBD / 待补充

- [ ] 其他版本可能出现的报错码与文案
- [ ] 网络层错误（超时、TLS、代理）的区分方法
- [ ] 并发调用时的限流表现
- [ ] `airsheet` 写入其他类型单元格（日期、数字格式、合并）时的返回差异
- [ ] `airsheet` 写冲突（他人同时编辑）时的报错文案
