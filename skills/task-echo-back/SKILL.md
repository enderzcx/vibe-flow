---
name: task-echo-back
description: Pre-action 5-field echo-back for non-trivial tasks. Use to prevent Wrong Approach + Misunderstood friction by aligning intent before any code is written. Triggers - non-trivial task start, 任务开始, 多文件改动, 跨模块, 涉及 prod, 涉及多人, before any substantial change.
---

# /task-echo-back — 5 字段开工前对齐

## 何时触发

非 trivial 任务开工前必须输出。判定标准（任一命中即非 trivial）：

- > 5 行实质改动
- 跨文件 / 跨模块改动
- 涉及 prod（任何环境读写都算）
- 涉及多人协作上下文
- 涉及外部 API / 第三方服务
- 用户表达模糊（"修一下" / "看看" / "处理下"）

## 5 字段格式

```
目标:    <这次到底要什么——一句话讲清>
非目标:  <哪些显式不做——避免 scope creep>
环境:    <local / dev / prod / 多个环境>
成功信号: <跑什么命令看什么数字 / 截图 / log——必须可执行>
证据来源: <主要依据哪个文件 / URL / 之前哪个对话>
```

## 后续

1. 输出后**等用户对齐确认**：
   - 用户说 "continue" / "对" / "OK" / "做吧" → 继续
   - 用户改某字段 → 重 echo 改后版本 → 再确认
   - 用户跳过对齐直接说"做" → 视为已对齐
2. 执行中如发现非目标边界外的事 → 暂停，问"这超出原 echo 范围，要扩还是不做？"

## 不需要 echo 的情况

- 单文件 typo / lint 修复
- 单行 import 添加
- 已经在前一个 echo 范围内的延续动作
- 用户明确说"不需要 echo / 直接做 / 快速做"
- 用户给的指令本身就含 5 字段（"目标 X，环境 dev，看 Y 命令输出"）

## 例子

**用户**: "修下 X 模块的 Y bug"

**Claude echo**:
```
目标:    定位 + 修复 prod 上 X 模块某 webhook 不到达 backend 的问题
非目标:  不重写整体架构；不动其他分支已 ship 代码
环境:    prod read 诊断 + 必要时 prod write
成功信号: 查相关日志表有新 row + 状态机转 active
证据来源: 项目 README 相关章节 + 当前 prod 日志 / DB 状态
```

等用户 "对" 才动手。

## 模板出处

完整版：你自己的 engineering-playbook 任务输入模板章节。
本 skill 是简化 + skill 化版。
