# MoonFeederShift 0.1.1 终审自查

> 此页记录 2026 年 12 月 3 日的 0.1.1 验收。现行发布版本为 0.1.2，12 月 11 日的报告包含发布提交、远程 CI、公开归档与新模块安装验证。[最新终审报告](ACCEPTANCE_REPORT.md) · [申报核对资料](APPLICATION_FACTS.md)

2026-12-03 核对了申报书、GitHub 发布标记 `v0.1.1` 和 Mooncakes 包 `SongYZZZ/moon-feeder-shift@0.1.1`。申报书所列功能均有实际实现和复现记录，工程自查通过。验收范围是单条供料架、固定工单顺序与预先指定的供料器。验证覆盖合成清单和主机运行。

## 申报与选题

- 依据十二月赛事主页和报名表，申报书使用一页 Markdown，覆盖八项内容与三个完整场景。公开默认分支为 `main`，发布提交 `4aeb8bd` 包含 13 次实质开发提交，满足至少 10 次有效提交的要求。官网将具体报名与验收日期交由官方通知确定。[十二月赛事主页](https://moonbitlang.github.io/Hackathon2026/) · [官方飞书报名表](https://bxup9uklfcb.feishu.cn/share/base/form/shrcnWUMlgpbwHaXgzV7HmNhNhg)
- 逐项执行 `osc2026-guide` 的终审检查。已安装内容与上游当前树 `7cc68879a835210524d9c5537ba45993d8aaec38` 一致。[终审指南](https://github.com/Milky2018/osc2026-guide)
- 公开索引中未发现同范围的 MoonBit 项目。MoonPlacement 核对贴装坐标和焊盘，MoonFeederShift 求解供料架随工单变化的槽位和拆装动作。十一月项目 MoonArenaPlan 的仓库、模型与实现独立。[检索记录](NOVELTY.md)

## 申报功能与复现结果

| 功能 | 样例与核验结果 |
| --- | --- |
| 全序列求解与逐单基线 | `lookahead.json` 的最小成本为 6，逐单贪心为 11。计量单位为清单权重。 |
| 动作单回放与文本清单 | `short-run.json` 回放总成本为 27，最后一单无额外拆装。删掉卸下二极管供料器的动作，报告第三单第 2 个动作占用了第 5 槽。 |
| 诊断无解工单 | `conflict.json` 的共同冲突为 `USB-A` 和 `USB-C`。移除任一要求后都能摆放。达到搜索额度时单独报告 `limit`。 |
| 快速可行排位 | 在八个供料器、八个任意槽位的边界案例中，`solve` 达到摆法上限，`quick` 生成了经独立回放的可行计划。 |

## 验证与发布

- Windows 主机分别使用 moonc `0.10.16+b1a0e846e` 和 `1.0.0-rc1+3c0520448` 及匹配的 core。两套工具链均通过 `moon fmt --check`、`moon check --target all --deny-warn`、`moon test --target all --deny-warn` 和 `moon build --release --deny-warn`，Native、JS、Wasm GC 和 Wasm 各 34 项测试。Windows 构建时，`moonbitlang/async` 的 C 文件有 `EINVAL` 宏重定义告警，构建和测试均完成。[发布提交的持续集成](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/47127602753)
- 两套工具链均运行 `scripts/smoke.py` 和 `scripts/oracle.py`。穷举程序枚举所有合法在架状态，也覆盖提前装料等可能动作，核对了 259 个小规模案例，其中 65 个可行，194 个无解。可行计划均独立回放，冲突子集逐项缩减结果一致。另通过 64 槽、32 个供料器、64 道工单的成本边界案例和八槽密集案例。
- 从独立模块在线安装 `0.1.1`，两套工具链、四后端均通过求解、序列化、回放和诊断的消费端测试。发布归档中 31 个文件与 `4aeb8bd` 逐字节一致。归档 SHA-256 为 `b25dfb7ca3496773674de4fc69f921ff2875d441ccb6a5497713f1a0f163a75f`。[Mooncakes 0.1.1](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift%400.1.1) · [GitHub 发布](https://github.com/SongYZZZ/moon-feeder-shift/releases/tag/v0.1.1)
- 包名使用 `SongYZZZ` 命名空间，版本采用 SemVer，`moon.mod` 声明公开仓库、README 和 MIT 许可证。包内含源码、接口、测试与样例。运行时依赖通过清单引用，CLI 使用的 `moonbitlang/async` 和 `moonbitlang/x` 声明 Apache-2.0。源码包统计为实现 1,172 行、测试 267 行，统计时排除空行和注释行。[MoonBit 发布文档](https://docs.moonbitlang.com/en/latest/toolchain/moon/package-manage-tour.html)

[申报核对资料](APPLICATION_FACTS.md) · [输入模型和算法上限](MODEL.md) · [复现命令](../README.md)
