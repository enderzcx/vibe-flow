---
name: vibe-default
description: Default vibe coding entry. Use when the user asks to explore / spike / vibe / quickly verify something. Skips Gravity at entry, only checks red-line, runs Vibe Factory v0.1.2 §3.1 flow. Triggers - explore, spike, vibe, 先验证, quick PoC, 快速验证, 试一下, 探索 X, vibe 一下.
---

# /vibe-default — 默认 vibe 走法

走 Vibe Factory v0.1.2 §3.1，无需重读文档。

完整文档：`E:\CC\<YOUR_ORG>\VIBE_FACTORY.md`

## 何时触发

用户说出以下任一触发词：

- `explore X` / `vibe X` / `spike X`
- `quick PoC X` / `先验证 X` / `试一下 X` / `探索 X`
- `快速验证` / `vibe 一下`
- 任何"我先看看能不能做" / "这个能不能跑通" 风格的请求

## 7 步执行

### 1. 红线检查（hard stop 入口）

**Vibe 红线 = G3 Keystone**（canonical 定义见 CLAUDE.md §1.2 G3 Keystone）：资金 / 数据 / 凭据 / 不可逆外部写。

任意命中 → **STOP**，入口转 Production Lane G3 plan-first，**不允许 vibe 内升级**。
全部 OK → 继续。

### 2. 写 MVP Brief（8 字段，落盘）

文件位置：`<repo>/spike/MVP-BRIEF-<short-name>.md`，frontmatter 标 `half_life: 24h`：

```yaml
half_life: 24h
archive_at: <ISO 日期+24h>
```

8 字段：

```
要验证什么:    1-3 个 unknown 假设
不验证什么:    显式排除范围
成功信号:      跑什么命令看什么数字 / 截图 / log（必须可执行）
Demo 入口:     一条命令 / 一个 URL
已知风险:      已知会出问题的点 + 应对
Cost Guardrail:
  - timebox: <hours>
  - budget: <$, API calls, tokens>
  - stop trigger: 任一上限达到 / 跑通 1 次 / 时间到
Signal Check:
  - command: <实际命令>
  - expected signal: <期望看到什么>
  - sample count: <跑几次取均值>
Vibe-only Dependencies:
  - 引入新包标 // vibe-only: <reason>
```

### 3. 起 spike branch

```bash
git checkout -b vibe/<short-name>
# OR
git checkout -b spike/<short-name>
```

vibe/* 和 spike/* 分支会被 codex-review-gate hook 自动豁免。

### 4. 配 cost guardrail

默认上限：

- **timebox**: 4 小时
- **dollar budget**: $2
- **API call budget**: 50 次

任一达到 → 立即 stop + 写 retro。**不允许"快好了"继续烧**。

### 5. 直接进代码

- **不写 plan 文档**（已经有 MVP Brief 替代）
- **不调 /codex:review**
- **不分 G1/G2/G3 入口**
- **不强制契约测试**
- **不要求 staging 验证**

### 6. Promotion Gate 提醒

每 4h 累计 vibe 时间，主动问用户："**该 Drop / Iterate / Promote 了吗？**"

**不强制走 gate**，但强制问。防止 vibe 累积成永久技术债。

### 7. 退出 3 选 1

| 决定 | 含义 | 下一步 |
|---|---|---|
| **Drop** | 不值得继续 | 1 行 retro 沉 nmem，archive spike branch（不删，留作 reference） |
| **Iterate** | 继续探索 | 回 step 5；2 次 iterate 后强制 owner 显式确认继续 |
| **Promote** | 值得上线 | 进 G2 工程化 —— **开新 feature 分支重写**，不直接 merge spike |

## 不做什么

- 不写 plan 文档（用 MVP Brief 替代）
- 不调 `/codex:review`
- 不在 vibe 入口判 Gravity
- 不强制契约测试
- 不强制 staging 验证

## 例子

**用户**: "explore meeting recording shortcut"

**Claude 走法**:
- Step 1: 改本地 + dev mp3 fixture，无红线 ✓
- Step 2: 写 MVP Brief 到 `spike/MVP-BRIEF-recording.md`
- Step 3: `git checkout -b vibe/recording-shortcut`
- Step 4: cost guardrail $1 / 4h / 30 API
- Step 5-6: 写代码 + 跑测试 + 看 dogfood signal
- Step 7: 退出决定 Promote or Drop

**用户**: "改 prod LiveKit egress 配置"

**Claude 走法**:
- Step 1: 红线命中（生产凭据 + 不可逆外部写）→ STOP
- 转 Production Lane G3：plan-first + Codex review

## Promote 后的 graduate 路径

vibe 通过 Promotion Gate 后：

1. 创建新 feature 分支：`feature/<task>` from `main`
2. **不要直接 merge vibe/spike 分支**——它的 commit 历史 / 中间产物有调试痕迹
3. **从 spike 学到的内容重写到 feature 分支**——保留正确逻辑，砍掉脚手架
4. 在 feature 分支按 Gravity 走完整流程（plan + review + 测试 + ship）
5. spike 分支留作 reference，标 archive
