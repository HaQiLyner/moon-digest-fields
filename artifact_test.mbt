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

///|
test "range decimals preserve 64-bit values and reject overflow" {
  assert_eq(
    parse_content_range("bytes 4294967296-4294967299/4294967306"),
    Some({ start: 4294967296L, end_inclusive: 4294967299L, total: 4294967306L, }),
  )
  assert_eq(
    parse_content_range(
      "bytes 9223372036854775806-9223372036854775806/9223372036854775807",
    ),
    Some({
      start: 9223372036854775806L,
      end_inclusive: 9223372036854775806L,
      total: 9223372036854775807L,
    }),
  )
  assert_eq(parse_content_range("bytes 0-3/9223372036854775808"), None)
  assert_eq(parse_content_range("bytes 18446744073709551616-3/10"), None)
  assert_eq(parse_content_range("bytes 0-18446744073709551619/10"), None)
}

///|
test "wrapped range must never verify a valid body and digest" {
  let body = @base64.str2bytes("abcdefghij")
  let manifest = create_artifact_manifest(body, 4, algorithm="sha-256")
  let response : HttpMessage = {
    headers: [
      {
        name: "Content-Range",
        value: "bytes 4294967296-4294967299/4294967306",
      },
    ],
    body: @base64.str2bytes("abcd"),
  }
  assert_eq(verify_range_response(response, manifest).decision, TotalMismatch)
  let overflowing : HttpMessage = {
    headers: [
      { name: "Content-Range", value: "bytes 18446744073709551616-3/10", },
    ],
    body: @base64.str2bytes("abcd"),
  }
  assert_eq(verify_range_response(overflowing, manifest).decision, InvalidRange)
}
