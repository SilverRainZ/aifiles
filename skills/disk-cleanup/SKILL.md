---
name: disk-cleanup
description: 磁盘空间告急时,调研并安全腾出空间。由多个独立 pass(nushell 脚本)组成:overview/docker/cache/worktree/workspace,每个 pass 先 scan 汇报可清理量,再对勾选项执行 clean。适用于「磁盘满了」「腾空间」「disk full」「no space left」「清理磁盘」。删除前逐类让用户多选确认,绝不自动删。
disable-model-invocation: true
---

# 磁盘清理

先诊断,再**逐类征得确认**后删除。核心原则:**能重建的先删(缓存/build cache),代码类只删已进远端的**。

## Pass 清单

每个 pass 是一个独立脚本,统一用法 `<pass> [scan|clean <id...>]`:

| pass | 内容 | 可清理性 |
|---|---|---|
| `passes/00-overview.nu` | df + home 顶层大盘 | 只报不删 |
| `passes/10-docker.nu` | build cache / 非 latest 镜像 / 孤儿 volume | 通常最大头 |
| `passes/20-cache.nu` | ~/.cache 冷目录(uv/pip 特判) | 安全 |
| `passes/25-agents-cache.nu` | ~/.cache/agents 任务缓存(≥21天标🟢冷,≤2天标🔴活跃) | 冷的可删 |
| `passes/30-worktree.nu` | ~/git worktree(gh 查真实 PR merge + push 状态) | 已 push 且已 merge/够冷 |
| `passes/40-workspace.nu` | ~/workspace 老项目(用户数据) | 只列出让用户判断 |

scan 输出统一表格:`id | size | cold | safety | detail`。`id` 是 clean 的唯一凭证。

## 流程

1. **按场景选 pass**(磁盘整体告急就全跑;用户点名 docker/worktree 就只跑对应 pass),分别执行 `scan`。scan 只读,永不删东西。
2. **汇总候选,用 AskUserQuestion 逐类多选确认**(`multiSelect: true`)。一个 pass 一道题,选项是该 pass 的具体 id(带大小)。候选超过 4 个就挑最大/最安全的先问,分多轮。
3. 把勾选的 id 传给对应 pass 的 `clean`,如:
   ```bash
   ~/.agents/skills/disk-cleanup/passes/10-docker.nu clean build-cache image:foo/bar:oldtag
   ```
4. 全部删完 `df -h /` 对比报告回收量。可用空间若没同步增长,是有别的进程在同时写盘,说明一下,别以为删除失败。

## 各类要点

- **docker**:`build-cache` 是纯缓存,首选;`image:<repo:tag>` 只列旧 tag —— `:latest` 永不列,无 latest 的仓库保护其最新 tag;`dangling-images` 清无 tag 悬空镜像;`volume:<name>` 可能是真数据,逐个确认。
- **cache**:uv 的 clean 走 `uv cache prune`(仅清无 venv 引用的存档,现有 venv 不受影响);pip 走 `pip cache purge`(全清,重建需重下载);其余 `rm -rf`。
- **worktree**:merge 状态必须用 `gh pr list --state merged` 查真实 PR(squash merge 时本地 ancestor 判断会漏报),脚本已做。clean 只接 🟢 的 id;🟡(未 push)会被脚本硬拒,先 `git push` 再删。
- **workspace**:用户数据,不主动建议删;用户明确勾选后才传 clean。

## 硬边界(脚本内强制,不依赖 agent 自觉)

- `~/sync/*` 等同步盘 —— 永不列为候选。
- 未 push 的分支/worktree、主 checkout、detached HEAD —— clean 直接拒绝。
- 同名 worktree(id 冲突)—— clean 拒绝,提示人工处理。
- cache/workspace 的 clean 只接受裸目录名,拒绝任何含 `/`、`..` 的 id。
