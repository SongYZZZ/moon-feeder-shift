# 选题检索记录

首次检索为 2026 年 12 月 3 日，复核为 2026 年 12 月 11 日。目标用户是多品种、小批量贴装的工艺员和线长。任务是根据已排定的工单生成和核查跨工单供料器拆装清单。

| 来源 | 检索或检查对象 | 发现 |
| --- | --- | --- |
| Mooncakes | `feeder`、`changeover`、`SMT PCB`、`pick and place`、`fixture scheduling`，并核查 `openpnp` | `feeder` 与 `changeover` 已能查到本项目的 0.1.1。`SMT PCB` 找到 MoonPlacement。未检出另一项以固定工单序列为输入并结合拆装权重求解和动作回放的 MoonBit 包。 |
| GitHub | `feeder language:MoonBit`、`changeover language:MoonBit`、`openpnp language:MoonBit`、`贴片机 language:MoonBit` | 前两项各返回本项目，后两项各 0 条。 |
| 近期项目 | [`moonplacement@0.3.0`](https://mooncakes.io/docs/huahai29/moonplacement%400.3.0) | 公开 README、接口及示例覆盖贴装坐标、板面、旋转与 Gerber 焊盘核对。仓库采用 MIT，有近期变更。 |
| 成熟工具 | [OpenPnP](https://github.com/openpnp/openpnp/tree/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c) | GPL-3.0 的贴装应用。有公开在维护的供料器配置、板文件与贴装任务样例。其工单执行和贴装路径优化为相邻场景。 |
| 独立对照 | [Z3](https://github.com/Z3Prover/z3/tree/z3-4.15.4) | MIT 的通用求解器。测试中对完整货架状态直接建模，求出最小拆装权重。 |

| 任务 | MoonPlacement | OpenPnP | MoonFeederShift |
| --- | --- | --- | --- |
| PCB 坐标与 Gerber 审核 | 已实现 | 可导入上游贴装坐标并执行 | 无 |
| 供料器硬件设置和上机贴装 | 无 | 已实现 | 无 |
| 固定工单序列的加权拆装、锁定槽和禁用槽 | 未找到直接接口 | 可设置供料器与执行工单。公开所查路径优化针对移动和贴装 | 核心模型 |
| 独立回放人工编辑的拆装顺序、槽位和成本 | 未找到直接接口 | 核查已配置工单能否执行 | 核心模型 |

MoonPlacement 可以处在同一生产资料流程的上游，用于核对 PCB 源数据。OpenPnP 供料器与板文件适合作为输入背景。当前项目可以使用中立的 schema 1 接入上游已有工具，独立价值由跨工单代价与齿槽冲突的专门模型、回放器及差分对照提供。现有源码不引用这些工具来实现核心算法。

与同账号十一月项目 MoonArenaPlan 的存活区间与字节偏移模型相区分。MoonFeederShift 记录每工单的实物在架状态，优化加权装卸并独立检查实际动作。公开索引会继续变化。结论限于已检索的公开结果。[复现案例](CASE_STUDY.md)
