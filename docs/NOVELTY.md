# 选题与生态查重记录

首次检索为 2026 年 12 月 3 日，2026 年 12 月 11 日二轮复核，2026 年 12 月 20 日三轮复核，2026 年 12 月 26 日四轮复核，**2026 年 12 月 27 日五轮实时复核**。目标用户是多品种、小批量贴装的 SMT 工艺员和线长，核心任务是从贴装 BOM 或工单清单求解跨工单供料器加权拆装计划、`1..64` 工单先后约束批次顺序、中途卡槽修复方案、零换料产品族、双台车防跨缝分区与料盘中途接料排程，并对机器生成或人工修改的动作单执行独立回放与槽位审计。

| 来源 | 检索日期与关键词 | 检索结果与源码核查结论 |
| --- | --- | --- |
| Mooncakes (`moon search`) | 2026-12-27：`feeder`、`changeover`、`openpnp`、`placement`、`pcb`、`smt`、`reel`、`solver`、`schedule` | 除本项目 `SongYZZZ/moon-feeder-shift` 外，电子制造相关包有 `huahai29/moonplacement@0.3.0`、`Mgk789a/moonbit-gerberkit@0.2.4`、`001-Elsa/gerberguard@0.1.0`；通用求解器包 `moonbitstack/moonsmt@0.1.2` 与 `2227057182/moonbit-sat@0.7.17` 为 SMT-LIB / CDCL 逻辑求解器（非表面贴装 SMT）。未检出其他求解贴片机供料架跨工单换线、批次排序、双台车分区、料盘接料或回放供料器动作单的 MoonBit 包。 |
| GitHub 代码仓搜索 | 2026-12-27：`feeder moonbit`、`openpnp moonbit`、`changeover moonbit`、`pick-and-place moonbit` | `feeder moonbit`、`openpnp moonbit` 与 `changeover moonbit` 仅命中本仓库 `SongYZZZ/moon-feeder-shift`；`pick-and-place moonbit` 为 0 条外部仓库。 |
| 近邻生态项目对比 | [`huahai29/moonplacement@0.3.0`](https://mooncakes.io/docs/huahai29/moonplacement%400.3.0)（MIT） | 阅读其 README 与公开接口：用于比对 KiCad / JLC 贴装坐标 CSV 与 Gerber 铜皮焊盘位置、面别及旋转角差异，不涉及供料架槽位宽度、锁定件、跨工单装卸成本优化、批次排序、双台车分区、料盘接料、卡槽修复或拆装动作单回放。两者在制造数据流中上下游互补，无核心功能重叠。 |
| 外部成熟工具与求解基线 | [OpenPnP](https://github.com/openpnp/openpnp/tree/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c)（GPL-3.0）与 [Z3](https://github.com/Z3Prover/z3/tree/z3-4.15.4)（MIT） | OpenPnP 提供在线设备控制与公开样板贴装文件（`EAT001`、`pnp-test`），其优化聚焦单板贴装路径而非离线多工单供料架换线与成组排程；Z3 在 `scripts/reference.py` 中对完整货架状态独立建模求全局最优权重，用于交叉证明 `solve` 的最优性。 |

## 逐功能对比矩阵

| 功能维度 | `huahai29/moonplacement` | OpenPnP | `SongYZZZ/moon-feeder-shift` (`v0.3.0`) |
| --- | --- | --- | --- |
| PCB 贴装 XY 坐标与 Gerber 焊盘审核 | 已实现 | 导入坐标并驱动设备执行 | 不涉及（上游环节） |
| 贴片机硬件联机控制 | 无 | 已实现 | 不涉及（纯离线规划与核验） |
| OpenPnP XML / KiCad-JLCPCB CSV 贴装物料提取与 EIA-481 槽宽映射 | 仅读取坐标审核 | 设备内读取 XML | 纯 MoonBit 原生导入（`import_bom.mbt`） |
| 多宽度供料器、禁槽、锁定件与允许起始槽建模 | 无 | 设备配置层支持，无离线序列权重规划器 | 核心模型（`model.mbt`、`patterns.mbt`） |
| 固定顺序精确动态规划、快速排位与加权 KTNS 前瞻启发式 | 无 | 无跨工单加权换线动态规划或 KTNS | 核心能力（`solve.mbt`、`quick.mbt`、`sequence.mbt`） |
| `1..64` 工单先后约束排序、中途卡槽修复与零换料产品族聚类 | 无 | 无离线多板批次排序与故障重排 | 核心能力（`sequence.mbt`、`repair_analysis.mbt`） |
| 左右双台车防跨缝分区与受检 `Int64` 料盘中途接料排程 | 无 | 设备单盘计数，无跨工单接料加换线离线联算 | 核心能力（`bank_reel.mbt`） |
| 无解工单极小冲突供料器子集诊断 | 无 | 仅检查当前单工单配置缺料 | 核心能力（`diagnose.mbt`） |
| 拆装动作单独立状态机回放、保留收益审计与 ASCII 槽位图 | 无 | 无离线动作单回放接口 | 核心能力（`verify.mbt`、`repair_analysis.mbt`） |

本项目与同账号十一月项目 `MoonArenaPlan`（静态内存竞技场生命周期区间分配与字节对齐规划）在问题域、状态空间、转移代价模型与源码实现上彼此独立，无共用核心代码。[公开数据复现实验](CASE_STUDY.md)
