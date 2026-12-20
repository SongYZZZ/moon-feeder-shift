# MoonFeederShift

MoonFeederShift 是一个用于 SMT 小批量生产的离线换线工具。输入一条供料架的初始状态和已排好的工单，输出每单之前的拆装顺序、安装后的槽位和成本。工程师可以独立回放机器生成或人工编辑的动作单，定位第一次冲突。

## 运行示例

源码验收使用官方最新稳定工具链 MoonBit `1.0.0-rc2+ca74ebe6d`（同时兼容 `1.0.0-rc1+3c0520448`）及同版 core。CLI 运行在 Native 后端，核心库另在 JS、Wasm GC 和 Wasm 上执行测试。

```sh
moon update
moon run cmd/shift -- solve examples/lookahead.json
moon run cmd/shift -- greedy examples/lookahead.json
moon run cmd/shift -- solve examples/short-run.json > plan.json
moon run cmd/shift -- verify examples/short-run.json plan.json
moon run cmd/shift -- sheet examples/short-run.json plan.json
moon run cmd/shift -- diagnose examples/conflict.json panel-io
```

双工单样例的全序列最小成本为 6，逐单贪心为 11。四工单样例的回放成本为 27，最后一单复用在位的供料器。冲突样例会返回 `USB-A` 与 `USB-C` 的共同占位冲突。所有成本以输入权重为单位。CLI 读取 UTF-8 文件，接受文件开头的 UTF-8 BOM。示例中的输出重定向在 Bash 或 PowerShell 7 中运行。

| 命令 | 输出 |
| --- | --- |
| `solve SHIFT [BUDGET]` | 在给定搜索上限内求固定顺序的最小总成本，成功时写出 JSON 动作单 |
| `quick SHIFT [BUDGET]` | 优先保留在位、优先使用空槽，搜索首个可行摆法并生成动作单 |
| `greedy SHIFT` | 逐单比较所有必需供料器的可行摆法，选择本次拆装成本最低的一种 |
| `verify SHIFT PLAN` | 从初始状态回放全部动作，输出复算总成本或首个错误 |
| `sheet SHIFT PLAN` | 回放校验通过后打印按工单分组的文本操作清单 |
| `diagnose SHIFT JOB [BUDGET]` | 给出该工单的可行性或冲突供料器，并标明冲突集是否已经逐项缩减 |

退出码 `0` 表示成功，`1` 表示已证实无可行摆法或动作单未通过回放，`2` 表示输入、文件或用法错误，`3` 表示有界搜索达到上限。接口和数据字段见 [模型说明](https://github.com/SongYZZZ/moon-feeder-shift/blob/main/docs/MODEL.md)。

## 安装已发布版本

```sh
moon add SongYZZZ/moon-feeder-shift@0.1.4
```

在 `moon.pkg` 的 `import` 中加入 `"SongYZZZ/moon-feeder-shift" @shift`。用 `@shift.decode_shift` 读取 schema 1，调用 `@shift.solve` 或 `@shift.quick`，取得 `Outcome.plan` 后用 `@shift.encode_plan` 序列化。`@shift.verify` 也可直接接收 `@shift.decode_plan` 读取的第三方动作单。核心库依赖 MoonBit core。Native CLI 使用 `moonbitlang/async` 和 `moonbitlang/x`。

## 验证

从公开仓库克隆源码后，可以复跑验收脚本。命令行只面向 Native。库示例可以在 Native、JS、Wasm GC 和 Wasm 运行，输出两道工单的最小权重以及独立回放结果。

~~~sh
moon run --target wasm-gc examples/api_plan
python scripts/acceptance.py --include-default
~~~

验收脚本使用 Python 3，JS 后端需要 Node.js。它检查格式和公开接口，分别执行四后端的 Debug 和 Release 构建、测试与 API 示例，并运行 Native CLI 冒烟和独立枚举对照。命令退出码写入忽略的构建目录 _build/acceptance.json。


仓库提供三个定向回归样例及公开贴装数据的换线实验。实验使用 OpenPnP 的两份开源板文件，18 槽四工单的最优权重为 48，与 Z3 对照一致。供料器编号、可用槽位和权重由使用方输入，动作单供人工复核。[公开数据案例](https://github.com/SongYZZZ/moon-feeder-shift/blob/main/docs/CASE_STUDY.md) · [符合性矩阵](https://github.com/SongYZZZ/moon-feeder-shift/blob/main/docs/CONFORMANCE.md) · [终审验收报告](https://github.com/SongYZZZ/moon-feeder-shift/blob/main/docs/ACCEPTANCE_REPORT.md) · [第三方来源](THIRD_PARTY_NOTICES.md) · [MIT 许可证](LICENSE)
