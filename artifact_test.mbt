///|
test "artifact manifest verifies aligned HTTP range responses" {
  let body = @base64.str2bytes("abcdefghij")
  let manifest = create_artifact_manifest(body, 4, algorithm="sha-256")
  assert_eq(manifest.total_bytes, 10)
  assert_eq(manifest.chunks.length(), 3)
  let response : HttpMessage = {
    headers: [{ name: "Content-Range", value: "bytes 4-7/10", }],
    body: @base64.str2bytes("efgh"),
  }
  assert_eq(verify_range_response(response, manifest).decision, RangeVerified)
}

///|
test "range verification rejects mutation alignment and total errors" {
  let manifest = create_artifact_manifest(
    @base64.str2bytes("abcdefghij"),
    4,
    algorithm="sha-512",
  )
  let changed : HttpMessage = {
    headers: [{ name: "content-range", value: "bytes 4-7/10", }],
    body: @base64.str2bytes("eXgh"),
  }
  assert_eq(
    verify_range_response(changed, manifest).decision,
    ChunkDigestMismatch,
  )
  assert_eq(
    verify_artifact_chunk(manifest, 3, @base64.str2bytes("defg")).decision,
    MisalignedRange,
  )
  let wrong_total : HttpMessage = {
    headers: [{ name: "Content-Range", value: "bytes 0-3/11", }],
    body: @base64.str2bytes("abcd"),
  }
  assert_eq(
    verify_range_response(wrong_total, manifest).decision,
    TotalMismatch,
  )
}

///|
test "content range parser rejects unsatisfied or inconsistent forms" {
  assert_eq(
    parse_content_range("bytes 0-3/10"),
    Some({ start: 0, end_inclusive: 3, total: 10, }),
  )
  assert_eq(parse_content_range("bytes */10"), None)
  assert_eq(parse_content_range("bytes 8-10/10"), None)
  assert_eq(parse_content_range("items 0-3/10"), None)
}
