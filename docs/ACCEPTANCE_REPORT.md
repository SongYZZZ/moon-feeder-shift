# 内部终审交付验收报告（`SongYZZZ/moon-feeder-shift` `v0.1.3`）

本文档严格按照《MoonBit 黑客松项目全生命周期开发、合规审计与最终验收规范》第二十五节与第二十六节编制。所有检查项状态仅使用 `PASS`、`FAIL`、`UNVERIFIED` 或带依据的 `NOT APPLICABLE`，每项结论均附实测证据来源。

---

## 1. 当前参赛规则及来源（状态：`PASS`）

- **核查日期**：2026-12-20（Asia/Shanghai）
- **适用赛期**：2026 MoonBit 线上开源黑客松十二月赛（报名与验收截止：北京时间 2026-12-31 23:59）
- **已核验官方来源（实测 HTTP 200）**：
  1. `https://moonbitlang.github.io/Hackathon2026/`、`https://moonbitlang.github.io/Hackathon2026/events/2026-12/`（2026-12-18 新增十二月赛专题页，仓库提交 `c175f90` / `a596db4`）：明确以 MoonBit 为主要实现语言、公开仓库持续提交、提供可复现 `README`、可运行示例与必要测试、注明参考来源与开源许可证。
  2. 飞书赛事章程 `https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd` 与十二月报名表 `https://bxup9uklfcb.feishu.cn/share/base/form/shrcnWUMlgpbwHaXgzV7HmNhNhg`：季度评选 4×25 分准则（工程深度与实现强度、技术贡献与攻关、生态增量、开发与验证能力）。
  3. `https://moonbitlang.github.io/OSC2026/`、`https://mooncakes.io/`、`https://docs.moonbitlang.com/`：区分暑期主赛历史赛程与当前 12 月月赛，核实当前官方最新发布工具链为 `moon 0.1.20261207` / `moonc v1.0.0-rc2+ca74ebe6d`（`hustcer/setup-moonbit@v1.27`）。详见 [`docs/DECEMBER_RULES.md`](DECEMBER_RULES.md)。

## 2. 项目核心价值与生态查重结果（状态：`PASS`）

- **检索范围与日期**：2026-12-03 初查、2026-12-11 复查、2026-12-20 三轮实时检索 Mooncakes 注册表与 GitHub 代码仓。
- **检索词根**：`feeder`、`changeover`、`openpnp`、`placement`、`pcb`、`smt`、`pick-and-place`、`solver`、`schedule`。
- **近邻逐功能对比**：详细核查 `huahai29/moonplacement@0.3.0`（PCB 贴装 XY 坐标与 Gerber 焊盘比对）、`Mgk789a/moonbit-gerberkit@0.2.4`、`001-Elsa/gerberguard@0.1.0` 及逻辑求解器 `moonbitstack/moonsmt@0.1.2`，确认 MoonBit 生态无其他面向贴片机供料架跨工单加权拆装优化、极小冲突诊断与动作单独立回放的库或工具。详见 [`docs/NOVELTY.md`](NOVELTY.md)。

## 3. 当前 Git Commit SHA 和版本（状态：`PASS`）

- **模块名称**：`SongYZZZ/moon-feeder-shift`
- **当前版本**：`0.1.3`（`moon.mod` 与 `cmd/shift/main.mbt` `VERSION` 一致）
- **公开分支与提交历史**：默认分支 `main`，保留连续真实的开发、测试、修复与文档提交（≥ 22 次有效提交，`0.1.3` 发布提交与对应远程 CI Run 见 GitHub `commits/main`）。
- **有效代码规模**：共 **22 个 `.mbt` 文件**，**1,747 行**有效非空非注释 MoonBit 代码（核心库 10 文件 `1,036` 行、测试 10 文件 `512` 行、CLI `185` 行、示例 `14` 行；总行数 `2,024` 行）。

## 4. 标准符合性检查结果（状态：`PASS`）

- **适用规范与模型**：JSON 数据交换遵循 **IETF RFC 8259 (2017-12)**；供料架几何、加权拆装规划、极小冲突诊断与状态机回放遵循项目公开形式化规约 [`docs/MODEL.md`](MODEL.md)；外部真实板件贴装输入遵循 **OpenPnP `board.xml`** 数据结构。
- **逐条款验证**：全部适用条款均已建立 8 列符合性矩阵并实测验证通过，无未实现的必需模型或接口条款。详见 [`docs/CONFORMANCE.md`](CONFORMANCE.md)。

