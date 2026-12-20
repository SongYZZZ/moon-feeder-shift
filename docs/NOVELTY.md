# 选题与生态查重记录

首次检索为 2026 年 12 月 3 日，2026 年 12 月 11 日二轮复核，**2026 年 12 月 20 日三轮实时复核**。目标用户是多品种、小批量贴装的 SMT 工艺员和线长，核心任务是根据已排定的工单序列求解跨工单供料器加权拆装计划，并对机器生成或人工修改的动作单执行独立回放校验。

| 来源 | 检索日期与关键词 | 检索结果与源码核查结论 |
| --- | --- | --- |
| Mooncakes (`moon search`) | 2026-12-20：`feeder`、`changeover`、`openpnp`、`placement`、`pcb`、`smt`、`solver`、`schedule` | 除本项目 `SongYZZZ/moon-feeder-shift` 外，电子制造相关包有 `huahai29/moonplacement@0.3.0`、`Mgk789a/moonbit-gerberkit@0.2.4`、`001-Elsa/gerberguard@0.1.0`；通用求解器包 `moonbitstack/moonsmt@0.1.2` 与 `2227057182/moonbit-sat@0.7.17` 为 SMT-LIB / CDCL 逻辑求解器（非表面贴装 SMT）。未检出其他求解贴片机供料架跨工单换线或回放供料器动作单的 MoonBit 包。 |
| GitHub 代码仓搜索 | 2026-12-20：`feeder moonbit`、`openpnp moonbit`、`changeover moonbit`、`pick-and-place moonbit` | `feeder moonbit` 与 `changeover moonbit` 仅命中本仓库 `SongYZZZ/moon-feeder-shift`；`openpnp moonbit` 与 `pick-and-place moonbit` 均为 0 条外部仓库。 |
| 近邻生态项目对比 | [`huahai29/moonplacement@0.3.0`](https://mooncakes.io/docs/huahai29/moonplacement%400.3.0)（MIT） | 阅读其 README 与公开接口：用于比对 KiCad / JLC 贴装坐标 CSV 与 Gerber 铜皮焊盘位置、面别及旋转角差异，不涉及供料架槽位宽度、锁定件、跨工单装卸成本优化或拆装动作单回放。两者在制造数据流中上下游互补，无核心功能重叠。 |
| 外部成熟工具与求解基线 | [OpenPnP](https://github.com/openpnp/openpnp/tree/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c)（GPL-3.0）与 [Z3](https://github.com/Z3Prover/z3/tree/z3-4.15.4)（MIT） | OpenPnP 提供在线设备控制与公开样板贴装文件（`EAT001`、`pnp-test`），其优化聚焦单板贴装路径而非离线多工单供料架换线规划；Z3 在 `scripts/reference.py` 中对完整货架状态独立建模求全局最优权重，用于交叉证明 `solve` 的最优性。 |

## 逐功能对比矩阵

| 功能维度 | `huahai29/moonplacement` | OpenPnP | `SongYZZZ/moon-feeder-shift` |
| --- | --- | --- | --- |
| PCB 贴装 XY 坐标与 Gerber 焊盘审核 | 已实现 | 导入坐标并驱动设备执行 | 不涉及（上游环节） |
| 贴片机硬件联机控制 | 无 | 已实现 | 不涉及（纯离线规划与核验） |
| 多宽度供料器、禁槽、锁定件与允许起始槽建模 | 无 | 设备配置层支持，无离线序列权重规划器 | 核心模型（`model.mbt`、`patterns.mbt`） |
| 固定工单序列加权拆装全局最小成本规划与快速排位 | 无 | 无跨工单加权换线动态规划 | 核心能力（`solve.mbt`、`quick.mbt`、`change.mbt`） |
| 无解工单极小冲突供料器子集诊断 | 无 | 仅检查当前单工单配置缺料 | 核心能力（`diagnose.mbt`） |
| 人工编辑拆装动作单的独立状态机回放与首错定位 | 无 | 无离线动作单回放接口 | 核心能力（`verify.mbt`） |

本项目与同账号十一月项目 `MoonArenaPlan`（静态内存竞技场生命周期区间分配与字节对齐规划）在问题域、状态空间、转移代价模型与源码实现上彼此独立，无共用核心代码。[公开数据复现实验](CASE_STUDY.md)
