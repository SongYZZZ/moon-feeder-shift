# MoonFeederShift 终审报告

**READY**。2026 年 12 月 11 日，MoonFeederShift `0.1.2` 的内部技术验收通过，可进入人工提交复核。已公开发布，已从新项目安装复验，报名和组委会验收状态以赛事记录为准。

| 核对对象 | 已核验的对应版本 |
| --- | --- |
| 发布提交 | `81392cfb502cff66a5b89719b90820b8f309d68e`，`0.1.2`，截至此版本共 21 次开发和验证提交 |
| 公开 GitHub | `SongYZZZ/moon-feeder-shift`，默认分支 `main`。匿名克隆发布前的默认分支和发布后的 `v0.1.2` 均得到同一提交。[GitHub 发布](https://github.com/SongYZZZ/moon-feeder-shift/releases/tag/v0.1.2) |
| 公开 Mooncakes | `SongYZZZ/moon-feeder-shift@0.1.2`，源码归档共 36 个文件。SHA-256 为 `f71f05354521b8e11c3c0537d846e51046a8ce480cee707b66132dcb3038a8b8`。[包文档](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift%400.1.2) · [公开归档](https://download.mooncakes.io/user/SongYZZZ%2Fmoon-feeder-shift%2F0.1.2.zip) |

## 规则、范围和生态

本月按 12 月 11 日更新指南核对。报名及验收截止为北京时间 12 月 31 日 23:59，个人每月最多 3 个项目，每月激励和完成支持各最多按 1 个项目计。新项目可零提交申报，验收须有真实交付。早前提供的表单包含 10 次提交字段。编译复验采用 RC1，赛事规则与项目专属通知的适用状态见核查记录。[本期规则](DECEMBER_RULES.md)

工具面向工艺员和线长，给定单架和固定工单顺序，求解带宽度、锁定、禁槽及装卸权重的变更清单，并独立回放。Mooncakes 与 GitHub 公开检索未找到同范围的其他 MoonBit 项目。可见的相邻项目 MoonPlacement 用于坐标及 Gerber 核对。OpenPnP 的公开板文件用于外部案例，Z3 用于独立证明最优性。[生态检索](NOVELTY.md) · [案例与实验](CASE_STUDY.md)

## 验收证据

| 检查项 | 实际证据 | 状态 |
| --- | --- | --- |
| 作品与公开链接 | 关闭 Git 认证后从公开仓库克隆并核对标签。`moon.mod`、申报资料和两个发布地址均指向 `SongYZZZ/moon-feeder-shift`。GitHub 识别为 MIT。[项目仓库](https://github.com/SongYZZZ/moon-feeder-shift) | PASS |
| 赛期工作与实现范围 | 发布提交保留真实开发、测试、修复和文档记录。核心规划和回放均为 MoonBit。Native CLI 通过公开依赖处理 I/O 和进程退出状态。[提交记录](https://github.com/SongYZZZ/moon-feeder-shift/commits/v0.1.2/) | PASS |
| 标准与功能追踪 | 对项目自定义 schema 1 逐项跟踪，核对 RFC 8259 的适用规则、核心功能实现及正常入口。单架、固定工单顺序及搜索上限见项目模型。[符合性矩阵](CONFORMANCE.md) · [模型](MODEL.md) | PASS |
| 工具链与依赖 | 本地 Windows x64、Intel Core i7-14650HX、Node.js 24.16.0、Python 3.13.12。主验收与 Ubuntu CI 使用 moon `0.1.20261126`、moonc 和 core `1.0.0-rc1+3c0520448`，次要验证用 moon `0.1.20261020`、moonc 和 core `0.10.16+b1a0e846e`。CLI 固定使用 `async@0.21.2` 和 `x@0.5.1`。[依赖声明](../moon.mod) | PASS |
| 默认检查与四后端 | 默认 `moon check`、`moon build`、`moon test`、格式检查通过。Native、JS、Wasm GC、Wasm 分别通过严格检查、Debug 和 Release 构建、38 项测试及 API 运行。RC1 的 `moon info` 与提交中的接口文件一致。[发布 CI](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/48738762922) | PASS |
| CLI 正反向路径 | 逐个实际执行帮助、版本、求解、快速排位、贪心、回放、动作单及诊断。README 的六条 Native 场景命令退出码依次为 `0, 0, 0, 0, 0, 1`。已发布版 `greedy` 对合法的无解清单返回 `1` 并带工单信息，输入错误返回 `2`，摆法枚举达到上限返回 `3`。[CLI 检查](../scripts/smoke.py) | PASS |
| 独立测试和边界 | 固定种子 `20261203`，259 个案例的穷举对照一致，65 个可行、194 个无解。验证两端合法槽位、相邻越界、整数溢出、UTF-8、空及截断输入、重复字段、动作错序和成本篡改。64 槽、32 个供料器、64 工单的边界回放通过。[独立枚举](../scripts/oracle.py) · [API 边界测试](../boundary_test.mbt) | PASS |
| 成熟基线与性能 | Z3 4.15.4 对三个回归输入和 OpenPnP 样板输入得出相同结果。Windows 冷克隆的 Native Release 对样板清单重复执行 9 次，CLI 中位 28.010 ms，最大 48.147 ms。Linux CI 和 Windows 均得到最优权重 48、贪心 53。[案例和测量方法](CASE_STUDY.md) | PASS |
| 许可与第三方来源 | MIT 正文与 SPDX 模板核对，GitHub 识别、模块元数据与包内许可一致。`async`、`x` 和 core 通过工具链或公开清单取得。OpenPnP 原始夹具和 Z3 由验证环境独立获取，包内保留第三方来源说明。[许可](../LICENSE) · [第三方来源](../THIRD_PARTY_NOTICES.md) | PASS |
| GitHub CI、冷启动 | 外部 Ubuntu 验证在发布提交完成，保留命令退出码和 Z3 的 JSON 结果。Windows 同一源码匿名冷克隆通过完整脚本。首轮 CI 的 OpenPnP API 限流通过固定提交原始地址修复，原始文件的 SHA-256 校验继续执行。[首轮 CI](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/48738026179) · [发布 CI](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/48738762922) | PASS |
| Mooncakes 发布包与安装 | 无凭据的新模块使用 `moon add` 从注册表下载精确版本。Native、JS、Wasm GC、Wasm 的 Release 均输出最优 6、贪心 11、回放通过与无解工单 `io`。从公开归档提取源码重建 Native CLI，版本为 `0.1.2`，CLI 冒烟通过。HTTP 下载、包管理器缓存、预检包及安装目录中 36 个文件与发布提交逐字节一致。[注册表包](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift%400.1.2) | PASS |
| 仓库申报信息 | 已核对作者、GitHub 地址、公开发布版本、功能及三个场景，场景中的输入、结果和范围均可追溯。[申报书](APPLICATION.md) · [申报核对资料](APPLICATION_FACTS.md) | PASS |
| 赛事实际记录 | 飞书报名状态及该作品专属的组委会验收意见需查阅赛事实际记录。[本期规则](DECEMBER_RULES.md) | UNVERIFIED |
| 设备控制与工时测量 | 离线供料架模型使用实物需求数据及标明的模拟架型和权重，交付范围为计划与人工复核。[案例](CASE_STUDY.md) | NOT APPLICABLE |

Windows 原生构建记录了 `moonbitlang/async` 的 `C4005 EINVAL` 宏重定义告警，构建和运行退出码均符合预期。0.10.16 的 `moon info` 会生成该工具链的 JSON 类型签名，逐字节比较的退出码为 `1`。兼容矩阵的命令和 API 运行均通过，仓库保留 RC1 生成的签名。新克隆使用 `.gitattributes` 固定文本换行，格式检查通过。0.1.1 的 `greedy` 曾将合法无解归为输入错误，从注册表安装的 0.1.2 已通过对应回归检查。[0.1.1 历史记录](FINAL_REVIEW.md)

## 复现与归档

```sh
git clone --depth 1 --branch v0.1.2 https://github.com/SongYZZZ/moon-feeder-shift.git
cd moon-feeder-shift
moon update
python scripts/acceptance.py --include-default
python -m pip install z3-solver==4.15.4.0
python scripts/reference.py --exe _build/native/release/build/cmd/shift/shift.exe --report _build/reference.json
git diff --exit-code -- '*.mbti'
```

主次工具链的脚本均记录 29 条退出码为 `0` 的命令和 1 项归档检查。兼容复验可在另一份克隆中执行 `python scripts/acceptance.py --include-default --compiler 0.10.16+b1a0e846e`。发布 CI 的 `acceptance-results` 提供 `acceptance.json` 与 `reference.json`，分别记录实际命令、退出码、模型输入和对照结果。[发布 CI 与产物](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/48738762922)

注册表复验可在新的 MoonBit 模块中执行 `moon add SongYZZZ/moon-feeder-shift@0.1.2`，使用与仓库 API 示例相同的包导入和入口，分别以 `moon run --release --deny-warn --target <后端> .` 执行。归档可以直接下载并以 `git show v0.1.2:<文件路径>` 取得对应 Git 内容进行逐字节比较。[安装示例](../README.md#安装已发布版本) · [API 示例](../examples/api_plan/main.mbt) · [公开归档](https://download.mooncakes.io/user/SongYZZZ%2Fmoon-feeder-shift%2F0.1.2.zip)
