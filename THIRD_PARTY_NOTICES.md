# 第三方来源与许可证

MoonFeederShift 的代码、schema 1、仓库示例和验收脚本使用根目录 MIT 许可证。模块声明 `license = "MIT"`。发布包交付源码，以下依赖由 MoonBit 包管理器单独解析。

| 来源 | 使用范围 | 许可证和分发 |
| --- | --- | --- |
| [MoonBit core](https://github.com/moonbitlang/core) | 标准库数据结构、JSON、UTF-8、环境参数 | Apache-2.0，随对应工具链安装 |
| [moonbitlang/async 0.21.2](https://mooncakes.io/docs/moonbitlang/async%400.21.2) | Native CLI 的文件读取、输出与异步入口 | Apache-2.0，按 `moon.mod` 引用，原生运行时由依赖提供 |
| [moonbitlang/x 0.5.1](https://mooncakes.io/docs/moonbitlang/x%400.5.1) | Native CLI 退出码 | Apache-2.0，按 `moon.mod` 引用 |
| [OpenPnP](https://github.com/openpnp/openpnp/tree/5bd404cfc70f34103a3ca0fbb6b50c2b465f407c/samples) | 查阅供料器操作流程与开源样板贴装数据。`scripts/reference.py` 在验证时读取上游 XML 的必贴元件编号 | 上游 OpenPnP 标注 GPL-3.0。原始 XML、板图、坐标和实现留在上游，查询结果只用于验证清单 |
| [Z3 4.15.4](https://github.com/Z3Prover/z3/tree/z3-4.15.4) | `scripts/reference.py` 的独立整数最优化对照 | MIT，只在测试环境安装。包、二进制和上游代码均留在依赖发行渠道 |
| [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html) | 说明 JSON 输入层使用的标准及条款 | 仅链接规范，仓库中的 schema 1 样例由本项目编写 |

依赖保持其原有许可证。打包门禁核对本项目的根许可证与归档文件，仓库及 Mooncakes 源码包不携带 `.mooncakes` 缓存、上游夹具或 Z3 安装文件。交付自包含 Native 二进制时需要按实际链接内容单独汇总对应的上游许可文本和适用声明。
