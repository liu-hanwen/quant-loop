# 量化研究循环

[English](README.md)

基于 [Ralph 模式](https://ghuntley.com/ralph/) 的自主 AI 量化策略研究循环，从软件开发场景改编为量化研究场景。

每次迭代生成一个全新的 AI 实例，读取当前研究状态、自主决策下一步、执行、验证、提交。循环持续运行直到时间截止，不断改进策略。

## 前置条件

- 以下工具任选其一：[Kiro CLI](https://kiro.dev)、[Claude Code](https://docs.anthropic.com/en/docs/claude-code)、[Amp CLI](https://ampcode.com)、[GitHub Copilot CLI](https://githubnext.com/projects/copilot-cli)、[OpenCode](https://opencode.ai)
- 已安装 `jq`
- Python 3.8+
- 一个 git 仓库作为研究项目

## 快速开始

### 1. 创建假设

使用 hypothesis skill 生成策略研究计划：

```
Load the hypothesis skill and create a hypothesis for [你的策略想法]
```

### 2. 转换为 research.json

```
Load the research skill and convert tasks/hypothesis-[name].md to research.json
```

### 3. 运行循环

```bash
# 运行 4 小时（默认工具：kiro）
./quant-loop.sh --duration 4h

# 指定工具，指向独立的项目目录
./quant-loop.sh --tool claude --duration 4h --project ~/research/btc-ma

# 运行到指定时间
./quant-loop.sh --tool amp --deadline "2026-03-29T10:00:00"

# 快速测试（30 分钟，最多 3 轮）
./quant-loop.sh --duration 30m --max-iterations 3
```

### 4. 运行中投喂提示

在项目的 `hints/` 目录下创建 `.md` 文件，下一轮迭代会自动读取并消化：

```bash
echo "试试 ATR 突破，回看周期 20" > hints/try-atr-breakout.md
```

处理过的提示会自动重命名为 `consumed-*.md`。

### 5. 查看结果

```bash
# 生成 HTML 报告
python3 generate_report.py

# 查看研究状态
cat research.json | jq '{phase: .currentPhase, iteration: .iteration, best: .bestMetrics}'
```

## 运行原理

```
┌──────────────────────────────────────────────────────┐
│  quant-loop.sh（时间驱动外层循环）                      │
│                                                      │
│  while 当前时间 < 截止时间:                             │
│    ┌─ 检查 hints/ 是否有待处理的 .md 文件               │
│    │                                                 │
│    ├─ 生成全新 AI 实例 ──────────────────┐            │
│    │    1. 读取 research.json + progress.txt          │
│    │    2. 优先读取 Anti-Patterns                     │
│    │    3. 消化待处理的 hints                          │
│    │    4. 自主决定下一步                              │
│    │    5. 执行（写代码/回测）                          │
│    │    6. 运行 validate.py                           │
│    │    7. 提交或记录失败                              │
│    │    8. 更新状态文件                                │
│    │  ─────────────────────────────────────           │
│    │                                                 │
│    ├─ 失败/超时：回滚到上一个好的 commit                 │
│    │                                                 │
│    └─ 每 N 轮：生成压缩 agent                         │
│         → 压缩 progress.txt                          │
│         → 清理废弃脚本                                │
│                                                      │
│  生成最终 HTML 报告                                    │
└──────────────────────────────────────────────────────┘
```

## 参数选项

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `--tool TOOL` | `kiro` | AI 工具：`kiro`、`claude`、`amp`、`copilot`、`opencode` |
| `--project DIR` | 当前目录 | 研究项目目录 |
| `--duration DURATION` | — | 运行时长（如 `4h`、`30m`、`2h30m`） |
| `--deadline DATETIME` | — | 截止时间（ISO 8601） |
| `--max-iterations N` | `9999` | 最大迭代次数 |
| `--cooldown N` | `5` | 迭代间隔秒数 |
| `--iter-timeout N` | `1800` | 单次迭代最大秒数 |
| `--compact-every N` | `10` | 记忆压缩间隔（0 = 禁用） |

## 关键文件

| 文件 | 用途 |
|------|------|
| `quant-loop.sh` | 时间驱动的 bash 循环 |
| `prompt.md` | Agent 提示词模板 |
| `compact.md` | 记忆压缩提示词 |
| `research.json` | 研究状态（假设、目标、阶段、指标） |
| `progress.txt` | Agent 记忆（模式、反模式、指标历史） |
| `validate.py` | 验证：检查改进 + 防过拟合 |
| `generate_report.py` | HTML 报告生成器 |
| `skills/hypothesis/` | Skill：创建策略假设 |
| `skills/research/` | Skill：假设 → research.json |

## 研究阶段

1. **signal_exploration** — 设计和测试交易信号
2. **backtest_validation** — 向量化回测验证
3. **parameter_optimization** — 参数空间搜索
4. **robustness_check** — 样本外测试、Walk-forward、参数扰动
5. **live_readiness** — 滑点、手续费、执行可行性

Agent 根据结果自主推进或回退阶段。

## 核心概念

### 框架 ↔ 项目分离

循环框架（`quant-loop.sh`、`prompt.md`、`compact.md`、skills）放在一个目录，研究项目放在另一个目录。用 `--project` 指向任意项目：

```bash
./quant-loop.sh --tool kiro --duration 4h --project ~/research/my-strategy
```

项目目录包含：`research.json`、`progress.txt`、`hints/`、策略代码和数据。

### 时间驱动，非任务驱动

循环运行到截止时间才停。量化研究永远可以继续优化——循环持续探索、优化、验证。

### Agent 自主决策

每次迭代，Agent 读取当前状态后自主决定：
- 推进到下一个研究阶段
- 回退修复后续阶段发现的问题
- 分支探索替代信号方向
- 放弃死胡同方向（记录为反模式）
- Python 太慢时用 Rust 加速

### Hints — 运行中引导 Agent

循环运行期间，往项目的 `hints/` 目录丢 `.md` 文件。下一轮迭代会读取、消化为研究指导，然后重命名为 `consumed-*.md`。

### 记忆压缩

每 N 轮迭代（默认 10），循环生成专用的压缩 agent：
- 将迭代日志中的洞察提升到持久化的 Patterns / Anti-Patterns 区
- 用摘要替换旧的迭代日志（保留最近 5 条）
- 删除已放弃方向关联的脚本（可通过 git 恢复）

防止 `progress.txt` 无限增长。

### 反模式记忆

失败方向记录在 `progress.txt` 的 `## Anti-Patterns` 区。每次迭代优先读取，避免重复踩坑。

### 验证门控

`validate.py` 每次迭代检查：
- 代码无报错
- 目标指标相比历史最优有改进
- 无过拟合（训练/测试指标偏离检查）

只有通过验证的改进才会被提交。失败的迭代会回滚，教训记录在 `progress.txt` 中。

## 参考

- [Geoffrey Huntley 的 Ralph 模式](https://ghuntley.com/ralph/)
- [Kiro CLI](https://kiro.dev)
- [Amp 文档](https://ampcode.com/manual)
- [Claude Code 文档](https://docs.anthropic.com/en/docs/claude-code)
