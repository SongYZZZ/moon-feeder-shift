# MoonFeederShift 申报核对资料

适用于 2026 年 12 月赛。供参赛者本人更新一页 Markdown 正文。

| 核对项 | 可复核事实 |
| --- | --- |
| 项目与参赛者 | MoonFeederShift，宋永振（SongYZZZ），原创 MoonBit 项目，MIT 许可证。 |
| 公开仓库及包 | 默认分支为 `main`。`v0.1.2` 对应 `81392cfb502cff66a5b89719b90820b8f309d68e`，截至该发布提交共 21 次开发和验证提交。注册表归档的 36 个文件与发布提交逐字节一致。[GitHub 仓库](https://github.com/SongYZZZ/moon-feeder-shift) · [GitHub 发布](https://github.com/SongYZZZ/moon-feeder-shift/releases/tag/v0.1.2) · [Mooncakes 0.1.2](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift%400.1.2) |
| 项目解决的问题 | 单条供料架、固定工单顺序、实物供料器和可用槽位已知时，计算有序拆装动作并复核人工变更。 |
| 可用证据 | MoonBit 1.0 RC1 的发布提交通过远程 CI。四个后端各通过 38 项测试，259 个小规模案例的独立穷举均一致。新的独立模块从 Mooncakes 安装 `0.1.2`，四个后端均执行求解、序列化、回放及无解检查。[发布 CI](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/48738762922) |

## 三类场景的取证入口

| 场景 | 输入与实际结果 |
| --- | --- |
| 小批量连续换线 | 工艺员录入 3 槽供料架与两单。`solve` 给出最小成本 6，`greedy` 为 11。用 `examples/lookahead.json` 复现。 |
| 交接时核对操作单 | 用 `examples/short-run.json` 的四单生成清单，回放权重 27。从第三单删掉一条卸下二极管供料器的指令后，`verify` 指出第三单第 2 个动作的第 5 槽冲突。 |
| 在上料前定位不相容约束 | 用 `examples/conflict.json` 输入两只宽供料器和其他必需件。`diagnose` 定位到 `USB-A` 和 `USB-C`，可核对其允许起点。 |
| 可替换的开源板数据案例 | 从 OpenPnP 样板提取贴装件需求，使用 18 槽、16 个供料器、四工单的模型。最小权重 48，贪心 53，Z3 最优权重 48。源文件可追溯，槽位和权重是实验设定。[案例](CASE_STUDY.md) |

成本统一写作输入权重。精确求解的最优性适用于固定工单及模型并须在预算内完成。仓库样例和公开板数据离线实验是可复现证据。正式正文避免把这些结果写成产线采用、实机节拍、标准贴装交换支持或外部验收通过。旧表单中的有效提交数字可换为实际仓库记录，报名最低提交数按当月最新规则核对。[终审状态](ACCEPTANCE_REPORT.md) · [12 月规则](DECEMBER_RULES.md)
