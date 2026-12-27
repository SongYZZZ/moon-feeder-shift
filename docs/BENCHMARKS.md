# 性能基准与复现记录（`docs/BENCHMARKS.md`）

本文记录的所有耗时数据均在 Windows 11 x86_64、Python 3.13、`moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9` Native Release 模式下实测得到，不包含外推或估算数字。

## 1. 内置多阶段端到端规划加独立回放基准（`shift bench`）

`run_benchmark_suite`（对应 CLI `shift bench [ITERATIONS]`）每轮依次执行以下 5 类车间代表性工作负载，并对每个阶段生成的 `Plan` 调用 `verify` 执行独立状态机回放：

1. **OpenPnP 双面板精确最优换线**（`parse_openpnp_board_xml` + `build_shift_from_extracts` + `solve` + `verify`）：`openpnp_optimal_cost = 36`
2. **密集供料架加权 KTNS 前瞻排位**（`ktns` + `verify`）：`dense_ktns_cost = 40`
3. **16 工单拓扑先后约束批次排序**（`sequence_shift` 16 单 DAG 重排 + `verify`）：`dag_16job_sequenced_cost = 28`
4. **班次中途突发卡槽故障修复**（`repair_plan` + `verify`）：`repair_cost = 45`
5. **左右双台车防跨缝分区加料盘中途接料联算**（`plan_bank_split` + `verify` + `plan_reel_splices`）：`bank_split_cost = 36`、`total_splices = 3`

### 实测结果（`moonc v1.0.0-rc3+59b6157b9 --release`）

| 命令 | 轮数 | 完整规划＋独立回放次数 | 实测耗时 | 单次规划＋回放平均耗时 | 输出确定性指标 |
| --- | ---: | ---: | ---: | ---: | --- |
| `_build/native/release/build/cmd/shift/shift.exe bench 2` | 2 | 10 | `143 ms` | `14.30 ms` | `openpnp=36`、`ktns=40`、`dag16=28`、`repair=45`、`split=36`、`splices=3` |
| `_build/native/release/build/cmd/shift/shift.exe bench 25` | 25 | 125 | `1,788 ms` | `14.30 ms` | 全部 125 次独立 `verify` 100% 通过，成本完全一致 |

## 2. OpenPnP 公开板贴装案例与 Z3 `4.15.4` 对照计时

在 `EAT001` 与 `pnp-test` 两块双面板构成的 18 槽、16 供料器、4 工单案例上（详见 [公开数据案例](CASE_STUDY.md)）：

- **MoonFeederShift Native Release CLI（含独立进程启动与 JSON 文件读写，连续 9 次）**：中位 `25.914 ms`，均输出最优权重 `48`（逐单贪心 `53`）。
- **Z3 `4.15.4`（Python `z3.Optimize` 完整状态建模加求解，单次）**：`230.211 ms`，证明最优权重同样为 `48`。

## 3. 本地复现命令

```sh
moon build --target native --release --deny-warn
_build/native/release/build/cmd/shift/shift.exe bench 25
python scripts/reference.py --exe _build/native/release/build/cmd/shift/shift.exe --report _build/reference.json
```