## 5. 核心功能完成情况（状态：`PASS`）

- 10 项核心需求（`REQ-01` 至 `REQ-10`）全部由纯 MoonBit 原生实现并完成跨后端与外部对照验证，核心链路无 `TODO`、占位返回值或硬编码样例答案。9 列需求追踪矩阵详见 [`docs/REQUIREMENTS_TRACEABILITY.md`](REQUIREMENTS_TRACEABILITY.md)。

## 6. 工具链和依赖版本（状态：`PASS`）

- **操作系统及架构**：Windows 11 x86_64（本地验收环境，Node.js 24 / Python 3.13）+ Ubuntu 24.04 x86_64（GitHub Actions CI 环境）
- **MoonBit 工具链**：`moon 0.1.20261207 (454d7df 2026-12-07)` / `moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)` / `moonrun 0.1.20261207`（与 `hustcer/setup-moonbit@v1.27` 一致；同时向下兼容 `1.0.0-rc1+3c0520448`）
- **依赖版本**：核心库 `@shift` 仅依赖标准库 `moonbitlang/core`（`core/json`、`core/debug`），可在全部四后端独立编译运行；仅 Native CLI 子包 `cmd/shift` 使用官方公开包 `moonbitlang/async@0.21.2` 与 `moonbitlang/x@0.5.1` 处理文件读写与进程退出码。

## 7. 构建目标及构建结果（状态：`PASS`）

| 构建目标 | 静态检查 (`--deny-warn`) | Debug 构建 (`--debug`) | Release 构建 (`--release`) | API 示例运行 | 状态 |
| --- | --- | --- | --- | --- | --- |
| `native` | 0 警告、0 错误 | 成功（`shift.exe`、`api_plan.exe`） | 成功（`_build/native/release/build/cmd/shift/shift.exe`） | 输出 `schema=1 jobs=2 optimal_cost=6 replay=ok` | `PASS` |
| `js` | 0 警告、0 错误 | 成功（`api_plan.js`） | 成功（`api_plan.js`） | 输出 `schema=1 jobs=2 optimal_cost=6 replay=ok` | `PASS` |
| `wasm-gc` | 0 警告、0 错误 | 成功（`api_plan.wasm`） | 成功（`api_plan.wasm`） | 输出 `schema=1 jobs=2 optimal_cost=6 replay=ok` | `PASS` |
| `wasm` | 0 警告、0 错误 | 成功（`api_plan.wasm`） | 成功（`api_plan.wasm`） | 输出 `schema=1 jobs=2 optimal_cost=6 replay=ok` | `PASS` |

## 8. 实际执行的命令及退出码（状态：`PASS`）

| 执行命令 | 退出码 | 结果摘要 |
| --- | ---: | --- |
| `moon version --all` | `0` | `moon 0.1.20261207` / `moonc v1.0.0-rc2+ca74ebe6d` |
| `moon fmt --check` | `0` | 格式检查通过 |
| `moon info` | `0` | `pkg.generated.mbti` 公共接口快照零差异 |
| `moon check --target <native\|js\|wasm-gc\|wasm> --deny-warn` | `0` | 四后端严格检查全部 0 警告 |
| `moon build --target <native\|js\|wasm-gc\|wasm> --deny-warn --release` | `0` | 四后端 Release 构建全部成功 |
| `moon test --target <native\|js\|wasm-gc\|wasm> --deny-warn` | `0` | 四后端各 `Total tests: 42, passed: 42, failed: 0.` |
| `moon run --target <native\|js\|wasm-gc\|wasm> --deny-warn examples/api_plan` | `0` | 四后端均输出 `schema=1 jobs=2 optimal_cost=6 replay=ok` |
| `python scripts/smoke.py --exe _build/native/release/build/cmd/shift/shift.exe` | `0` | `CLI smoke passed` |
| `python scripts/oracle.py --exe _build/native/release/build/cmd/shift/shift.exe` | `0` | `Oracle matched 259 cases (65 feasible, 194 infeasible)` |
| `python scripts/reference.py --exe _build/native/release/build/cmd/shift/shift.exe` | `0` | 3 组回归样例 + OpenPnP 样板均与 Z3 `4.15.4` 最优解一致 |
| `python scripts/acceptance.py --include-default` | `0` | 全量 30 项矩阵检查与归档/许可证校验全部 `PASS` |

