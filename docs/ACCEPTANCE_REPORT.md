# MoonFeederShift 终审报告

**NOT READY**。2026 年 12 月 11 日，本地 `0.1.2` 已通过本报告所列的测试。公开 GitHub 与 Mooncakes 仍提供 `0.1.1`。公开版可安装运行，但在 `greedy` 接收合法无解工单时返回输入错误码。修复已进入候选版，候选提交的远程 CI、公开包和从注册表安装候选版的证据尚未形成。

| 核对对象 | 已核验的对应版本 |
| --- | --- |
| 本地候选源码 | `d171f401081905998966ab1d2dba9a231256d896`，`0.1.2`，含 18 次提交 |
| 公共仓库 | `SongYZZZ/moon-feeder-shift`，公开默认分支 `main`，匿名克隆 HEAD 为 `66ab63b95d6b3c7fb6652f6e6096e8f4334b61ff` |
| 已发布源码与包 | GitHub `v0.1.1` 指向 `4aeb8bdbaf870634eb0124e77469efcba2b10e05`，Mooncakes `SongYZZZ/moon-feeder-shift@0.1.1` |

## 规则、范围和生态

本月按 12 月 11 日更新指南核对。报名及验收截止为北京时间 12 月 31 日 23:59，个人每月最多 3 个项目，每月激励和完成支持各最多按 1 个项目计。新项目可零提交申报，验收仍要有真实交付。用户贴过的旧表单包含 10 次提交字段。专属验收通知和报名状态由参赛者核实。[本期规则](DECEMBER_RULES.md)

工具面向工艺员和线长，给定单架和固定工单顺序，求解带宽度、锁定、禁槽及装卸权重的变更清单，并独立回放。Mooncakes 与 GitHub 公开检索未找到同范围的其他 MoonBit 项目。可见的相邻项目 MoonPlacement 用于坐标及 Gerber 核对。OpenPnP 的公开板文件用于外部案例，Z3 用于独立证明最优性。[生态检索](NOVELTY.md) · [案例与实验](CASE_STUDY.md)

## 验收证据

