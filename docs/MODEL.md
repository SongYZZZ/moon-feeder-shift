# 输入、成本与验证规约（`docs/MODEL.md`）

## 1. 工单清单（`Shift`，`schema = 1`）

输入为 UTF-8 JSON，顶层字段全部必填。CLI 采用 UTF-8 严格解码，读取文件时接受开头的单个 UTF-8 BOM。

| 字段 | 含义 |
| --- | --- |
| `schema` | 固定为整数 `1` |
| `slots` | 单条供料架（或左右双台车合计）的槽位数，`1..64`，编号从 `1` 起 |
| `blocked` | 禁用槽位数组，允许为空，元素位于 `1..slots` 且不重复 |
| `feeders` | `1..32` 个实物供料器定义 |
| `initial` | 按 `feeders` 顺序列出初始起始槽，`0` 表示未装架 |
| `jobs` | `1..64` 个工单定义，顺序即默认加工顺序 |

每个供料器包含 `id`、`width`、`starts`、`load`、`unload`、`locked`：`width` 为连续占用槽数；`starts` 为空时允许任意几何合法起始槽 `[1, slots - width + 1]`；`load` 与 `unload` 为 `1..100000` 的正整数权重；`locked` 为 `true` 时供料器必须初始在架，且所有工单保持原槽不动。标识符区分大小写，允许 `1..48` 个 ASCII 字符 `[A-Za-z0-9_.-]`。解码严格拒绝重复键、未知字段、越界整数、浮点词法、超过 `16` 层容器嵌套或超过 `1,048,576` 代码单元／字节的输入。

## 2. 动作单（`Plan`，`schema = 1`）与独立回放

动作单包含 `schema`、`steps` 和 `cost`。每个 `step` 包含 `job`、`positions`、`actions` 和 `cost`；每条动作 `action` 包含 `kind`（`load` 或 `unload`）、`feeder` 和 `slot`。换槽计一次卸料加一次装料；目标函数为全部工单开始前的拆装权重之和，末尾不清架。

`verify` 从初始供料架拷贝出发独立回放全部动作（单步上限 `64` 条），核验工单顺序、未知／锁定供料器、卸料槽一致性、重复上料、允许起始槽、禁槽与占槽冲突、必贴件齐全、在架数组与累计权重，通过时返回 `cost`，违规时返回首个 `1-based` `(step, action, code)`。

## 3. 核心规划、排程、分区、接料与修复算法

- **全序列最优动态规划（`solve`）**：枚举各工单必需供料器无冲突摆法（单工单上限 `4,096`），结合空闲供料器无冲突保留性质（`retain`）去重状态（总状态上限 `50,000`，搜索预算 `1..2,000,000`），预算内返回全局最优 `"optimal"`，无解返回 `"infeasible"`，触顶返回 `"limit"`。
- **快速排位（`quick`）与逐单贪心（`greedy_outcome` / `greedy`）**：`quick` 按原槽优先、空槽次之快速搜索首个可行解；`greedy_outcome` 逐单最小化当步切换权重并严格区分 `"infeasible"` 与 `"limit"`。
- **加权 KTNS 前瞻启发式（`ktns`）**：预计算每只供料器的下次使用工单距离与后续工单对各槽位的稀缺度竞争压力，采用 `Int64` 防溢出评分避开后续宽连接器高竞争槽位，满架腾退时优先淘汰最远未来或不再使用的低权重空闲件，适用密集多槽场景。
- **先后约束批次排序（`optimize_sequence` / `sequence_shift`）**：接受工单先后有向无环图（如双面板 `Top -> Bottom`，由 Kahn 拓扑算法拒绝未知工单、自环、重复边与环路）。`optimize_sequence` 在 `1..12` 道工单内基于精确货架 DP 层与离架必贴件装料下界求全局最优顺序；`sequence_shift` 覆盖完整 `1..64` 工单闭区间，对 `13..64` 单或密集架自动执行拓扑加权重叠构造与保序交换／重定位局部搜索。
- **班次中途故障修复（`repair_plan`）**：当第 `from_step`（`1..m`）单开始前突发新增卡滞槽位 `newly_blocked` 时，保持已执行的 `1..<from_step` 前缀步骤不变，强制卸载覆盖故障槽的非锁定供料器（若命中锁定供料器则判定 `"infeasible"`），并对后缀工单按「最小物理装卸权重优先、相对原计划槽位扰动数最小次之」做字典序精确重排。
- **零内部换料产品族聚类（`cluster_families`）**：利用联合需求单调性对连续工单区间执行双目标动态规划，求最少换线批次（Family Count）及对应最低总装卸权重，使每个产品族内部除首单外全部实现 `0` 拆装动作。
- **左右双供料台车防跨缝物理分区（`plan_bank_split`）**：针对由左台车（`1..left_slots`）与右台车（`left_slots+1..slots`）拼成的一体化供料槽位，禁止任何多槽供料器跨越台车物理接缝（若锁定件跨缝则直接判定 `"infeasible"`，若初始非锁定件跨缝则在首单自动卸载重排），支持按高频共用件偏好左车静态常驻、低频变体件分配右车快换，且生成的 `Plan` 可直接通过原始 `Shift` 的 `verify` 独立回放。
- **受检 `Int64` 料盘余量扣减与中途接料排程（`plan_reel_splices`）**：输入 `schema = 1` 的 `ReelInput`（每只供料器的初始在盘余量 `initial_stock`、标准新盘容量 `reel_size > 0`、接料动作权重 `splice_weight`、低余量预警阈值 `warn_remaining` 及各工单贴装消耗点数），以受检 `Int64` 逐步扣减余量、触发中途接料（Splice）与尾盘预警，并与换线 `Plan.cost` 联算班次综合换线加接料总成本。
- **贴装 BOM 导入与车间审计（`import_bom.mbt`、`audit_plan`、`render_rack_ascii`）**：纯 MoonBit 解析 OpenPnP `.board.xml`（拒绝 `DOCTYPE`／XXE，限制 32 层嵌套）与 KiCad / JLCPCB / Altium `.csv`，按 EIA-481 标准将 `8..56 mm` 料带宽度映射为 `1..5` 槽并自动生成双面板 `Top -> Bottom` 约束；`audit_plan` 核算无空闲保留策略对照节省量与每步槽位守恒（`blocked + active + idle + free == slots`）。
