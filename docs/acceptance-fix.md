# 64 位 Content-Range 整改记录

## 验收反馈

赛事方指出：大制品的合法 64 位 Content-Range 可能回绕为错误的起止位置和总长度，
导致核心分块校验不可靠。

## 根因

原实现把 `ContentRange.start`、`end_inclusive`、`total`、
`ArtifactChunk.start`、`ArtifactChunk.end_inclusive` 和
`ArtifactManifest.total_bytes` 定义为 MoonBit `Int`（32 位别名）。
原十进制解析器也在没有上界检查的情况下执行乘 10 和加数字，因此大于
2^32-1 的合法偏移可能回绕。

## 整改内容

- 将 Content-Range 的起点、终点、总长度改为 `Int64`。
- 将分片清单中的字节位置和制品总字节数改为 `Int64`。
- 十进制解析逐位检查 Int64 最大值，拒绝超范围值，不接受符号、空白或非十进制字符。
- Range 长度在 Int64 域中计算；在已验证 `end < total` 的前提下，长度计算不会超过 Int64 最大值。
- 创建分片时先计算剩余长度，避免 `start + chunk_size` 的 32 位中间值溢出。
- 保留分片数组索引为平台 `Int`；索引来自由内存 Bytes 构建的清单，且只有在偏移合法、对齐后才计算。

## 回归用例

- `bytes 4294967296-4294967302/4294967314` 必须解析为原始 64 位数值。
- 将该超大 Range 与总长度为 18 字节的清单比较，必须返回
  `TOTAL_SIZE_MISMATCH`，不能回绕成 18 字节后继续校验。
- 接受 Int64 最大值作为总长度。
- 拒绝超过 Int64 最大值的十进制数字。
- 拒绝负数、显式正号和不完整 Range。
- 保留正常小文件的分片验证、错位、正文篡改和总长度不匹配测试。

## 验证状态

GitHub Actions run #9（2026-12-10）已通过 wasm、wasm-gc、JavaScript、native
四个目标的格式检查、类型检查、构建、测试和可执行示例。JavaScript 目标的
Node.js `crypto` 互操作检查也已通过。可在
https://github.com/HaQiLyner/moon-digest-fields/actions/runs/48536413148
查看完整日志。

以上 CI 结果证明当前分支在指定工具链和四个后端下通过仓库自动化检查；它不等同于
赛事组委会重新验收，也不代表已发布新的 MoonCakes 包。
