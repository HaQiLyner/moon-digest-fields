# 生态定位与独立边界

## 与通用 Structured Fields 库的关系

通用 Structured Fields 库负责字典、列表、参数等语法结构，可以成为本项目未来
替换或扩展解析层的基础，但它通常不计算消息正文摘要，也不知道
`Content-Digest` 与 `Repr-Digest` 对应哪一组字节。本项目增加 SHA-256/SHA-512、
资源策略、摘要比较、Want-* 协商以及 HTTP 头字段接入，因此下游调用边界不同。

## 与 HTTP Message Signatures 的关系

HTTP Message Signatures 解决签名者身份和消息组件认证，可以把 Digest Fields
作为被签名组件，但不会自动证明调用方传入的正文与摘要字段一致。本项目不管理
密钥和签名，而是在签名前生成摘要、在签名验证后校验正文。0.3.0 的
`verify_authenticated_http_message` 接收外部库的验签结果与标准化覆盖组件列表；只有
签名有效、摘要字段被覆盖、正文摘要匹配时才返回 `AuthenticatedIntegrity`。两者组合
形成“正文完整性 + 身份认证”流程，职责没有重叠。

## 独立应用方向：可恢复制品下载

普通 Structured Fields 或签名库不会管理大文件分片。`create_artifact_manifest` 按固定
大小生成独立可验证的分片记录和整件摘要，`verify_range_response` 将 HTTP 206
`Content-Range` 的起止位置、总长度、实际正文长度与分片摘要联合校验。下载器可以在
写入临时文件前拒绝损坏分片，并只重试失败区间。这是本项目区别于字段语法库和签名库的
主要下游场景。

## 可独立复用的下游接口

- `apply_digest_header`：源站或文件服务生成并设置双摘要头；
- `verify_http_message`：客户端、反向代理或 API 网关校验头与正文；
- `negotiate_http_digest`：根据重复的 Want-* 字段选择服务端算法；
- `audit_entries`：离线检查抓包、对象存储元数据或网关日志。
- `create_artifact_manifest`：源站为可恢复下载生成分片完整性清单；
- `verify_range_response`：下载器验证单个 HTTP 206 响应；
- `verify_authenticated_http_message`：组合外部签名判定与正文摘要校验。

接口只使用 `HttpHeader`、`HttpMessage` 和 `Bytes`，不绑定具体 HTTP 框架。仓库的
可执行示例展示协商、生成、Range 验证和篡改检测；Node.js `crypto` 互操作程序、
2500 条场景测试以及 20000 次双摘要工作负载验证实际交付边界。
