---
name: clean-comments
description: 清理代码里冗余和过长的注释——重述代码的废话、注释掉的死代码、墓碑/变更史注释、空洞 docstring，以及与代码复杂度不相称的长篇 docstring/注释块（跑题、放置理由、开发史轶事）。默认只处理当前分支相对基线分支的改动（即这次干的活），不碰历史代码。适用于「清理注释」「注释太多了」「删掉冗余注释」「clean up comments」「too many comments」，以及提 PR 前想把 AI 写的注释噪音扫一遍的场景。改动只落到工作区，由用户 review，绝不自动 commit。
---

# 清理冗余注释

好注释解释**为什么**，坏注释重复**是什么**。代码本身已经说清楚的事，再用自然语言说一遍，就是双份维护成本——而且这份副本会先腐烂：代码改了注释没改，读者反而被误导。这个 skill 就是把这类副本删掉。

## 1. 确定范围

默认范围是**当前分支相对基线分支的全部改动**（含已提交和未提交），因为那正是这轮新写进去的注释；历史代码里的注释是别人（或过去的你）有意写下的，不在默认范围内。

```bash
# 基线分支：优先远端默认分支，否则 main/master/dev
base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')
base=${base:-$(git rev-parse -q --verify main >/dev/null && echo main || echo master)}
git diff --stat "$(git merge-base HEAD "$base")"
```

几个要判断的情况：

- **当前分支就是基线分支**（如直接在 main 上干活）：退化为只看未提交改动 `git diff HEAD`。
- **用户显式给了文件或目录**：按用户说的来，全文件扫描，不要再自己缩回 diff 范围。
- **范围空**（没有改动）：直接告诉用户没东西可清，不要去扫全仓库自作主张。
- **分支早段已经精简过一轮**：不构成跳过的理由——照样全量扫，上一轮的口径可能比这一轮松。

拿到范围后，用 `git diff -U10 "$(git merge-base HEAD "$base")" -- <files>` 看新增行，再读相应文件的上下文。只判断新增/修改进来的注释——diff 里以 ` `（上下文行）出现的老注释一律不动。

## 2. 判断每条注释

**第一原则：注释的长度要配得上代码的复杂度。** 一个一两行的简单函数（纯取值、纯转发、一个字典推导式这类面条代码）最多配一行 docstring；一段真正的算法或文件格式契约才配得上一段。机械信号：**函数体 ≤3 条语句而 docstring ≥4 行、任何 ≥10 行的 docstring/注释块，一律重写压缩**——保留载重内容，目标 1-3 行（协议/算法文档可到 5-8 行）。"内容都是对的"不构成保留理由：对但冗长本身就是要修的问题。

**删掉这些：**

| 类型 | 例子 |
|---|---|
| 重述代码 | `# increment counter` 配 `counter += 1` |
| 和逻辑完全重复的描述 | `# loop over users and skip inactive ones` 配紧随其后的同名循环 |
| 注释掉的死代码 | 被注释的旧实现、调试用的 print；git 里有历史，留着只是噪音 |
| 墓碑 / 变更史 | `# 原来在 utils.py，现已移走`、`# v2 新增`、`# 改为用 asyncio 重写` |
| 开发史轶事 | `# 第一稿搞错了 X`、`# 两份拷贝曾经漂移过`、`# 先试了正则有性能问题`——教训已经体现在现状里，叙述过程只是日志 |
| 跑题 | 在 `exit_code` 的 docstring 里解释相邻领域的语义（内容结果 vs 调用失败）；每条注释只讲自己这段代码的事，别处的概念链接一下或不提 |
| 放置理由 | `# 放在这个文件而不是那个文件，是因为……`——这是写给 reviewer 的辩护词，merge 后就是噪音 |
| 时效性断言 | `# 今天所有 shipped 版本都如此`、`# 目前没有消费者`——下次变更不会有人回来改这句 |
| 重复的 doctrine | 同一论点在两个函数的注释里各讲一遍（如 A 处讲"为何单点求和"，B 处又用一段 ⚠️ 讲一遍）；留定义处那份 |
| 空洞 docstring | 私有函数 `def get_name` 上写 `"""Get the name."""` |

**顺手修正（不是删除）**：引用了已不存在/已改名符号的注释（`SegmentStage._spans_of` 实际已搬进别的类）、批量重命名留下的词语事故。注释内容本身是本分支写的才动。

**保留这些**（但同样服从长度纪律——保留 ≠ 保留原长，一句话能说完的 why 就压成一句话）：

- 解释 **why** 的：为什么选这个方案、绕过了什么 bug、隐含的业务规则、为什么这段看起来很怪的代码不能"优化"
- 实测数字和踩过的坑——压缩成一句（`# 测过：46-57 帧之间模型开始漏看`），把实验叙事删掉
- 跨仓/跨模块契约、文件格式键的文档——别的代码库或消费者依赖的拼写
- `TODO` / `FIXME` / `XXX`、issue 或 PR 链接、license header、作者声明
- 有语义作用的：`# noqa`、`# type: ignore`、`# pylint: disable`、`# fmt: off`、`//go:build`、`#[allow(...)]`、`# pragma` 等；这些是指令不是注释，删了会改变构建或检查行为。另注意框架副作用：有的框架把字段注释当 help 文本（如 draccus 喂给 argparse，裸 `%` 会炸）
- 用户手写的原有注释（见范围判断：diff 上下文行里的注释）
- 非显然的算法说明、公式出处、协议/格式引用（如 `// RFC 5322 §3.4` 或一段位运算的推导）

