# 2026 年 12 月月赛规则核对

核对日期为 2026 年 12 月 27 日（北京时间，结合组委会最新十二月验收指南复查）。适用作品为 MoonFeederShift，GitHub 与 Mooncakes ID 为 `SongYZZZ`，项目仓库为 `SongYZZZ/moon-feeder-shift`。月赛与 OSC2026 主赛各自使用对应规则。[月赛官网](https://moonbitlang.github.io/Hackathon2026/) · [十二月赛专题页](https://moonbitlang.github.io/Hackathon2026/events/2026-12/) · [月赛官网源码](https://github.com/moonbitlang/Hackathon2026) · [OSC2026 主赛官网](https://moonbitlang.github.io/OSC2026/)

| 规则分类与来源 | 核对结果 |
| --- | --- |
| 1. 官方明确规定的硬性要求（十二月验收指南 9 条、官网首页及 `/events/2026-12/` 专题页、飞书章程） | ① 以 MoonBit 为主要实现语言，**`moonc` 版本不低于 `1.0.0-rc3`**；② GitHub 仓库公开可访问，提交记录清晰；③ 源码结构清晰，完成声明的核心功能；④ 提供可复现 `README.md`；⑤ 使用 CI 覆盖检查、构建、测试；⑥ 提供至少 1 个可运行示例；⑦ 提供覆盖核心路径的测试；⑧ 发布到 `mooncakes.io`；⑨ 采用 OSI 认可开源许可证并符合第三方许可要求。验收快照截止时间为北京时间 **2026 年 12 月 31 日 23:59**（2027 年 1 月第一周验收）。 |
| 2. 组委会邮件与验收参照要求 | 许可证须完整保留标准全文且与模块声明一致；所选规范与模型不得擅自排除必需条款；申报承诺须与仓库实际能力一致。组委会同时给出 `Milky2018/abc2midi`（开启 `moon check --deny-warn`、`moon fmt`、`moon test --target all` 与 `moon test --target all --release`）作为 70 分基准参照。 |
| 3. 官方季度评选标准（11 月至次年 1 月赛季度） | 报名时勾选参加季度评选并通过月度验收的项目进入季度奖池，按工程深度与实现强度（25 分）、技术贡献与攻关（25 分）、生态增量（25 分）、开发与验证能力（25 分）综合评审。 |
| 4. 根据软件工程经验制定的额外自查规范 | 采用官方最新发布的工具链 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9` 执行四后端（`native`、`js`、`wasm-gc`、`wasm`）Debug / Release 构建与测试（118 项测试 × 4 后端）及 7 个跨后端示例、17 子命令 Native Release CLI 冒烟、259 + 28 组独立穷举对拍、Z3 `4.15.4` 公开板数据对照、MIT `LICENSE` SHA-256 校验、Mooncakes `0.3.0` 正式发布与干净环境消费者安装复验。 |
| 5. 尚未获得官方确认的规则 | 飞书报名表后台归档状态由参赛者在飞书与赛事群最终核实（审核通过的选手在 12 月 31 日 23:59 验收前无需再提交额外表格）。 |

参考资料包括 [十二月赛专题页](https://moonbitlang.github.io/Hackathon2026/events/2026-12/)、[现行飞书章程](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd)、[官方飞书报名表](https://bxup9uklfcb.feishu.cn/share/base/form/shrcnWUMlgpbwHaXgzV7HmNhNhg)、[MoonBit 包管理文档](https://docs.moonbitlang.com/en/stable/toolchain/moon/package-manage-tour.html) 与 [Mooncakes 注册表](https://mooncakes.io/)。
