# Sasha Levin 的 kernel agent skills 笔记

下载位置：`out/sashal-skills/`（来自
`git.kernel.org/pub/scm/linux/kernel/git/sashal/linux.git` 的 `agents` 分支）：

- `commit-message`
- `find-fixes`
- `find-siblings`（含 `references/coccinelle.md`）
- `stable-tag`
- `writing-kunit-tests`

## 对本工作区直接有用的规则

1. **AI 不添加 Signed-off-by**
   - `Documentation/process/coding-assistants.rst` 明确：只有人类能签 DCO；
   - 已把 `liuqin-sm8475` 和 `liuqin-7.4-test` 的本地 commit 里的 AI 添加
     的 SoB 去掉；由提交者 review 后自行 `git commit --amend -s`；
   - cover letter 里不要伪造 SoB，改成说明“AI 协助、提交者负责 review 和签核”。

2. **cover/changelog 要披露工具使用**
   - 用了 AI/生成工具、输入是什么、影响了哪些部分、怎么测试；
   - 已在上游 series 的 cover 里加了一句 AI 协助说明。

3. **Fixes 不能只看当前行**
   - 用 `find-fixes`：确认 bug、沿历史/rename/merge 追到真正引入 commit；
   - stable backport 的 commit 不能当 Fixes；merge 的每个 parent 都要看；
   - 如果 bug 在 Git 历史第一个 commit 就存在，才用 `1da177e4c3f4`，不能默认。

4. **stable 不是“看起来像 fix”就加**
   - 先用 find-fixes 确定引入 commit；
   - 新驱动、新功能、重构、纯优化不进 stable；
   - 所有 stable tag 版本要一致；缺依赖就写 prerequisite 或从第一个包含依赖的
     版本开始。

5. **find-siblings 先找同类缺陷**
   - 把缺陷写成不依赖本地名字的规则；
   - 在修复前的树上搜，用 Coccinelle 或文本搜索；
   - 每个候选分 confirmed/safe/undetermined，查 linux-next；
   - 如果接口本身诱导 bug，报告接口问题，不要只修一个点。

6. **commit message**
   - 只写 diff 和来源支持的事实；bug 要写用户可见影响；
   - 命令式、尽量短，不要 markdown/“Root cause:”/调查故事；
   - 用 `scripts/checkpatch.pl --no-signoff`。

7. **KUnit**
   - 测行为不测函数/实现细节；DAMP；测试里不要复制生产算法；
   - 用非默认值、边界、错误路径；用 KUNIT_EXPECT/ASSERT 的专用宏；
   - 测试要能单独跑、任意顺序跑、不泄漏状态；
   - 新测试文件 SPDX + MODULE_LICENSE，跑 kunit.py/checkpatch。

## 对之前补丁的复审

- wcd v1 的 `Fixes: 59aebbbb0b47` 是“重构搬走 bug 的 commit”，不是真正引入
  commit；真正引入是 `84822215acd1`。如果以后恢复 v2，Fixes 应指向它。
- wcd/ucsi/rtnetlink 都应先做 find-siblings/find-fixes，再决定是否值得发。
- 当前上游 DTS series 没有 Fixes/stable 需求；不要为了“完整”硬加。

## 约束

- 这些 skill 是 GPL-2.0-only，只作本地参考；
- 不自动发送邮件、不 push、不代替提交者签 SoB。
