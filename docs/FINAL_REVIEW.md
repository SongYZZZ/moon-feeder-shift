# MoonFeederShift `v0.3.0` 工程终审自查记录

> 本页汇总截至 2026 年 12 月 27 日对 `SongYZZZ/moon-feeder-shift@0.3.0` 的终审复核记录。完整的 20 节内部验收报告见 [ACCEPTANCE_REPORT.md](ACCEPTANCE_REPORT.md)，申报核对事实见 [APPLICATION_FACTS.md](APPLICATION_FACTS.md)。

## 1. 赛事规则与生态查重核验

- **工具链与九项验收要求**：使用官方发布工具链 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`（满足 `moonc >= 1.0.0-rc3`）。公开默认分支 `main` 累计 28 次连续实质开发提交，根目录与发布包 `LICENSE` 均采用标准 MIT 全文（SHA-256 `a5db0c6fd000a5f2a48f2ec1f94fec8fb21c79618695fff046eb1449412955b3`）。[规则核对](DECEMBER_RULES.md)
- **双站排重**：截至 2026-12-27 复查 Mooncakes 与 GitHub，生态中尚无其他面向 SMT 供料架离线换线规划、双台车分区、料盘接料排程与动作单回放的项目（近邻 `huahai29/moonplacement` 处理贴装坐标与 Gerber 焊盘比对，上下游互补）。[检索记录](NOVELTY.md)

## 2. 核心功能与实测证据（`v0.3.0`）

| 模块领域 | 实测核验结果 |
| --- | --- |
| 全序列精确求解、快速排位与 KTNS 前瞻 | `lookahead.json` 上 `solve` 与 `ktns` 最优权重均为 `6`（贪心 `11`）；12 槽密集架 `ktns` 为 `56`（优于 `quick` 的 `61`），`100,000` 极值权重满架腾退无 `Int32` 溢出。 |
| OpenPnP XML / PnP CSV 导入与 `1..64` 工单排序 | 纯 MoonBit 解析 OpenPnP XML（拒 XXE，限 32 层）与三类 CSV 并映射 EIA-481 槽宽；`sequence_shift` 覆盖 `1..64` 道工单闭区间，交替双面板总权重由 `61` 降至 `31`。 |
| 中途卡槽修复、产品族聚类、双台车分区与料盘接料 | `repair_plan` 保持已执行前缀不变重排后缀；`cluster_families` 求最少零内部换料产品族；`plan_bank_split` 禁止多槽供料器跨台车接缝并保持原 `Shift` 可回放；`plan_reel_splices` 以受检 `Int64` 核算中途接料与余量预警。 |
| 独立回放、极小冲突诊断与外部对照 | `verify` 覆盖 14 类 `Finding.code`；`diagnose` 提取已证极小冲突子集；259 + 28 组 Python 穷举对拍与 OpenPnP + Z3 `4.15.4` 最优解（`48` vs 贪心 `53`）全部一致。 |

## 3. 全矩阵构建与发布复验

- 四后端（`native`、`js`、`wasm-gc`、`wasm`）全部通过 `moon fmt --check`、`moon check --target all --deny-warn`、`moon test --target all --deny-warn` 与 `moon test --target all --release --deny-warn`（各 **118/118** 项测试通过），7 个跨后端示例（28 次运行）及 Native Release 17 子命令 CLI 冒烟测试全部退出码 `0`。
- 代码规模共 39 个 `.mbt` 文件、**7,989 行**有效非空非注释 MoonBit 代码（总行数 `8,986` 行）。已发布 `SongYZZZ/moon-feeder-shift@0.3.0` 至 Mooncakes 并完成脱离工作区的匿名克隆冷启动与四后端独立消费者安装复验。
