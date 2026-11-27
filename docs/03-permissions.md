# 03 · 权限分层与自检（本仓库最核心的一篇）

> 能登录 ≠ 有权限。这篇的作用是：在读写数据之前，用**只读操作**确认账号到底能干什么。
> 本文命令在 `wps365-cli 0.3.5 / 0.3.6` 实测确认。

---

## 为什么权限是分层的

「用不了」通常有三种完全不同的原因，但表现很相似：

```
第 1 层  认证  —— 有没有登录成功
   ↓
第 2 层  身份  —— 登的是不是对的人、对的组织
   ↓
第 3 层  数据  —— 能不能真的碰到那份文档
```

**最常见的误判：把第 3 层的问题当成第 1 层来修。** 反复授权几十次，真正原因是文档没共享给他。

---

## 第 1 层：认证

```bash
wps365-cli auth status
```

| 结果 | 判定 | 处理 |
|---|---|---|
| `delegated.status` 不是 `expired`，`remaining_seconds > 0` | ✅ 通过 | 进第 2 层 |
| `client_id_configured: false` | ❌ 未配置 | 执行 `auth setup` |
| `status: expired` / `remaining_seconds: 0` | ❌ 已过期 | `auth login --device` |
| 报 `401 invalid_grant` | ❌ 凭证断链 | 重新授权，**不要反复 refresh** |

---

## 第 2 层：身份

```bash
wps365-cli user me
```

确认两件事：

1. **账号是不是目标账号**——多人共用机器时最容易错；
2. **企业 / 组织归属是否正确**（该命令会返回用户与组织信息）。

| 现象 | 判定 | 处理 |
|---|---|---|
| 返回的账号不是你 | ❌ 不通过 | `auth logout` 后用正确账号重新授权 |
| 组织为空或与目标团队不一致 | ❌ 不通过 | 确认账号是否已加入对应企业 |
| 账号对、组织对 | ✅ 通过 | 进第 3 层 |

---

## 第 3 层：数据（唯一能证明权限够用的一步）

**用只读命令测试，不要拿写入动作试权限。**

### 测试前先排掉一类「假权限问题」

很多同事在这里卡住，但真正原因不在账号，在**企业套餐**：

```bash
wps365-cli drive file search --keyword "test" --page-size 5
```

如果返回的不是空结果，而是这样的报错：

```
403 kso: PermissionDenied err: ErrPrivileges: interface_company_doc
hint: 企业套餐权益不足 …… 这不是 OAuth scope 问题
```

**那就不是权限问题，是套餐 / 权益点问题。** 授权、scope、共享都救不了，需要企业管理员核对该权益点是否已开通。详见 [04 排错](04-troubleshooting.md)。

判断口径很简单：

| 返回 | 性质 | 该找谁 |
|---|---|---|
| 有结果 / 空结果 | 权限问题 | 找管理员共享 |
| 403 + 「权益点」字样 | **套餐 / 权益点问题** | 找企业管理员核对 |
| 403 无权益点提示 | 文档权限问题 | 找文档所有者共享 |

> 注意：**企业已经持有「高级版」也不代表一定可用**。报错点名的套餐类型与俗称的套餐名未必一致，权益点也可能未单独开通。以报错里的 `权益点 xxx` 为准。

### 最快的零知识测试：搜文件

不用知道任何 ID，直接搜：

```bash
wps365-cli drive file search --keyword "test" --page-size 5
```

能返回结果 = 认证与数据权限都通了。返回空 = 认证通了但这账号名下确实没有任何文件权限。

### 再看能访问哪些盘和文档库

```bash
wps365-cli drive list          # 盘列表
wps365-cli drive doclib list   # 团队文档库列表
```

### 读一份具体文件

```bash
wps365-cli drive file list                 # 列子文件，拿 file-id
wps365-cli drive file-content <file-id>    # 读正文
```

| 结果 | 判定 | 处理 |
|---|---|---|
| 能返回搜索结果 / 盘列表 / 文档内容 | ✅ **权限就绪** | 开始使用 |
| 列表为空 | ⚠️ 认证通了，但零文档权限 | 见下方「空列表」 |
| `403` / 无权限 | ❌ 无该文档权限 | 让管理员共享给此账号 |
| `404` / not found | ⚠️ **不要直接当成不存在** | 见 [04 排错](04-troubleshooting.md) |

### 让输出更适合肉眼核对

```bash
wps365-cli drive file search --keyword "合同" -o table
```

`-o` 支持 `json` / `yaml` / `table` / `tsv` / `ndjson` / `csv`。排查时用 `table` 最省事。

### 空列表的四步排查

1. 共享对象是「**授权时用的那个账号**」，不是同名同姓的另一个人；
2. 共享范围包含该账号，而不是只共享给某个群或部门；
3. 账号与文档属于同一组织 —— 跨组织共享在部分场景下不可见；
4. 测的是真实有权限的文档，不是随手指定的路径。

---

## 数据层内部还要再分：接口 × 权益点

