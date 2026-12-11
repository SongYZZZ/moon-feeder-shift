# 使用公开贴装数据复现供料架换线

场景是小批量工位连续承接两块板的正反面贴装。操作员需要在发下一单前知道槽位是否足够、本次要拆装哪些供料器，以及能否复用上一单的排列。使用 OpenPnP 公开样板 `EAT001` 与 `pnp-test` 的实际贴装记录，工单顺序为两板各自先正面后反面。XML 中标为 `Place` 的 5、13、4、4 条贴装记录分别归并到 3、10、4、4 种必需元件。原始文件取固定提交，运行脚本校验 SHA-256。[EAT001 板文件](https://github.com/openpnp/openpnp/blob/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c/samples/EAT001/EAT001.board.xml) · [pnp-test 板文件](https://github.com/openpnp/openpnp/blob/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c/samples/pnp-test/pnp-test.board.xml)

复现实验使用 18 槽、16 个供料器、1 个禁用槽和 1 个已安装锁定件。工单顺序、可安装槽、供料器宽度及权重用于模拟一条有限供料架。连接器占第 1 至 2 槽，跨 EAT001 两面的 10 kΩ 电阻可以使用第 1 或第 4 槽。装入权重为宽度 × 3，卸下权重为宽度 × 2。工单的元件需求来自原始板文件，实机架型、工时和人员效率未测量。

## 执行

```sh
moon build --release --target native --deny-warn
python scripts/reference.py --exe _build/native/release/build/cmd/shift/shift.exe --report _build/reference.json
```

测试环境需安装 `z3-solver==4.15.4.0`。脚本默认从 GitHub 原始文件地址读取固定提交的 XML，连接或请求失败时使用同一提交的 GitHub API。也可用 `--boards DIRECTORY` 指定已下载的两份 XML。三条路径都校验文件的 SHA-256。`--report` 指定的 JSON 包含输入清单、供料器映射、最优动作单、文本操作单和计时。输入、输出及校验通过 `solve`、`verify`、`sheet` 实际执行。[第三方来源](../THIRD_PARTY_NOTICES.md)

## 测量结果

| 输入 | 逐单贪心权重 | MoonFeederShift 最优权重 | Z3 证明的最优权重 |
| --- | --- | --- | --- |
| 三槽两工单回归样例 | 11 | 6 | 6 |
| 十槽四工单回归样例 | 27 | 27 | 27 |
| 七槽冲突样例 | 无可行排位 | 无可行排位 | 无可行排位 |
| OpenPnP 样板工单 | 53 | 48 | 48 |

全序列规划在第一单把共享电阻装到第 4 槽，给下一单的宽连接器保留第 1 至 2 槽，避免额外卸下和重装。四单依次需要 3、9、3、0 个动作。`verify` 独立复算总权重为 48。Z3 建模每一单的全部在架状态，允许提前装卸，独立检查可行性和最优权重。

2026 年 12 月 11 日在 Windows x64、Intel Core i7-14650HX、Python 3.13.12、MoonBit RC1 Native Release 下，发布提交的 CLI 对样板工单连续运行 9 次，中位 28.010 ms、最大 48.147 ms。Z3 4.15.4 的同一输入建模加求解为 218.749 ms（一次）。CLI 计时含进程启动和 JSON 读写，两条路径的测量边界不同。实验同时检查重复执行输出一致。Ubuntu CI 上的相同实验也得到权重 48 与贪心权重 53。[发布 CI](https://github.com/SongYZZZ/moon-feeder-shift/actions/runs/48738762922)

另对同一输入独立启动 Native Release CLI 9 次，在进程运行中以约 1 ms 的间隔读取 Windows PeakWorkingSet64。最大观测值为 6,807,552 字节（约 6.49 MiB），属于采样结果。
