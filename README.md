# MoonFeederShift

MoonFeederShift 是一个用于表面贴装（SMT）小批量、多品种生产的离线供料架换线规划、双分区台车协同、料盘接料排程与动作单独立回放工具。输入贴片机供料架初始状态、工单清单（或直接导入 OpenPnP `.board.xml` 与 KiCad / JLCPCB / Altium Pick-and-Place `.csv` 贴装表），输出每单前的供料器拆装顺序、安装后槽位、总权重成本、左右供料台车分区方案、料盘中途接料预警与可视化槽位图，并支持独立状态机回放机器生成或人工编辑的动作单。

## 环境与运行示例

源码验收使用截至 2026-12-27 官方最新发布工具链 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`（满足 `moonc >= 1.0.0-rc3`，并向后兼容 `1.0.0-rc1` / `1.0.0-rc2`）及同版 `core`。CLI 运行在 `native` 后端，核心库与 7 个可运行示例同时在 `native`、`js`、`wasm-gc` 和 `wasm` 四个后端通过 Debug 与 Release 编译、构建及测试。

```sh
moon update
moon run cmd/shift -- solve examples/lookahead.json
moon run cmd/shift -- ktns examples/lookahead.json
moon run cmd/shift -- greedy examples/lookahead.json
moon run cmd/shift -- solve examples/short-run.json > plan.json
moon run cmd/shift -- verify examples/short-run.json plan.json
moon run cmd/shift -- sheet examples/short-run.json plan.json
moon run cmd/shift -- audit examples/short-run.json plan.json
moon run cmd/shift -- rack-map examples/short-run.json plan.json
moon run cmd/shift -- sequence examples/short-run.json examples/fixtures/short-run-precedences.json
moon run cmd/shift -- repair examples/short-run.json plan.json 3 3
moon run cmd/shift -- families examples/short-run.json
moon run cmd/shift -- split-banks examples/short-run.json 5
moon run cmd/shift -- reel-plan examples/short-run.json plan.json examples/fixtures/short-run-reels.json
moon run cmd/shift -- import-openpnp SensorHub examples/fixtures/sensor-hub.board.xml 10 examples/fixtures/feeder-catalog.json
moon run cmd/shift -- import-csv PowerStage examples/fixtures/power-stage-pnp.csv 10
moon run cmd/shift -- diagnose examples/conflict.json panel-io
moon run cmd/shift -- bench 25
```

双工单样例（`examples/lookahead.json`）的全序列最小权重与加权 KTNS 前瞻权重均为 `6`，逐单贪心为 `11`。四工单样例（`examples/short-run.json`）的回放权重为 `27`，最后一单复用在位供料器实现零动作切换。冲突样例（`examples/conflict.json`）返回经逐项缩减核验的极小不相容供料器子集 `["USB-A", "USB-C"]`。CLI 读取 UTF-8 文件并兼容开头的单个 UTF-8 BOM。

| 命令 | 输出说明 |
| --- | --- |
| `solve SHIFT.json [BUDGET]` | 在搜索额度内求固定工单顺序的最小总装卸权重，成功时输出 `schema = 1` JSON 动作单 |
| `quick SHIFT.json [BUDGET]` | 优先保持原槽与使用空槽，快速搜索首个可行摆法并生成动作单 |
| `ktns SHIFT.json [BUDGET]` | 加权 KTNS（Keep-Tool-Needed-Soonest）前瞻启发式，采用 `Int64` 防溢出评分保留近期复用的供料器并避开后续宽连接器高竞争槽位 |
| `greedy SHIFT.json` | 逐单比较所有必需供料器的可行摆法，选择当次拆装权重最低的一种作为基线 |
| `sequence SHIFT.json [PRECEDENCES.json\|-] [BUDGET]` | 在工单先后约束（如双面板 `Top -> Bottom`）下优化 `1..64` 道工单顺序（`<= 12` 单精确分支定界，`13..64` 单或密集架自动切换拓扑重叠构造加邻域局部搜索） |
| `repair SHIFT.json PLAN.json FROM_STEP BLOCKED_CSV [BUDGET]` | 班次中途槽位卡滞修复：保留 `1..<FROM_STEP` 已执行前缀，避开新增故障槽重排后缀工单并最小化槽位扰动 |
| `families SHIFT.json [BUDGET]` | 将连续工单聚类为最少数量的零内部换料产品族（Family Setup），输出产品族清单与可回放动作单 |
| `split-banks SHIFT.json LEFT_SLOTS [BUDGET]` | 左右双供料台车（`1..LEFT_SLOTS` 与 `LEFT_SLOTS+1..slots`）防跨缝物理分区规划，最大化高频共用件左车静态驻留并保持原 `Shift` 可回放 |
| `reel-plan SHIFT.json PLAN.json REELS.json` | 经独立回放核验动作单后，以受检 `Int64` 核算料盘余量扣减、触发中途接料（Splice）事件并联算换线加接料班次总权重 |
| `verify SHIFT.json PLAN.json` | 从初始供料架独立回放全部动作，输出复算总权重或首个 `1-based` 错误定位 |
| `sheet SHIFT.json PLAN.json` | 回放校验通过后打印按工单分组的车间文本拆装单 |
| `audit SHIFT.json PLAN.json` | 回放校验通过后输出空闲保留节省成本、每步槽位守恒统计及每只供料器装卸频次审计 JSON |
| `rack-map SHIFT.json PLAN.json` | 回放校验通过后打印确定性 ASCII 槽位 × 工单占用矩阵图 |
| `diagnose SHIFT.json JOB [BUDGET]` | 判定指定工单可行性；无解时提取极小不相容供料器冲突子集并标明 `minimal` |
| `import-openpnp BOARD_NAME BOARD.xml [SLOTS] [CATALOG.json]` | 纯 MoonBit 解析 OpenPnP `.board.xml` 正反面贴装表，结合 EIA-481 料带目录生成 `schema = 1` 工单 JSON |
| `import-csv BOARD_NAME PNP.csv [SLOTS] [CATALOG.json]` | 纯 MoonBit 解析 KiCad / JLCPCB / Altium Pick-and-Place `.csv` 贴装表并生成 `schema = 1` 工单 JSON |
| `bench [ITERATIONS]` | 运行内置多算法确定性基准套件（`solve`、`ktns`、`quick`、`cluster_families`、`plan_bank_split` + 逐轮 `verify` 回放） |

退出码：`0` 表示成功，`1` 表示已证无解或动作单未通过回放，`2` 表示输入、文件或参数错误，`3` 表示有界搜索达到上限。数据契约见 [模型说明](docs/MODEL.md)。

## 安装已发布版本

```sh
moon add SongYZZZ/moon-feeder-shift@0.3.0
```

在 `moon.pkg` 的 `import` 中加入 `"SongYZZZ/moon-feeder-shift" @shift`。核心库仅依赖 MoonBit 标准库 `moonbitlang/core`（零 C FFI），可在 `native`、`js`、`wasm-gc`、`wasm` 四后端调用：

- **精确与启发式排程**：`solve`、`quick`、`ktns`、`greedy`、`greedy_outcome`、`arrangements`
- **批次排序、中途修复与产品族聚类**：`validate_precedences`、`reorder_shift`、`optimize_sequence`、`sequence_shift`、`repair_plan`、`cluster_families`
- **双台车分区、料盘接料与基准**：`plan_bank_split`、`plan_reel_splices`、`decode_reel_input`、`run_benchmark_suite`
- **贴装 BOM 导入与 EIA-481 映射**：`parse_openpnp_board_xml`、`parse_pnp_csv`、`tape_mm_to_slot_width`、`build_shift_from_extracts`
- **独立回放、审计与 JSON 交换**：`verify`、`diagnose`、`audit_plan`、`compare_plans`、`render_rack_ascii`、`decode_shift`、`encode_shift`、`decode_plan`、`encode_plan`、`decode_precedences`、`decode_catalog`

## 可运行跨后端示例与独立验证

7 个示例均可在 `native`、`js`、`wasm-gc` 和 `wasm` 四后端直接运行：

```sh
moon run --target wasm-gc examples/api_plan
moon run --target wasm-gc examples/openpnp_import
moon run --target wasm-gc examples/sequence_precedence
moon run --target wasm-gc examples/ktns_dense_rack
moon run --target wasm-gc examples/shopfloor_repair
moon run --target wasm-gc examples/family_clustering
moon run --target wasm-gc examples/dual_bank_and_reels
python scripts/acceptance.py --include-default
```

验收脚本 `scripts/acceptance.py` 检查代码格式与 `.mbti` 接口快照，在四个后端分别执行 Debug / Release 构建、**118 项测试**与 **7 个示例**，并对 Native Release 二进制运行 17 子命令冒烟测试与 **259 + 28 组**独立穷举对拍。`scripts/reference.py` 基于 OpenPnP 两份公开样板与 Z3 `4.15.4` 独立验证 18 槽 4 工单最优权重 `48`（贪心 `53`）。[公开数据案例](docs/CASE_STUDY.md) · [性能基准](docs/BENCHMARKS.md) · [符合性矩阵](docs/CONFORMANCE.md) · [需求追踪矩阵](docs/REQUIREMENTS_TRACEABILITY.md) · [终审验收报告](docs/ACCEPTANCE_REPORT.md) · [安全说明](SECURITY.md) · [AI 使用披露](AI_USAGE.md) · [第三方来源](THIRD_PARTY_NOTICES.md) · [MIT 许可证](LICENSE)
