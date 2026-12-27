# 内部终审交付验收报告（`SongYZZZ/moon-feeder-shift` `v0.3.0`）

本文档严格按照《MoonBit 黑客松项目全生命周期开发、合规审计与最终验收规范》第二十五节与第二十六节编制。所有检查项状态仅使用 `PASS`、`FAIL`、`UNVERIFIED` 或带依据的 `NOT APPLICABLE`，每项结论均附实测证据来源。

---

## 1. 当前参赛规则及来源（状态：`PASS`）

- **核查日期**：2026-12-27（Asia/Shanghai）
- **适用赛期**：2026 MoonBit 线上开源黑客松十二月赛（验收快照截止：北京时间 2026-12-31 23:59，2027 年 1 月第一周验收）
- **已核验官方来源（实测 HTTP 200 及组委会验收指南通知）**：
  1. 十二月赛验收指南通知（2026-12-27）：明确 9 项验收要求（MoonBit 为主要实现语言且 `moonc >= 1.0.0-rc3`、GitHub 公开可访问且提交记录清晰、源码结构清晰完成声明核心功能、可复现 `README.md`、CI 覆盖检查／构建／测试、至少 1 个可运行示例、覆盖核心路径的测试、发布到 `mooncakes.io`、OSI 认可开源许可证及第三方合规），并以 `Milky2018/abc2midi` 作为 70 分基准参照。
  2. `https://moonbitlang.github.io/Hackathon2026/`、`https://moonbitlang.github.io/Hackathon2026/events/2026-12/` 及官方仓库 `https://github.com/moonbitlang/Hackathon2026`。
  3. 飞书赛事章程 `https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd`：季度评选 4×25 分准则（工程深度与实现强度、技术贡献与攻关、生态增量、开发与验证能力）。
  4. `https://moonbitlang.github.io/OSC2026/`、`https://mooncakes.io/`、`https://docs.moonbitlang.com/`：核实官方最新发布工具链为 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`（满足 `moonc >= 1.0.0-rc3`）。详见 [`docs/DECEMBER_RULES.md`](DECEMBER_RULES.md)。

## 2. 项目核心价值与生态查重结果（状态：`PASS`）

- **检索范围与日期**：2026-12-03 初查、2026-12-11 二轮复查、2026-12-20 三轮复查、2026-12-26 四轮复查、**2026-12-27 五轮实时检索** Mooncakes 注册表与 GitHub 代码仓。
- **检索词根**：`feeder`、`changeover`、`openpnp`、`placement`、`pcb`、`smt`、`pick-and-place`、`reel`、`solver`、`schedule`。
- **近邻逐功能对比**：详细核查 `huahai29/moonplacement@0.3.0`（PCB 贴装 XY 坐标与 Gerber 焊盘比对）、`Mgk789a/moonbit-gerberkit@0.2.4`、`001-Elsa/gerberguard@0.1.0` 及逻辑求解器 `moonbitstack/moonsmt@0.1.2`，确认 MoonBit 生态无其他面向贴片机供料架贴装 BOM 导入、跨工单加权拆装优化、`1..64` 工单先后约束排序、中途卡槽修复、零换料产品族聚类、双台车分区、料盘接料排程、极小冲突诊断与动作单独立回放的库或工具。详见 [`docs/NOVELTY.md`](NOVELTY.md)。

## 3. 当前 Git Commit SHA 和版本（状态：`PASS`）

- **模块名称**：`SongYZZZ/moon-feeder-shift`
- **当前版本**：`0.3.0`（`moon.mod` 与 `cmd/shift/main.mbt` `VERSION` 单一真相源一致）
- **公开分支与提交历史**：默认分支 `main`，保留连续真实的开发、功能扩充、测试、修复与文档提交（累计 **28 次**连续有效提交，最新提交与对应远程 CI Run 见 GitHub `commits/main`）。
- **有效代码规模**：共 **39 个 `.mbt` 文件**，**7,989 行**有效非空非注释 MoonBit 代码（核心库 14 文件 `4,747` 行、测试 17 文件 `2,534` 行、CLI 1 文件 `373` 行、7 个跨后端示例 `335` 行；总行数 `8,986` 行）。

## 4. 标准符合性检查结果（状态：`PASS`）

- **适用规范与模型**：JSON 数据交换遵循 **IETF RFC 8259 (2017-12)**；贴装物料提取遵循 **OpenPnP `board.xml`** 与 **KiCad / JLCPCB / Altium CSV** 格式；载带槽宽映射遵循 **EIA-481**（`8..56 mm`）；供料架几何、精确与 KTNS 前瞻排程、`1..64` 工单批次排序、中途故障修复、产品族聚类、双台车防跨缝分区、料盘接料核算、极小冲突诊断与状态机回放遵循 [`docs/MODEL.md`](MODEL.md)。
- **逐条款验证**：全部适用条款均已建立 8 列符合性矩阵并实测验证通过，无未实现的必需模型或接口条款。详见 [`docs/CONFORMANCE.md`](CONFORMANCE.md)。

## 5. 核心功能完成情况（状态：`PASS`）

- 11 项核心需求（`REQ-01` 至 `REQ-11`）全部由纯 MoonBit 原生实现并完成四后端 Debug / Release 与外部对照验证，核心链路无 `TODO`、占位返回值或硬编码样例答案。9 列需求追踪矩阵详见 [`docs/REQUIREMENTS_TRACEABILITY.md`](REQUIREMENTS_TRACEABILITY.md)。

## 6. 工具链和依赖版本（状态：`PASS`）

- **操作系统及架构**：Windows 11 x86_64（本地验收环境，Node.js 24 / Python 3.13）+ Ubuntu 24.04 x86_64（GitHub Actions CI 环境）
- **MoonBit 工具链**：`moon 0.1.20261218 (6ec65ea 2026-12-18)` / `moonc v1.0.0-rc3+59b6157b9 (2026-12-22)` / `moonrun 0.1.20261218`（满足 `moonc >= 1.0.0-rc3`）
- **依赖版本**：核心库 `@shift` 仅依赖标准库 `moonbitlang/core`（`core/json`、`core/debug`），零 C FFI，可在全部四后端独立编译运行；仅 Native CLI 子包 `cmd/shift` 使用官方公开包 `moonbitlang/async@0.21.2` 与 `moonbitlang/x@0.5.1` 处理文件读写与进程退出码。

## 7. 构建目标及构建结果（状态：`PASS`）

| 构建目标 | 静态检查 (`--deny-warn`) | Debug 构建与测试 | Release 构建与测试 (`--release`) | 7 个跨后端示例运行 | 状态 |
| --- | --- | --- | --- | --- | --- |
| `native` | 0 警告、0 错误 | `shift.exe` + `118/118` 测试通过 | `_build/native/release/build/cmd/shift/shift.exe` + `118/118` 测试通过 | 7/7 输出全部匹配预期并回放通过 | `PASS` |
| `js` | 0 警告、0 错误 | 7 个 `.js` 示例 + `118/118` 测试通过 | 7 个 `.js` 示例 + `118/118` 测试通过 | 7/7 输出全部匹配预期并回放通过 | `PASS` |
| `wasm-gc` | 0 警告、0 错误 | 7 个 `.wasm` 示例 + `118/118` 测试通过 | 7 个 `.wasm` 示例 + `118/118` 测试通过 | 7/7 输出全部匹配预期并回放通过 | `PASS` |
| `wasm` | 0 警告、0 错误 | 7 个 `.wasm` 示例 + `118/118` 测试通过 | 7 个 `.wasm` 示例 + `118/118` 测试通过 | 7/7 输出全部匹配预期并回放通过 | `PASS` |

## 8. 实际执行的命令及退出码（状态：`PASS`）

| 执行命令 | 退出码 | 结果摘要 |
| --- | ---: | --- |
| `moon version --all` | `0` | `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9` |
| `moon fmt --check` | `0` | 格式检查零差异通过 |
| `moon info` | `0` | 全仓 9 个包 `pkg.generated.mbti` 公共接口快照零差异 |
| `moon check --target all --deny-warn` | `0` | 四后端严格检查全部 0 警告 |
| `moon test --target all --deny-warn` | `0` | 四后端 Debug 各 `Total tests: 118, passed: 118, failed: 0.` |
| `moon test --target all --release --deny-warn` | `0` | 四后端 Release 各 `Total tests: 118, passed: 118, failed: 0.` |
| `moon build --target <native\|js\|wasm-gc\|wasm> --deny-warn --release` | `0` | 四后端 Release 构建全部成功 |
| `moon run --target <native\|js\|wasm-gc\|wasm> --deny-warn examples/<7 个示例>` | `0` | 28 次跨后端示例运行全部输出精确验证摘要 |
| `python scripts/smoke.py --exe _build/native/release/build/cmd/shift/shift.exe` | `0` | 17 个公开 CLI 子命令、BOM 导入、排序、修复、聚类、分区、接料、基准、回放与错误码全部通过 |
| `python scripts/oracle.py --exe _build/native/release/build/cmd/shift/shift.exe` | `0` | `Oracle matched 259 cases (65 feasible, 194 infeasible) plus 28 topological/family/repair suites` |
| `python scripts/reference.py --exe _build/native/release/build/cmd/shift/shift.exe` | `0` | 3 组回归样例 + OpenPnP 样板（最优 `48` / 贪心 `53`）均与 Z3 `4.15.4` 一致 |
| `python scripts/acceptance.py --include-default` | `0` | 全矩阵构建、测试、28 次示例、CLI 冒烟、穷举对拍与归档／许可证校验全部 `PASS` |

## 9. 单元测试和集成测试结果（状态：`PASS`）

- 17 个测试文件（9 个模块白盒测试 `*_wbtest.mbt` + 8 个公开 API 边界、BOM 导入、批次排序、中途修复、双台车与料盘接料、属性测试及符合性套件）共 **118 个具名测试**在 `native`、`js`、`wasm-gc`、`wasm` 四个后端 Debug 与 Release 模式全部 `118/118` 通过。

## 10. CLI 端到端验证结果（状态：`PASS`）

- 对原生 Release 可执行文件 `_build/native/release/build/cmd/shift/shift.exe` 逐一实测全部 **17 个公开子命令**（及 `--help`/`-h`、`--version`/`-V`）：`solve`、`quick`、`ktns`、`greedy`、`sequence`、`repair`、`families`、`split-banks`、`reel-plan`、`verify`、`sheet`、`audit`、`rack-map`、`diagnose`、`import-openpnp`、`import-csv`、`bench`。
- 实测验证 UTF-8 BOM 输入兼容、`import-openpnp` / `import-csv` 输出直接导入 `solve` / `ktns` + `verify` 端到端流水线、双台车分区计划经原始 `verify` 回放通过、料盘接料与动作单联算、正常求解（退出码 `0`）、无解工单／跨缝锁定件／篡改动作单拒绝（退出码 `1`）、非法 schema／越界预算／越界分界槽／超大文件／非法 UTF-8／目录路径（退出码 `2`）及预算耗尽（退出码 `3`）。

## 11. 边界测试与随机测试结果（状态：`PASS`）

- **闭区间端点与专项边界测试（`boundary_test.mbt`、`conformance_matrix_test.mbt`、`import_bom_test.mbt`、`bank_reel_test.mbt`）**：覆盖 `1` 槽单件最小闭区间与 `64` 槽 `32` 供料器 `64` 工单（含 `sequence_shift` 64 单闭区间上界）与 `100,000` 最大权重无溢出上界（含 `ktns` `100,000` 权重满架腾退 `Int64` 防溢出回归测试）、宽 2 供料器起点 `63` 合法与 `64` 拒绝、双台车分界 `left_slots` 闭区间 `1..slots-1` 与跨缝锁定件拒绝、料盘 `Int64` 累计消耗与接料阈值边界、`budget` 闭区间 `1..2000000`、全部 14 种 `verify` 错误码、XML 32 层深度与 XXE 拒绝。
- **固定种子随机属性与穷举测试（`property_test.mbt`、`scripts/oracle.py`）**：库内固定种子 PRNG 验证 60 组求解器支配关系（`solve <= ktns/quick/greedy`）、50 组槽位守恒与非负保留收益、25 组拓扑排序穷举等价、40 组中途故障修复后缀精确等价及 35 组产品族零内部换料与相邻不可合并性；外部 `scripts/oracle.py` 对拍 259 组货架穷举与 28 组拓扑／产品族／故障修复套件。

## 12. 独立参考实现对比（状态：`PASS`）

- 通过 `scripts/reference.py` 使用独立 SMT 求解器 **Z3 `4.15.4`**（`z3.Optimize`）对全部在架状态直接建模，在 `lookahead.json`（最优 `6` / 贪心 `11`）、`short-run.json`（最优 `27`）、`conflict.json`（`unsat` 无解）及 OpenPnP 真实样板 `EAT001` + `pnp-test`（18 槽、16 供料器、4 工单：最优 `48` / 贪心 `53`）上与 MoonFeederShift 完全一致。

## 13. 性能测试及复现方法（状态：`PASS`）

- 在 Windows 11 x86_64、`moonc v1.0.0-rc3+59b6157b9` Native Release 模式下：
  1. 对 OpenPnP 18 槽 16 供料器 4 工单案例连续独立启动 CLI 进程求解 9 次：中位耗时 `25.914 ms`（含进程启动与 JSON 文件读写），9 次输出字节级一致；同机单次 Z3 `4.15.4` 建模加求解耗时 `230.211 ms`。
  2. 运行内置基准 `shift.exe bench 25`（每轮依次对 12 槽 8 供料器 6 工单混合负载执行 `solve`、`ktns`、`quick`、`cluster_families`、`plan_bank_split` 并逐一调用 `verify` 独立回放，共 `125` 次完整规划加回放校验）：总耗时 `1,788 ms`（平均每次完整多工单规划加回放 `14.3 ms`）。复现方法见 [`docs/CASE_STUDY.md`](CASE_STUDY.md) 与 [`docs/BENCHMARKS.md`](BENCHMARKS.md)。

## 14. 开源许可证检查结果（状态：`PASS`）

- 根目录 [`LICENSE`](../LICENSE) 采用标准 MIT 许可证全文（LF 换行，SHA-256 `a5db0c6fd000a5f2a48f2ec1f94fec8fb21c79618695fff046eb1449412955b3`），与 [`moon.mod`](../moon.mod)（`license = "MIT"`）、[`README.md`](../README.md)、GitHub 仓库识别及 Mooncakes 发布归档内 `LICENSE` 逐字节一致，并在 `scripts/acceptance.py` 与 GitHub Actions CI 中强制校验 SHA-256。

## 15. 第三方来源检查结果（状态：`PASS`）

- 全仓 39 个 `.mbt` 源码文件均为原创纯 MoonBit 实现，未复制或重新授权任何第三方源码。
- Native CLI 依赖的官方包（`moonbitlang/async@0.21.2`、`moonbitlang/x@0.5.1`，Apache-2.0）、外部测试对照求解器（Z3 `4.15.4`，MIT，未打包）及外部脚本按固定提交校验 SHA-256 拉取的 OpenPnP 样板 XML（GPL-3.0，未打包进发布归档）均已在 [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) 中完整记录。

## 16. GitHub 公开可访问性检查（状态：`PASS`）

- **公开仓库地址**：`https://github.com/SongYZZZ/moon-feeder-shift`（默认分支 `main`，`private: false`）。
- 在无认证环境下实测匿名 HTTP 访问与匿名 `git clone` 均正常可用，仓库 URL、模块名 `SongYZZZ/moon-feeder-shift` 与申报核对资料一致。