**搬家而不是删**：实测数据、定标推导、协议解释这类载重内容，如果压到 1-3 行会丢信息，就搬去模块的 README / docs，代码里留一句加指路（`# sized against the 32k band, see README "What it costs"`）。注释块不是唯一的归宿，文档才是长篇的家。

拿不准某条是"解释 why"还是"重述 what"时，问自己：**把这行注释删掉，下一个读者会不会多花十分钟才搞懂？** 会，就留——但通常留一句就够，不用留一段。

扫描时别只 grep `#` 行：用 ast 把「函数体语句数 vs docstring 行数」失衡的点和 ≥5 行的注释块都列出来，模块 docstring、dataclass 字段注释、CLI flag 注释块都在范围内。

## 3. 落改动

- 只删注释，**不要顺手改代码**。重排、改名、提取函数都属于另一件事——真发现代码问题，删完注释后单独提出来让用户决定。
- 删除整行注释时一并删掉它独占的那一行；行尾注释只删注释部分，别把代码尾巴切掉。
- 删完 docstring 后注意函数体不能为空——Python 里要留 `pass` 或别删那条 docstring。
- 语言的注释语法差异要留意：被 `"""` 包住的不一定是 docstring（可能是普通字符串字面量），JSX 的 `{/* */}`、模板引擎的注释也各有规则。改动前确认一下。

- 提交前证明「只动了注释」：把改前改后的文件都去掉注释和 docstring 后比 token 流，必须完全相同。Python 用下面这段（`tokenize` 丢 COMMENT，`ast` 定位 docstring 行）：

  ```bash
  cat > /tmp/code_tokens.py <<'EOF'
  import ast, io, sys, tokenize
  src = sys.stdin.read(); doc = set()
  for n in ast.walk(ast.parse(src)):
      if isinstance(n, (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
          b = n.body
          if b and isinstance(b[0], ast.Expr) and isinstance(getattr(b[0], "value", None), ast.Constant) \
                  and isinstance(b[0].value.value, str):
              doc.update(range(b[0].lineno, b[0].end_lineno + 1))
  for t in tokenize.generate_tokens(io.StringIO(src).readline):
      if t.type in (tokenize.COMMENT, tokenize.NL, tokenize.NEWLINE, tokenize.INDENT, tokenize.DEDENT): continue
      if t.type == tokenize.STRING and t.start[0] in doc: continue
      print(t.type, t.string)
  EOF
  diff <(git show HEAD:path/to/f.py | python3 /tmp/code_tokens.py) <(python3 /tmp/code_tokens.py < path/to/f.py) && echo code identical
  ```

## 4. 验证并汇报

跑项目对应的 lint 和测试（Python 项目参考 `~/git/sphinxnotes/any/ruff.toml` 的格式约定），确认没有破坏语法或 lint 规则。

然后给用户一个简短汇报：

```
清理了 N 条注释，涉及 M 个文件：
- path/to/a.py:42  删除重述代码的注释
- path/to/b.go:17  删除注释掉的旧实现（13 行）
...

保留但你可能也想删的（不确定）：
- path/to/c.py:88  `# 这里必须先 flush` —— 看起来是 why，但没说原因
```

把删改留在工作区让用户 `git diff` 自己看，**不要 commit**。不确定的那一类单独列出来，让用户拍板比你猜要可靠。

## 5. 整包瘦身：用预算，不靠逐条判断

一个包几十个文件、注释占比动辄 50% 的时候，§2 的逐条判断不收敛：两轮「删明显冗余」之后还有一半文件超标，因为每条单看都"有道理"。这种规模改用**预算**：

- **口径**：每个文件 `(docstring 行 + 整行 # 注释行) / 非空行 ≤ 20%`。行尾注释不计。20% 是实测出来的：算法、契约、CLI 配置都能在这个线下说清楚，超过的一定有能搬走或能删的。
- **豁免按行数不按文件名**：非空行 < 15 的文件（纯 re-export 的 `__init__.py`）天然全是 docstring，不判占比。不要维护一张"哪个文件允许多少"的表——有表就有人往表里加例外。
- **写成 lint，当门禁**：一个 stdlib 脚本（`ast` 取 docstring 跨度，`tokenize` 数注释行）给每个文件出占比，超线即 fail；配 `--report` 全量打印。没有数字的瘦身会在"差不多了"停下。例子：visio-post-processing 的 `tools/comment_lint.py`。
- **lint 顺手抓三类机械问题**：注释里的日期（`20\d\d-\d\d-\d\d`，时效性断言的标志；代码里的 `priced_on` 常量不算）；全大写喊话（`\b[A-Z]{4,}\b`，反引号内的标识符和常见缩写除外）；反引号里的点路径（`` `pkg.mod.sym` ``）必须能 import 解析——改名、搬家之后这是最常见的腐烂处。
- **从占比最高的文件开始**，每个文件一个 commit（`<file> — comments to budget`），每个 commit 用 §3 的 token 比对证明代码没动。review 时一眼能看出哪个 commit 是纯注释。
- **最容易超标的地方**：dataclass 配置类（每个字段一段，而 draccus 这类框架把字段注释当 `--help`，所以每个字段**留一行**，不是零行）；SDK 包的 `__init__` 模块 docstring（容易写成设计文档，搬 README）；VLM/HTTP 客户端里对 `max_tokens`、重试次数的定标叙述（搬 README，留数字）。
- 用户显式要求的整包瘦身可以 commit（按上面的粒度）；默认仍是 §4 的留工作区。