| 检查项 | 实际证据 | 状态 |
| --- | --- | --- |
| 作品与账号链接 | 匿名 HTTPS 克隆得到公开 `main`，`moon.mod`、申报资料及发布地址同指 `SongYZZZ/moon-feeder-shift`。仓库许可识别为 MIT。 | PASS |
| 赛期工作与实现范围 | 候选提交包含 18 次提交，核心规划和回放均为 MoonBit。发布归档统计 1,235 行实现与示例、360 行测试，排除空行和注释。Native CLI 通过清单引用 I/O 和退出码依赖。 | PASS |
| 标准符合性与参赛功能 | schema 1 按项目模型逐条追踪，JSON 使用 RFC 8259 的适用语义。`solve`、`quick`、`greedy`、`diagnose`、`verify` 与 `sheet` 均经正常入口验证。 | PASS |
| 工具链 | Windows x64，Intel Core i7-14650HX，Node.js 24.16.0，Python 3.13.12。主验收用 moon `0.1.20261126`、moonc 和 core `1.0.0-rc1+3c0520448`。兼容复验用 moon `0.1.20261020`、moonc 和 core `0.10.16+b1a0e846e`。 | PASS |
| 默认检查与四后端 | 两个全新本地克隆均通过默认 `moon check/build/test` 与格式检查。Native、JS、Wasm GC、Wasm 的严格检查、Debug 与 Release 构建、38 项测试和 API 示例分别通过。RC1 的 `moon info` 生成接口无差异。 | PASS |
| CLI 正反向路径 | 逐个实际执行帮助、版本、求解、快速排位、贪心、回放、文本清单及诊断。README 的 6 条 Native 场景命令退出码依次为 `0, 0, 0, 0, 0, 1`，最后一条按契约报告无解。 | PASS |
| 独立测试和边界 | 259 次穷举对照，65 个可行、194 个无解。测试最右合法槽、紧邻非法槽、溢出、UTF-8、空及截断输入、重复项、错序及成本篡改。64 槽、32 供料器和 64 工单边界回放通过。 | PASS |
| 成熟基线与性能 | Z3 4.15.4 与三个回归输入及 OpenPnP 两块样板输入一致。样板权重 48，逐单贪心 53。冷克隆 Native Release 重复 9 次的 CLI 中位 28.856 ms、最大 52.019 ms。 | PASS |
| 许可与依赖 | MIT 许可正文与 SPDX 模板相符，保留本项目版权行。核心依赖匹配工具链，CLI 的 `async@0.21.2`、`x@0.5.1` 为 Apache-2.0，清单引用，未打包上游代码。OpenPnP 原始夹具和 Z3 均由验证环境独立获取。 | PASS |
| 已发布版可复现 | 公共 `main` 的 CI 成功。基于匿名克隆以 RC1 实跑四后端各 34 项测试、CLI 和穷举。注册表下载 `0.1.1` 与发布提交的 31 个文件逐字节一致，独立消费者四后端均执行求解和回放。 | PASS |
| 候选归档 | RC1 洁净克隆生成 36 个文件，与 `d171f40` 逐字节一致。许可证和第三方来源文件在包内。SHA-256 为 `c72aeda301d241b39df4dafec245b0bd247181250e8d1c877ed6bc64ea40035b`。 | PASS |
| 现行公共版 `greedy` 回归 | 对 `conflict.json` 使用正式 `0.1.1` 得到退出码 `2` 和不含工单上下文的输入错误。候选版按结果返回 `1` 与无解状态，达到目录上限时返回 `3`。 | FAIL |
| 候选版 GitHub CI 与 Internet 冷克隆 | 新工作流锁定 RC1 并加入端到端、许可及打包门禁。候选版已从本地提交冷克隆，公开仓库尚无候选提交对应的 CI。 | UNVERIFIED |
| 候选版通过 Mooncakes 安装 | 精确版本 `0.1.2` 的注册表归档 URL 返回 HTTP 404，已核验的线上安装版本为 `0.1.1`。 | FAIL |
| 正式申报承诺与赛事资格 | 已核对仓库所存旧稿中的功能、名称和链接，补齐供本人更新正式正文的资料。飞书实际记录及专属组委会通知未提供。 | UNVERIFIED |
| 上机控制与产线试验 | 项目范围为离线供料架模型，输入采用公开板数据和明确标注的槽位及权重，验收不覆盖机器驱动或实测换线时间。 | NOT APPLICABLE |

Windows 构建出现来自 `moonbitlang/async` 的 `C4005 EINVAL` 宏重复声明告警，C 编译和结果验证均继续成功。0.10.16 与 RC1 的接口打印形式不同。仓库以 RC1 的 `moon info` 输出作为比较基准。早期冷克隆曾因 Windows Git 换行转换未通过格式检查，已用仓库 `.gitattributes` 固定文本换行；新克隆重新通过。

## 复现与归档

```sh
moon update
python scripts/acceptance.py --include-default
python scripts/reference.py --exe _build/native/release/build/cmd/shift/shift.exe --report _build/reference.json
```

用脚本 `--compiler 0.10.16+b1a0e846e` 可复验次要工具链。两次矩阵均记录 29 条命令的退出码 0 和 1 项归档检查通过。完整命令和退出码见[主工具链记录](<D:/Dev/Temp/moon-acceptance-20261211-72a8ad30/candidate-rc1-d171f40.json>)和[兼容工具链记录](<D:/Dev/Temp/moon-acceptance-20261211-72a8ad30/candidate-016-d171f40.json>)。公开 0.1.1 包 SHA-256 为 `b25dfb7ca3496773674de4fc69f921ff2875d441ccb6a5497713f1a0f163a75f`。[公开仓库 CI](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/47129385407) · [Mooncakes 0.1.1](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift%400.1.1)

正式验收前，0.1.2 须完成公开仓库 CI、对应提交发布和独立注册表安装验证。申报正文的版本与证据需和实际提交的作品对应。[本人撰写用事实底稿](APPLICATION_FACTS.md)
