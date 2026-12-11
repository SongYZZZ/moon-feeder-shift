# MoonFeederShift 项目申报书

**1、项目名称**　MoonFeederShift，贴片机供料器换线规划与校验工具。

**参赛者**　宋永振（SongYZZZ）

**GitHub**　<https://github.com/SongYZZZ/moon-feeder-shift>

**2、项目简介**　多品种、小批量贴装常要连续换线。项目用 MoonBit 读取供料架初始状态和固定工单顺序，生成每单前需要拆装的供料器、操作顺序和槽位，并独立回放动作单。

**3、项目方向与通用性**　制造工程基础工具。通过 JSON 描述一条供料架、禁用槽、多槽宽度、可装位置、锁定供料器和拆装权重，提供可复用的 MoonBit 库和离线命令行。

**4、三个使用场景**

- **规划两款板的连续换线。** 工艺员从 OpenPnP 样板提取必贴元件，录入设定的 18 槽供料架和 4 道工单。`solve` 将一只共享供料器排到第 4 槽，为下一单的宽连接器保留第 1 至 2 槽。本地复验的拆装权重为 48，逐单贪心为 53，Z3 独立求解也得到 48。
- **核对现场修改的动作单。** 线长对四工单样例生成拆装清单后，使用 `verify` 检查编辑结果。原单复算成本为 27。若漏掉卸下二极管供料器的操作，回放会定位第三单第 2 个动作和被占用的第 5 槽。
- **定位新工单无法装料的原因。** 工艺员录入两只宽供料器与其他必需物料，运行 `diagnose`。冲突样例把问题缩小到 `USB-A` 与 `USB-C`，可据此检查两者的允许起始槽。

**5、核心功能**　校验供料架和工单，在搜索限额内求解最小拆装成本，并提供快速排位、逐单贪心、冲突诊断、动作单回放和文本导出。已发布的 `0.1.2` 能区分无解、超限和输入错误，四个后端各通过 38 项测试，259 个小规模案例的独立枚举结果一致。

**6、项目性质**　原创 MoonBit 项目，采用 MIT 许可证。

**7、来源说明**　供料架模型、算法和数据格式为独立实现。公开案例的元件需求取自 OpenPnP 的 `EAT001` 和 `pnp-test` 板文件。槽位和拆装权重为实验设定。[OpenPnP 样板](https://github.com/openpnp/openpnp/tree/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c/samples)

**8、GitHub 仓库**　公开默认分支为 `main`，截至 `v0.1.2` 共 21 次开发和验证提交。[项目仓库](https://github.com/SongYZZZ/moon-feeder-shift) · [GitHub 发布](https://github.com/SongYZZZ/moon-feeder-shift/releases/tag/v0.1.2) · [Mooncakes 0.1.2](https://mooncakes.io/docs/SongYZZZ/moon-feeder-shift%400.1.2)
