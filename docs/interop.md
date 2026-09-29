# 跨实现互操作验证

## 目的

只用同一套 MoonBit 代码生成并验证摘要会形成“同实现自证”。本仓库因此提供独立的
Node.js 对照程序：MoonBit 命令输出正文 Base64 与双算法字段，Node.js 标准 `crypto`
重新计算 SHA-256、SHA-512，并逐字节比较最终 RFC 9530 字段值。

## 覆盖数据

- 空正文；
- 普通 ASCII 正文；
- RFC 9530 文档使用的 JSON 示例正文；
- 包含 `0x00` 和 `0xff` 的二进制正文。

## 复现

```sh
moon run cmd/interop --target js
node interop/check.mjs
```

成功时四条记录均输出 `ok`，任一算法或 Base64 结果不一致都会以非零状态退出。
GitHub Actions 的 JavaScript 任务固定执行该命令，因此互操作检查不是仅存于文档中的
手工结论。

该检查证明的是 SHA-256/SHA-512 与字段序列化输出可被独立实现复算；它不宣称完成了
不同 HTTP 框架的在线网络互通，也不替代应用层对 Content 与 Representation 语义的选择。