## 9. 单元测试和集成测试结果（状态：`PASS`）

- 10 个测试文件（9 个模块白盒测试 `*_wbtest.mbt` + 公开接口边界测试 `boundary_test.mbt`）共 **42 个具名测试**在 `native`、`js`、`wasm-gc`、`wasm` 四个后端全部 `42/42` 通过，覆盖静态几何校验、摆法枚举、全序列动态规划、快速排位、逐单贪心、极小冲突缩减、全部 14 种动作单回放错误码及 JSON 严格编解码。

## 10. CLI 端到端验证结果（状态：`PASS`）

- 对原生 Release 可执行文件 `_build/native/release/build/cmd/shift/shift.exe` 逐一实测全部公开入口：`--help`/`-h`、`--version`/`-V`、`solve`、`quick`、`greedy`、`verify`、`sheet`、`diagnose`。
- 验证 UTF-8 BOM 输入兼容、正常求解（退出码 `0`）、无解工单与被篡改动作单拒绝（退出码 `1`）、非法 schema/越界预算/超大文件/非法 UTF-8/传入目录路径（退出码 `2`，`stderr` 输出 `{"code":"input_error",...}`）以及搜索预算耗尽（退出码 `3`，输出 `"status": "limit"`）。

## 11. 边界测试与随机测试结果（状态：`PASS`）

- **闭区间端点与红队边界测试（`boundary_test.mbt`）**：专门验证 1 槽最小架与 64 槽最大架末端多槽供料器（宽 2 起点 63 合法、起点 64 拒绝）、`budget` 闭区间 `1` 与 `2000000` 端点及 `0`/`2000001` 拒绝、工单索引 `0` 与越界 `-1`/`len`、标识符长度 `1..48` 与 `0`/`49` 拒绝、装卸权重 `1..100000` 与 `0`/`100001` 拒绝、单步 64 动作上限与 65 动作拒绝、JSON 16 层嵌套深度与 `Int32` 边界。
- **固定种子随机穷举与大规模边界（`scripts/oracle.py`）**：固定种子 `20261203` 生成 256 组随机供料架加 3 组命名样例共 **259 组案例**，与枚举全部合法在架状态（含提前装卸）的独立穷举器逐一比对最优成本与极小冲突子集，并额外通过 `64` 槽、`32` 供料器、`64` 工单交替切换（总权重 `203,200,000`）与 `8` 槽全排列密集目录上限测试。

## 12. 独立参考实现对比（状态：`PASS`）

- 通过 `scripts/reference.py` 使用独立定理证明与优化求解器 **Z3 `4.15.4`**（`z3.Optimize`）对全部在架状态直接建模，在 `lookahead.json`（最优 `6` / 贪心 `11`）、`short-run.json`（最优 `27`）、`conflict.json`（`unsat` 无解）以及 OpenPnP 真实样板 `EAT001` + `pnp-test`（18 槽、16 供料器、4 工单：最优 `48` / 贪心 `53`）上与 MoonFeederShift 输出完全一致。

## 13. 性能测试及复现方法（状态：`PASS`）

- 在 Windows 11 x86_64、`moonc v1.0.0-rc2+ca74ebe6d` Native Release 模式下，对 OpenPnP 18 槽 16 供料器 4 工单案例连续独立启动 CLI 进程求解 9 次：中位耗时 `34.534 ms`、最大耗时 `46.832 ms`（含进程启动与 JSON 文件读写），9 次输出字节级一致；同机单次 Z3 `4.15.4` 建模加求解耗时 `245.812 ms`。完整复现命令见 [`docs/CASE_STUDY.md`](CASE_STUDY.md)。

## 14. 开源许可证检查结果（状态：`PASS`）

