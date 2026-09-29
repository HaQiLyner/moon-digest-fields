# Moon Digest Fields 项目申报书（非正式参考稿）

## 1. 项目名称和 GitHub 仓库

- 项目名称：Moon Digest Fields——可恢复 HTTP 制品传输完整性工具库
- GitHub 仓库：https://github.com/HaQiLyner/moon-digest-fields
- MoonBit 模块：`HaQiLyner/moon_digest_fields`
- 开源许可证：Apache-2.0

## 2. 项目简介

Moon Digest Fields 是使用 MoonBit 编写的 HTTP 正文完整性工具库。它实现 RFC 9530 的
`Content-Digest`、`Repr-Digest`、`Want-Content-Digest` 和
`Want-Repr-Digest`，并把协议能力落实到可恢复制品下载：源站为完整制品生成整件摘要与
分片清单，下载器依据 HTTP 206 `Content-Range` 验证区间、总长度、正文长度和分片摘要，
在写盘前识别损坏内容，只重试失败分片。

项目同时提供 HTTP 头适配、SHA-256/SHA-512、算法协商、批量审计及与 HTTP Message
Signatures 库的组合接口。它不实现 HTTP 传输栈或密码学签名，而是专注“实际收到的正文
是否与受保护的摘要一致”。

## 3. 项目方向与适用场景

项目属于网络协议基础设施、制品供应链与开发工具方向，适用于软件包仓库、模型或数据集下载、
对象存储网关、CDN 回源及 API 响应校验。典型流程为：源站调用
`create_artifact_manifest` 生成分片清单；下载器将 Range 响应交给
`verify_range_response`；失败结果区分区间非法、总长度不符、分片大小不符和正文摘要不符。

在需要身份认证时，调用方先使用专门的 HTTP Message Signatures 库验签，再把验签结论和
覆盖组件列表传给 `verify_authenticated_http_message`。只有签名有效、摘要字段确实被签名
覆盖且正文校验通过，结果才是 `AuthenticatedIntegrity`。

## 4. 核心功能、生态差异与验收边界

核心功能包括：RFC 9530 字段严格解析与稳定输出；二进制安全的增量 SHA-256/SHA-512；
重复 HTTP 字段行合并和大小写无关查找；Want-* 权重协商；正文大小、字段成员和旧算法策略；
批量审计；制品分片清单；HTTP 206 Range 验证；外部签名结果组合。

项目与通用 Structured Fields 库、HTTP 签名库的边界明确：前者解决通用字段语法，后者解决
身份和消息组件认证；本项目负责 Content 与 Representation 字节选择后的摘要计算、验证策略，
以及分片下载状态与 HTTP Range 语义。项目不声称实现完整 HTTP 客户端/服务端、TLS、密钥管理、
密码学签名、内容解压或媒体格式规范化。

本版验收条件为：四个 MoonBit 后端构建和测试通过；21 个确定性测试全部通过；正文单字节变化
必须失败；Range 偏移、总长度、正文长度或摘要任一不一致必须产生独立错误；Node.js 标准
`crypto` 对四组 MoonBit 双算法输出独立复算一致；可执行制品网关示例输出 `range decision: OK`。

## 5. 实际场景测试与可靠性证据

仓库的 `examples/artifact_gateway` 构造一个 18 字节制品，按 7 字节生成三个 SHA-512 分片，
再验证 `Content-Range: bytes 7-13/18` 的部分响应。自动化测试同时覆盖正文篡改、未按分片边界
请求、服务端总长度错误、不合法 Content-Range，以及签名未覆盖摘要字段等拒绝路径。

为避免同实现自证，`cmd/interop` 输出空正文、ASCII、JSON、含零字节二进制四组 MoonBit
结果；`interop/check.mjs` 使用 Node.js 标准 `crypto` 独立计算 SHA-256/SHA-512 并比较完整
字段值，该检查已接入 GitHub Actions。另有 2500 条网关响应分类场景和 20000 次双摘要工作
负载，复现步骤记录在 `docs/scenario-validation.md` 与 `docs/interop.md`。

## 6. 原创性、复用情况及后续计划

项目根据 [RFC 9530](https://www.rfc-editor.org/rfc/rfc9530.html) 和
[RFC 9421](https://www.rfc-editor.org/rfc/rfc9421.html) 独立设计并以 MoonBit 实现，未复制
其他同类仓库代码。SHA-256、Base64 与 SHA-512 使用已在 `moon.mod` 声明的 MoonCakes 依赖，
来源和许可证见 `docs/provenance.md`。

后续计划包括流式文件读取回调、清单持久化格式、并发下载恢复状态、属性/模糊测试，以及常用
MoonBit HTTP 框架适配包。当前申报只以仓库中已经实现并能由 CI 复现的能力为依据。
