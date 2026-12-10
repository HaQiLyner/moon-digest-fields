# Changelog

## Unreleased

- Use Int64 for Content-Range offsets, end positions, totals, and artifact manifest byte counts.
- Reject decimal Content-Range values that exceed Int64 before arithmetic can wrap.
- Validate range length in Int64 and avoid overflow when calculating artifact chunk boundaries.
- Add regression tests for offsets above 4 GiB, Int64 maximum/overflow, and mismatched large totals.

## 0.3.0 - 2026-09-29

- Add resumable artifact manifests with independently verifiable chunks.
- Validate real HTTP 206 `Content-Range` responses against artifact manifests.
- Add a safe composition boundary for HTTP Message Signatures libraries.
- Add Node.js `crypto` interoperability checks to CI.
- Add a runnable artifact gateway example and rejection-path tests.

## 0.2.0 - 2026-09-23

- Add binary-safe incremental and one-shot SHA-512.
- Generate and verify combined SHA-256/SHA-512 fields.
- Add framework-neutral HTTP header lookup, combination, replacement, and verification.
- Negotiate algorithms directly from repeated Want-* header fields.
- Add a 2,500-message gateway scenario and 20,000-message dual-digest workload.

## 0.1.0 - 2026-09-21

- Parse and canonicalize RFC 9530 digest and preference fields.
- Generate and verify SHA-256 fields with policy and batch audit support.
