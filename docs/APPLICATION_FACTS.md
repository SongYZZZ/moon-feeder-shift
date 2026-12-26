# MoonFeederShift 申报核对资料

适用于 2026 年 12 月赛（2026-12-26 复核）。供参赛者本人核对技术事实。

| 核对项 | 可复核事实 |
| --- | --- |
| 项目与参赛者 | MoonFeederShift，宋永振（`SongYZZZ`），原创纯 MoonBit 项目，MIT 许可证。 |
| 公开仓库及包 | 默认分支为 `main`，当前版本 `0.2.0`（累计连续有效提交 ≥ 25 次）。[GitHub 仓库](https://github.com/SongYZZZ/moon-feeder-shift) · [Mooncakes 包主页](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift) |
| 项目解决的问题 | 面向小批量多品种 SMT 贴装产线，支持从 OpenPnP `.board.xml` 或 KiCad / JLCPCB / Altium `.csv` 直接提取正反面必贴物料并映射 EIA-481 载带槽宽，离线求解固定顺序精确最优换线计划、加权 KTNS 密集货架前瞻计划、带先后约束的批次工单顺序、班次中途卡槽故障修复方案与零内部换料产品族，并对动作单执行独立回放与槽位审计。 |
| 代码与验证证据 | 共 36 个 `.mbt` 文件、**6,430 行**有效非空非注释 MoonBit 代码（核心库 13 文件 `3,566` 行、测试 16 文件 `2,272` 行、CLI `318` 行、6 个示例 `274` 行；总行数 `7,213` 行）。在截至 2026-12-26 官方最新工具链 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9` 下，`native`、`js`、`wasm-gc`、`wasm` 四后端各通过 **112 项测试**（`--deny-warn`）、Debug/Release 构建及 **6 个跨后端示例**；259 + 28 组案例与独立穷举程序一致；OpenPnP 公开样板实验与 Z3 `4.15.4` 最优解一致（`48` vs 贪心 `53`）；独立消费者从 Mooncakes 安装 `0.2.0` 在四后端运行通过。 |

## 代表性场景的取证入口

| 场景 | 输入与实测结果 |
| --- | --- |
| 小批量跨工单前瞻换线与密集架 KTNS | `examples/lookahead.json` 中 `solve` 与 `ktns` 最小总权重均为 `6`，逐单贪心 `greedy` 为 `11`；`examples/ktns_dense_rack` 12 槽密集供料架中 `ktns` 权重为 `56`（优于 `quick` 的 `61`），空闲保留节省权重 `23`。 |
| OpenPnP XML / KiCad CSV 导入与双面板批次排序 | `examples/openpnp_import` 从双面 OpenPnP XML 与单面 CSV 自动过滤 `Fiducial`/DNP、映射 EIA-481 槽宽并生成 `Top -> Bottom` 先后约束；`examples/sequence_precedence` 将交替宽供料器批次总权重由固定顺序 `61` 降至 `31`（节省 `30`）。 |
| 班次中途卡槽修复与零换料产品族聚类 | `examples/shopfloor_repair` 在第 3 单前第 2 槽突发卡滞时保持前两单不变、卸载受阻 `USBC` 并重排后缀；`examples/family_clustering` 将 6 道高混合工单聚类为 2 个零内部换料产品族（4 步零动作）。 |
| 人工修改动作单独立回放与 OpenPnP + Z3 对照 | 删去 `examples/short-run.json` 第三单卸载二极管指令后，`verify`、`sheet`、`audit`、`rack-map` 均返回退出码 `1` 并定位 `step = 3, action = 2, code = "occupied_slot"`；OpenPnP 固定提交 `5bd404c` 两块样板 18 槽 4 工单下 `solve` 与 Z3 `4.15.4` 最优权重同为 `48`。[案例详情](CASE_STUDY.md) |

说明：成本统一以输入装卸权重为单位；精确求解 `solve` 与 `optimize_sequence` 的最优性适用于给定模型且在预算内返回 `"optimal"` 时成立。实机贴片机联机控制、贴装 XY 坐标核对与 Gerber/IPC 格式解析不属于本项目范围。[终审验收报告](ACCEPTANCE_REPORT.md) · [12 月规则核对](DECEMBER_RULES.md)