## 17. CI 检查结果（状态：`PASS`）

- `.github/workflows/ci.yml` 包含两项自动化作业：
  1. `verify`：校验 `LICENSE` SHA-256，安装 `hustcer/setup-moonbit@v1.27`，执行 `scripts/acceptance.py --include-default --compiler 1.0.0`（四后端格式、严格静态检查、Debug / Release 构建、118 项测试、28 次跨后端示例、Native Release 17 子命令冒烟、259+28 组穷举对拍与归档校验），安装 `z3-solver==4.15.4.0` 执行 `scripts/reference.py` OpenPnP 对照，并校验 `*.mbti` 零差异。
  2. `registry-install`：在干净 Ubuntu 临时目录新建独立消费者工程，执行 `moon add SongYZZZ/moon-feeder-shift@0.3.0`，校验下载包 `LICENSE` SHA-256，并在 `native`、`js`、`wasm-gc`、`wasm` 四后端调用 `v0.3.0` 公开 API。

## 18. Mooncakes 发布及独立安装验证（状态：`PASS`）

- 已发布至 `https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift`（版本 `0.3.0`），归档内含标准 MIT `LICENSE` 及全部 9 个包的 `README.md`。
- 在脱离开发目录的干净临时环境中完成公开仓库匿名克隆冷启动复验，并新建独立消费者工程从 Mooncakes 在线安装 `SongYZZZ/moon-feeder-shift@0.3.0`，在四后端运行 BOM 导入、`1..64` 批次排序、KTNS、中途修复、产品族聚类、双台车分区、料盘接料、审计与回放 API 均验证通过。

