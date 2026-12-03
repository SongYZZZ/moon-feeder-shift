# 选题检索记录

2026-12-03 在 Mooncakes 和 GitHub 检索贴片供料器排位、换线和相关 MoonBit 项目。

| 来源 | 查询或条目 | 结果 |
| --- | --- | --- |
| Mooncakes | `moon search feeder`、`changeover`、`openpnp`、`贴片` | 返回社区项目、通用依赖和近似词条，未发现以实物供料架为输入并覆盖换线求解与动作回放的项目 |
| GitHub 仓库搜索 | `feeder language:MoonBit`、`changeover language:MoonBit`、`openpnp language:MoonBit`、`贴片机 language:MoonBit` | 各 0 条 |
| MoonPlacement | [huahai29/moonplacement](https://github.com/huahai29/moonplacement) | 核对 PCB 贴装坐标、旋转、板面和 Gerber 焊盘。MoonFeederShift 处理供料架槽位、工单序列和拆装操作。 |
| OpenPnP | [Feeders 文档](https://github.com/openpnp/openpnp/wiki/Setup-and-Calibration_Feeders) | 了解贴片机供料器与固定槽的应用背景。项目实现来自本仓库定义的抽象模型和测试。 |

与该 GitHub 账号十一月参赛的 MoonArenaPlan 使用独立仓库、输入模型和实现。MoonArenaPlan 根据缓冲区生存区间分配字节偏移。MoonFeederShift 的状态随工单变化，目标为加权装卸总成本，回放器逐个执行人工动作。

检索结论限于当日可查的公开索引。
