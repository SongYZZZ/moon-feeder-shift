# MoonFeederShift 申报核对资料

适用于 2026 年 12 月赛（2026-12-20 复核）。供参赛者本人核对与整理一页 Markdown 申报材料。

| 核对项 | 可复核事实 |
| --- | --- |
| 项目与参赛者 | MoonFeederShift，宋永振（`SongYZZZ`），原创纯 MoonBit 项目，MIT 许可证。 |
| 公开仓库及包 | 默认分支为 `main`，当前版本 `0.1.3`（累计连续有效提交 ≥ 22 次）。[GitHub 仓库](https://github.com/SongYZZZ/moon-feeder-shift) · [Mooncakes 包主页](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift) |
| 项目解决的问题 | 单条贴片机供料架、固定工单顺序、实物供料器（含多槽宽度、允许起始槽、锁定件、装卸权重）与禁用槽已知时，离线计算最小加权拆装动作单，并独立回放复核人工修改后的操作清单。 |
| 代码与验证证据 | 共 22 个 `.mbt` 文件、1,747 行有效代码（核心库 1,036 行、测试 512 行、CLI 185 行、示例 14 行）。在官方最新工具链 `moonc v1.0.0-rc2+ca74ebe6d` 下，`native`、`js`、`wasm-gc`、`wasm` 四后端各通过 **42 项测试**（`--deny-warn`）及 Debug/Release 构建；259 个小规模案例与独立穷举程序一致；OpenPnP 公开样板实验与 Z3 `4.15.4` 最优解一致；独立消费者模块从 Mooncakes 安装 `0.1.3` 在四后端运行通过。 |

## 代表性场景的取证入口

| 场景 | 输入与实测结果 |
| --- | --- |
| 小批量跨工单前瞻换线 | 工艺员录入 3 槽供料架与两道工单（`examples/lookahead.json`）。`solve` 在首单将 `0402-R` 放入第 3 槽为第二单宽供料器 `USB-C` 预留第 1–2 槽，最小总权重为 `6`；逐单局部贪心 `greedy` 为 `11`。 |
| 班次交接核对人工修改操作单 | 对四工单样例 `examples/short-run.json` 生成动作单，`verify` 独立回放总权重为 `27` 并由 `sheet` 导出文本清单。若从第三单删掉卸下二极管供料器的指令，`verify` 立即返回退出码 `1` 并精确定位 `step = 3, action = 2, code = "occupied_slot"`（第 5 槽占用冲突）。 |
| 上料前定位不相容供料器约束 | 输入含两只宽连接器与其他必贴件的 `examples/conflict.json`，`diagnose` 返回退出码 `1` 并输出经逐项缩减验证的极小冲突子集 `["USB-A", "USB-C"]`（`minimal = true`）。 |
| OpenPnP 开源样板换线复现与 Z3 对照 | 从 OpenPnP 固定提交 `5bd404c`（校验 SHA-256）提取 `EAT001` 与 `pnp-test` 正反面必贴元件，在 18 槽、16 供料器、4 工单设定下，`solve` 最优权重为 `48`，`greedy` 为 `53`，Z3 `4.15.4` 独立证明最优权重同为 `48`。[案例详情](CASE_STUDY.md) |

说明：成本统一以输入装卸权重为单位；精确求解 `solve` 的最优性适用于固定工单顺序及给定模型且在预算内返回 `"optimal"` 时成立。实机贴片机联机控制、贴装 XY 坐标核对与 Gerber/IPC 格式解析不属于本项目范围。[终审验收报告](ACCEPTANCE_REPORT.md) · [12 月规则核对](DECEMBER_RULES.md)
