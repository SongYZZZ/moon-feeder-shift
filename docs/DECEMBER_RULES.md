# 2026 年 12 月月赛规则核对

核对日期为 2026 年 12 月 26 日（北京时间，继 12 月 20 日后复查最新官方更新）。适用作品为 MoonFeederShift，GitHub 与 Mooncakes ID 为 `SongYZZZ`，项目仓库为 `SongYZZZ/moon-feeder-shift`。月赛与 OSC2026 主赛各自使用对应规则。[月赛官网](https://moonbitlang.github.io/Hackathon2026/) · [十二月赛专题页](https://moonbitlang.github.io/Hackathon2026/events/2026-12/) · [月赛官网源码](https://github.com/moonbitlang/Hackathon2026) · [OSC2026 主赛官网](https://moonbitlang.github.io/OSC2026/)

| 规则分类与来源 | 核对结果 |
| --- | --- |
| 1. 官方明确规定的硬性要求（官网首页、`/events/2026-12/` 专题页及 2026-12-22 官网仓库更新提交 `01c5370` / `57f4e57`、飞书章程） | 以 MoonBit 为主要实现语言；公开 GitHub 仓库持续提交，保留可追溯的真实开发记录；提供可复现 `README.md`、可运行示例和必要测试；使用认可的开源许可证并如实声明参考或移植来源；报名与验收截止时间为北京时间 **2026 年 12 月 31 日 23:59**（12 月 22 日官网补充说明初审 Token 激励有效期为发放起 3 个月，未改动项目技术验收要求）。 |
| 2. 组委会邮件中明确提出的项目要求 | 同赛期收到的组委会邮件明确：许可证须完整保留标准全文且与模块声明一致；所选规范与模型不得擅自排除必需条款；申报承诺须与仓库实际能力一致。未收到针对 MoonFeederShift 的单独驳回通知。 |
| 3. 官方季度评选标准（11 月—次年 1 月赛季度） | 报名时勾选参加季度评选并通过月度验收的项目进入季度奖池，按工程深度与实现强度（25 分）、技术贡献与攻关（25 分）、生态增量（25 分）、开发与验证能力（25 分）综合评审。 |
| 4. 根据软件工程经验制定的额外自查规范 | 采用截至 2026 年 12 月 26 日官方最新发布的工具链 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`（2026-12-23 发布，同时兼容 `1.0.0-rc1` / `1.0.0-rc2`）执行四后端（`native`、`js`、`wasm-gc`、`wasm`）Debug / Release 构建、112 项测试与 6 个跨后端示例、259 + 28 组独立穷举对拍、Z3 `4.15.4` 公开板数据对照、MIT `LICENSE` SHA-256 校验、Mooncakes `0.2.0` 正式发布与干净环境消费者安装复验。 |
| 5. 尚未获得官方确认的规则 | 飞书报名表后台审核状态及参赛者本人提交的正式申报书归档状态，由参赛者在飞书与赛事群最终核实。 |

参考资料包括 [十二月赛专题页](https://moonbitlang.github.io/Hackathon2026/events/2026-12/)、[现行飞书章程](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd)、[官方飞书报名表](https://bxup9uklfcb.feishu.cn/share/base/form/shrcnWUMlgpbwHaXgzV7HmNhNhg)、[MoonBit 包管理文档](https://docs.moonbitlang.com/en/stable/toolchain/moon/package-manage-tour.html) 与 [Mooncakes 注册表](https://mooncakes.io/)。
