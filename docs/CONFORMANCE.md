# 输入格式与验收追踪

MoonFeederShift 使用自定义的 schema 1 定义单条供料架和已排序的工单。JSON 文本使用 IETF RFC 8259（2017 年 12 月）的语法规则。槽位、锁定、成本和工单语义由项目的[输入模型](MODEL.md)定义。用户输入提供实物供料器与允许位置，机器通信、贴装坐标、Gerber 与 IPC 交换格式不属于此模型，也不构成申报能力。[RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html)

## 适用规则

| 规范 | 要求与性质 | 实现 | 检查 | 状态 |
| --- | --- | --- | --- | --- |
| RFC 8259 §2–§5 | JSON 语法由标准库解析。schema 1 强制顶层对象、已知字段、数组上限，采用 §4 建议的键名唯一性 | `wire.mbt`、`wire_traits.mbt` | `wire_wbtest.mbt`、`boundary_test.mbt` | PASS |
| RFC 8259 §6 | JSON 解析遵循语法。schema 1 仅接受十进制整数词法且值须位于 `Int32` 范围，拒绝小数、指数和溢出 | `wire.mbt` | `wire_wbtest.mbt`、`boundary_test.mbt` | PASS |
| RFC 8259 §7–§8、§10 | CLI 以 UTF-8 严格解码。按 §8.1 允许忽略文件开头的一个 BOM，JSON 输出不加 BOM。ID 限 ASCII 属于 schema 1 约束 | `cmd/shift/main.mbt`、`model.mbt` | `scripts/smoke.py`、`boundary_test.mbt` | PASS |
| RFC 8259 §9 | 解析器允许设定资源限制。项目限制输入字节或代码单元、容器深度和数组元素数 | `wire_depth.mbt`、`wire.mbt`、`cmd/shift/main.mbt` | `compat_wbtest.mbt`、`wire_wbtest.mbt`、`scripts/smoke.py` | PASS |
| 机器控制、EDA 格式 | 程序输入为人工或外部系统提供的 schema 1，输出离线清单 | `docs/MODEL.md` | 按申报边界核对 | NOT APPLICABLE |

这些检查针对 schema 1 的输入与输出。JSON 的语法和底层编码由对应版本的 MoonBit core 提供，结构化 `FromJson` 方法只做类型转换。用户入口 `decode_shift` 与 `decode_plan` 负责完整的输入规则，执行动作前用 `verify` 核对清单。RFC 8259 附录示例不直接满足项目的业务 schema。

## 对外能力与验证入口

| 要求 | 公开入口和实现位置 | 验收证据 | 状态 |
| --- | --- | --- | --- |
| R1 初始供料架合法，包含闭区间端点、禁用槽、固定和可移动部件 | `validate`、`decode_shift`，`model.mbt`、`wire.mbt` | `boundary_test.mbt` 验证 1、64 槽及宽度 2 起点 63，拒绝相邻越界起点和重复项 | PASS |
| R2 固定工单顺序下计算最小拆装权重，明确搜索上限 | `solve`、`arrangements`，`solve.mbt`、`patterns.mbt` | `solve_wbtest.mbt`、`patterns_wbtest.mbt`、`scripts/oracle.py` | PASS |
| R3 可行快速排位、逐单基线、区分不可行与额度耗尽 | `quick`、`greedy`、`greedy_outcome`，`quick.mbt`、`change.mbt` | `boundary_test.mbt`、`quick_wbtest.mbt`、`scripts/oracle.py` | PASS |
| R4 冲突供料器子集可独立核验 | `diagnose`，`diagnose.mbt` | `diagnose_wbtest.mbt`、`scripts/oracle.py` 移除任一冲突项后独立复算 | PASS |
| R5 手工或生成动作单可重放核查，核算每步和总成本 | `encode_plan`、`decode_plan`、`verify`，`wire.mbt`、`verify.mbt` | `verify_wbtest.mbt`、`boundary_test.mbt`、`scripts/smoke.py` | PASS |
| R6 CLI 文件、操作单、诊断、结果及返回状态 | `cmd/shift/main.mbt` | `scripts/smoke.py` 与 `scripts/oracle.py` | PASS |
| R7 其他后端调用同一库并实际运行序列化与回放 | `examples/api_plan/main.mbt` | `scripts/acceptance.py` 分别执行四后端的编译、测试和运行验证 | PASS |

权重范围为 1 至 100,000，单步最多 64 个动作，64 个工单下验证器的总和上界为 409,600,000，落在有符号 32 位整数范围内。穷举脚本另运行 64 槽、32 只供料器、64 道工单交替切换的案例。