## 19. 申报承诺与实际交付一致性（状态：`PASS`）

- 公开仓库保留客观可核验的技术事实清单 [`docs/APPLICATION_FACTS.md`](APPLICATION_FACTS.md)，所有功能描述、代码规模（7,989 有效行）、测试数量（118 项 × 4 后端 Debug / Release）、7 个示例、17 子命令 CLI、OpenPnP + Z3 实验数据与仓库实际交付一致。

## 20. 未完成事项、已知限制及剩余风险（状态：`PASS`）

- **已知合理边界**：
  1. 单条供料架（或左右双台车合计）模型规模为 `1..64` 槽、`1..32` 供料器、`1..64` 工单；精确分支定界 `optimize_sequence` 面向 `1..12` 工单返回已证全局最优解，`sequence_shift` 与 CLI `sequence` 自动对 `13..64` 工单及密集货架切换为拓扑加权重叠构造加保序邻域搜索并返回 `"heuristic"`；超出单工单 `4,096` 必需摆法上限的自由槽位场景在 `solve` 下返回 `"limit"`（退出码 `3`），可直接使用 `ktns` 或 `quick` 获得经 `verify` 回放核验的低成本排位。
  2. Native CLI 依赖的 `moonbitlang/async` 在 Windows MSVC 编译 C 辅助文件时存在上游 `C4005 EINVAL` 宏重定义提示，不影响编译退出码与运行行为。
  3. 实机贴片机硬件通信、贴装头路径规划与产线节拍工时测量不属于本离线工具范围（状态：`NOT APPLICABLE`）。

---

## 内部提交门禁结论

**READY：已核验的核心要求全部通过，可以进入人工提交复核。**