前面把「第 3 层 = 数据」当成一道门，这不完全准确。**第 3 层里其实是几扇门，每扇门挂一个「企业套餐权益点」，开通状态各不相同。**

这是排查时最容易走偏的地方：`drive list` 报 403，就以为整条 CLI 都废了，于是去重装、去重新授权、去查 scope——全都无效，因为坏的只是这一扇门。

### 对照表

| 对象类型 | 命令组 | 代表命令 | 所需权益点 | 权益点在套餐内时 | 套餐不含该点时 |
|---|---|---|---|---|---|
| 多维表 | `dbsheet` | `schema get`、`record-page list`、`record update` | 不受本组权益点限制 | ✅ | ✅ 仍可用 |
| `.xlsx` 在线表格 | `airsheet` | `worksheet list`、`data get`、`data update`、`data delete` | 不受本组权益点限制 | ✅ | ✅ 读 + 写 + 删 |
| 通讯录 | `user` | `user me`、`user search` | — | ✅ | ✅ 仍可用 |
| 智能文档（OTL） | `airpage` | `get`、`block get/create/update` | 未验证 | ✅ 元信息 | ⚠️ 非 OTL 类型被拒 |
| 云文档 / 云盘 | `drive` | `list`、`file search`、`file get`、`file-content`、`link open/close` | `interface_company_doc` | ✅ | ❌ 403 |
| 团队文档库 | `drive doclib` | `doclib list` | `interface_team_manage` | ✅ | ❌ 403 |
| 日历 | `calendar` | `calendar list` | `interface_update_user_schedule` | ✅ | ❌ 403 |

> **表格能读写，文档不能。** 多维表和 `.xlsx` 走独立的表格接口，不消耗 `interface_company_doc`；`.md` / `.docx` 这类文档对象的正文接口在 `drive` 里，权益点一断就整体不可用。
>
> `airpage` 的元信息接口（`airpage get`）对任意云文档都能返回标题、大小、版本；但块操作只接受 OTL 智能文档，对 `.md` / `.xlsx` 会返回 `500 unsupported office type: xxx`。`.xlsx` 请改用 `airsheet`。

### 对象类型 → 命令组速查

| 对象 | 用哪组 | 用错会怎样 |
|---|---|---|
| `.xlsx` 在线表格 | `airsheet` | 用 `dbsheet` → `400000003 Command not found` |
| 多维表 | `dbsheet` | 用 `airsheet` → 取不到表结构 |
| 智能文档（OTL） | `airpage block` | 对 `.md` / `.xlsx` → `500 unsupported office type: xxx` |
| `.md` / `.docx` 等云盘文件 | `drive` | 受 `interface_company_doc` 限制，403 |

### 用 airsheet 写单元格时的两条必守规则

**1. body 字段只能用 `row_from` / `row_to` / `col_from` / `col_to`。**

`airsheet data update --help` 的示例给的是 `row` / `col`，这是错的：

```
[{"row":0,"col":0,"op_type":"cell_operation_type_formula","formula":"hello"}]     ← 示例字段，服务端不认
```

服务端不认这两个字段时**不报错**，直接按 0,0 处理，内容落到 A1。返回体是 `{"code":0}`，看不出任何异常。

正确写法：

```bash
wps365-cli airsheet data update <file-id> <worksheet-id> --range-data-body \
  '[{"op_type":"cell_operation_type_formula","row_from":29,"row_to":29,"col_from":0,"col_to":0,"formula":"要写入的内容"}]'
```

**2. 写完必须读回校验。**

```bash
wps365-cli airsheet data get <file-id> <worksheet-id> \
  --row-from 29 --row-to 29 --col-from 0 --col-to 0 -o json
```

`code: 0` 不能证明写对了位置，只有读回一致才算成功。这条规则来自一次实测：目标单元格是 A30，用了示例字段后内容实际落到 A1，靠读回才发现。

### 这一层为什么比前面几层更容易误判

因为报错文案完全一致。`drive`、`doclib`、`calendar` 三组不通时都返回 `403 PermissionDenied`，只要 `hint` 里出现「权益点」字样，性质就都一样：**套餐侧，个人无解**。

而 `dbsheet`、`airsheet` 在同一时刻可以完全正常。如果只测了其中一个命令就下结论，很容易把「部分接口受限」误判成「整个通道不可用」或「授权没生效」。

### 三秒判定法

```bash
wps365-cli dbsheet schema get <一张多维表的 file-id> -o json        # 门 A-1 多维表
wps365-cli airsheet worksheet list <一张 .xlsx 的 file-id> -o json   # 门 A-2 在线表格
wps365-cli user me -o table                                         # 门 B 通讯录
wps365-cli drive file search --keyword "test" --page-size 5         # 门 C 云盘
```

