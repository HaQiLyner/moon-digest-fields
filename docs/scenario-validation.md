# 场景验证与复现

## 可靠性场景：制品下载网关

`http_scenario_test.mbt` 构造 2500 条反向代理响应，通过真实的大小写不敏感头
查找、字段合并、Base64 解码、SHA-256/SHA-512 和策略判定路径。

| 输入类别 | 条数 | 预期结果 |
|---|---:|---|
| 双摘要与正文一致 | 2000 | `Verified` |
| 摘要对应另一正文 | 250 | `Mismatch` |
| 非法 Base64 字段 | 125 | `InvalidField` |
| 缺少摘要字段 | 125 | `MissingField` |

复现命令：`moon test --target js`。2026-09-21 在 MoonBit
`moonc v0.10.12+1634b282e` 上 0.3.0 源码结果为 21/21 测试通过。测试还覆盖 RFC 9530
SHA-256 示例、NIST SHA-512 `abc` 向量、含零字节正文、分块计算、重复 HTTP
字段行、大小写头名、算法协商、过时算法策略、资源上限、HTTP 206 分片验证与
签名组件覆盖策略。

## 实际工作流：可恢复制品下载

`examples/artifact_gateway` 先为 18 字节制品按 7 字节分片生成 SHA-512 清单，再构造
`Content-Range: bytes 7-13/18` 的 HTTP 206 响应，并在下载端联合验证区间语义、长度
和分片摘要。测试额外覆盖正文被修改、区间未对齐、总长度错误和不合法 Content-Range。

```sh
moon run examples/artifact_gateway --target js
```

成功输出 `chunks: 3` 与 `range decision: OK`。跨实现摘要证据见 `docs/interop.md`。

## 性能工作负载

`examples/bench` 使用 64 字节正文，对“HTTP 头查找与合并 + 双摘要字段解析 +
Base64 解码 + SHA-256 + SHA-512 + 摘要比较 + 结果分类”的完整路径执行 20000 次。

```sh
moon run examples/bench --target js
```

2026-09-23 本机 Windows/JavaScript 后端五次顺序运行耗时 991、1011、981、
1020、998 ms，中位数 998 ms，约 20040 条/秒。结果会随环境变化；验收重点是命令可复现、
校验总数完整且无错误，而不是固定吞吐阈值。

## 内容与表示边界

- `Content-Digest` 校验实际 HTTP 消息内容字节；
- `Repr-Digest` 校验选定表示字节；
- 本库不会猜测或自动解压内容编码，调用方负责传入语义一致的字节；
- 批量审计保留每条记录的稳定代码，便于告警、统计和取证。
- HTTP 适配器不发送网络请求，只处理框架传入的头和值，因此可复用于服务端、
  客户端、网关或离线抓包工具。