- 根目录 [`LICENSE`](../LICENSE) 采用标准 MIT 许可证全文（SHA-256 `a5db0c6fd000a5f2a48f2ec1f94fec8fb21c79618695fff046eb1449412955b3`），与 [`moon.mod`](../moon.mod)（`license = "MIT"`）、[`README.md`](../README.md)、GitHub 仓库许可证识别及 Mooncakes 发布归档内 `LICENSE` 逐字节一致，并在 `scripts/acceptance.py` 与 GitHub Actions CI 中执行 SHA-256 自动校验。

## 15. 第三方来源检查结果（状态：`PASS`）

- 核心规划、诊断、回放及序列化源码均为原创纯 MoonBit 实现，未复制或重新授权任何第三方代码。
- Native CLI 依赖的官方包（`moonbitlang/async@0.21.2`、`moonbitlang/x@0.5.1`，Apache-2.0）、外部测试期对照求解器（Z3 `4.15.4`，MIT，未随包分发）及外部验证脚本按固定提交拉取并校验 SHA-256 的 OpenPnP 样板 XML（GPL-3.0，未打包进发布归档）均已在 [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) 中如实记录。

## 16. GitHub 公开可访问性检查（状态：`PASS`）

- **公开仓库地址**：`https://github.com/SongYZZZ/moon-feeder-shift`（默认分支 `main`，`private: false`）。
- 在无认证环境下实测 HTTP 访问与匿名 `git clone` 均正常可用，仓库 URL、模块名 `SongYZZZ/moon-feeder-shift` 与申报核对资料完全一致。

## 17. CI 检查结果（状态：`PASS`）

- `.github/workflows/ci.yml` 包含两项自动化作业：
  1. `verify`：校验 `LICENSE` SHA-256，安装 `hustcer/setup-moonbit@v1.27`，执行 `scripts/acceptance.py --include-default`（涵盖四后端格式、严格静态检查、Debug/Release 构建、42 项测试、四后端 API 示例、Native Release CLI 冒烟、259 组穷举对拍及发布归档完整性检查），安装 `z3-solver==4.15.4.0` 执行 `scripts/reference.py` OpenPnP 对照实验，并检查 `*.mbti` 零差异。
  2. `registry-install`：在干净 Ubuntu 临时目录创建独立消费者模块，执行 `moon add SongYZZZ/moon-feeder-shift@0.1.3`，校验下载包内 `LICENSE` SHA-256，并在 `native`、`js`、`wasm-gc`、`wasm` 四后端运行公开 API。

## 18. Mooncakes 发布及独立安装验证（状态：`PASS`）

- 已发布至 `https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift`（版本 `0.1.3`），归档内含 38 个干净条目及标准 MIT `LICENSE`。
- 在脱离开发目录的干净临时环境中完成公开仓库冷启动复验，并新建独立消费者项目从 Mooncakes 在线安装 `SongYZZZ/moon-feeder-shift@0.1.3`，在四后端运行求解、编码、解码与回放 API 均验证通过。

## 19. 申报承诺与实际交付一致性（状态：`PASS`）

- 公开仓库仅保留客观可核验的技术事实清单 [`docs/APPLICATION_FACTS.md`](APPLICATION_FACTS.md)，所有功能描述、测试数量、四后端支持范围、OpenPnP + Z3 实验数据与仓库实际交付完全一致。

## 20. 未完成事项、已知限制及剩余风险（状态：`PASS`）

- **已知合理边界**：
  1. 模型规模上限设定为单条供料架 `1..64` 槽、`1..32` 供料器、`1..64` 固定顺序工单，单工单必需摆法目录上限 `4,096`、分层状态上限 `50,000`、搜索预算上限 `2,000,000`；超出目录上限的密集自由槽位场景返回显式 `"limit"` 状态（退出码 `3`），可切换 `quick` 获取经回放校验的可行排位。
  2. Native CLI 依赖 `moonbitlang/async` 在 Windows MSVC 编译 C 辅助文件时存在上游 `C4005 EINVAL` 宏重定义提示，不影响任何编译退出码与运行行为。
  3. 实机贴片机硬件通信、贴装头路径规划与实际产线节拍工时测量不属于本离线工具范围（状态：`NOT APPLICABLE`）。

---

## 内部提交门禁结论

**READY：已核验的核心要求全部通过，可以进入人工提交复核。**