| A 表格组 | B 通讯录 | C 云盘 | 结论 |
|---|---|---|---|
| ✅ | ✅ | ✅ | 全通，按需使用 |
| ✅ | ✅ | ❌ 403 权益点 | **只有云盘侧受限**：表格任务照做，文档任务改走本机同步目录或等续费 |
| ❌ | ✅ | ❌ | 先看 A 的报错原文：`Command not found` 是命令组用错，`unsupported office type` 是类型不支持，都不是权益点 |
| ❌ | ❌ | ❌ | 回到第 1 层，先解决认证 |

> 门 A 选哪一个取决于你要碰的对象：多维表用 `dbsheet`，`.xlsx` 用 `airsheet`。两组都不在 `interface_company_doc` 上，正常情况下都应该是绿的。

### 顺带一个推论：`drive` 不通会把链接功能一并带走

`drive link open/close`、`drive file-path`、`drive download` 都依赖同一组接口。只要 `interface_company_doc` 没开，这些命令全部不可用——**也意味着它们的参数取值（`--role-id`、`--scope`）在受限环境下永远测不出来**。别把它们当成「过几天就能补的待办」，这是环境前置条件，不是遗漏。

---

## 用 granted_scopes 核对权限范围

```bash
wps365-cli auth status --jq '.delegated.granted_scopes'
```

（`--jq` 是 CLI 内置的过滤器，不必额外装 jq。）

| scope | 能做什么 |
|---|---|
| `kso.drive.readwrite` | 云文档读写 |
| `kso.file.read` | 文件读取 |
| `kso.file_permission.read` | 文件权限信息读取 |
| `kso.user_base.read` | 用户基础信息读取 |

**判断方法：** 缺少你需要的 scope，不是权限没开，而是**授权时没申请这个范围**，重新授权时补上即可。

---

## 角色能力对照

| 能力 | 管理员 | 使用者 |
|---|---|---|
| `config init --new` 创建新应用 | ✅ | ❌ |
| `config init --app-id` 绑定已有应用 | ✅ | ✅ **（这是普通成员的正确入口）** |
| 拿到 client_id / client_secret | ✅ | 由管理员分发 |
| `auth setup` 配置凭据 | ✅ | ✅ |
| `auth login --device` 授权自己 | ✅ | ✅ |
| 为他人共享文档 | ✅ | 视权限而定 |
| 访问开放平台后台页面 | ✅ | ❌ |

### 普通成员的正确路径（不需要管理员权限）

```bash
# 管理员把 app-id 发给成员后，成员直接绑定已有应用，无需进后台
wps365-cli config init --app-id <管理员给的 app-id>
```

这条命令是关键：**成员不需要「创建应用」的权限，只需要「绑定已创建应用」**。之前认为「必须找管理员」是对的，但管理员要提供的不是账号，而是 `app-id`（或 `client_id` + `client_secret`）。

---

## 三条必须记住的规律

**1. Client ID 可以共用，权限不会共用。**
同一应用下每人的 Token 各自独立，能看到哪些文档取决于共享关系。所以「授权成功但看不到团队文档」是正常的权限结果，不是配置错误。

**2. 认证过了还报错，一律先怀疑共享。**
第 2 层通过后仍失败，问题几乎都在「这份文档没共享给这个账号」。

**3. 测权限只用只读命令。**
用写操作测，一旦权限其实是有的，就把测试数据写进了真实表。

---

## 验收清单

- [ ] `auth status` 里 `client_id_configured: true`
- [ ] `delegated.status` 正常、`remaining_seconds > 0`
- [ ] `user me` 返回的是正确账号与组织
- [ ] `drive list` 或 `drive doclib` 能返回结果
- [ ] 用 `drive file-content` 成功读到一份测试文档
- [ ] `granted_scopes` 覆盖了你要用的能力
- [ ] 能区分 `401` 与 `403/404/空列表`
- [ ] 能区分「整条 CLI 不可用」与「只有云盘组不可用」——`dbsheet` / `airsheet` / `user` / `drive` 各测一次，而不是只测一组就下结论
- [ ] 能按对象类型选对命令组：`.xlsx` → `airsheet`，多维表 → `dbsheet`，`.md`/`.docx` → `drive`
- [ ] 用 `airsheet data update` 写入后，已用 `data get` 读回校验位置与内容

---

## TBD / 待补充

- [ ] 跨组织共用同一应用凭据是否可用（需实测）
- [ ] 只读与可编辑权限在 CLI 层的具体报错文案
- [ ] `drive doclib` 在多组织场景下的返回差异
- [ ] 多维表为何不受这组权益点限制：是挂在另一个始终开通的权益点，还是根本不校验权益点（需管理员后台核对）
- [x] `airsheet`（`.xlsx`）是否受同一组权益点限制：**已实测不受**，`worksheet list` / `data get` / `data update` / `data delete` 均可用
- [ ] `airpage` 对真正 OTL 智能文档的写能力（未验证；现有样本都是 `.md`，会被类型检查直接拒绝）
- [ ] `airsheet` 其余命令：`row` 追加、`data find`、`worksheet create`
- [ ] `airsheet` 是否所有企业都开放（本环境可用不代表其他企业同样可写）
