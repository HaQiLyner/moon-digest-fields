///
test "artifact manifest verifies aligned HTTP range responses" {
  let body = @base64.str2bytes("abcdefghij")
  let manifest = create_artifact_manifest(body, 4, algorithm="sha-256")
  assert_eq(manifest.total_bytes, 10L)
  assert_eq(manifest.chunks.length(), 3)
  let response : HttpMessage = {
    headers: [{ name: "Content-Range", value: "bytes 4-7/10", }],
    body: @base64.str2bytes("efgh"),
  }
  assert_eq(verify_range_response(response, manifest).decision, RangeVerified)
}

///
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
    verify_artifact_chunk(manifest, 3L, @base64.str2bytes("defg")).decision,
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

///
test "content range parser rejects unsatisfied or inconsistent forms" {
  assert_eq(
    parse_content_range("bytes 0-3/10"),
    Some({ start: 0L, end_inclusive: 3L, total: 10L, }),
  )
  assert_eq(parse_content_range("bytes */10"), None)
  assert_eq(parse_content_range("bytes 8-10/10"), None)
  assert_eq(parse_content_range("items 0-3/10"), None)
}

///
test "content range preserves legal offsets above unsigned 32-bit boundary" {
  let parsed = parse_content_range(
    "bytes 4294967296-4294967302/4294967314",
  )
  assert_eq(
    parsed,
    Some({
      start: 4294967296L,
      end_inclusive: 4294967302L,
      total: 4294967314L,
    }),
  )
  let small_manifest : ArtifactManifest = {
    total_bytes: 18L,
    chunk_size: 7,
    algorithm: "sha-512",
    whole_digest: "",
    chunks: [],
  }
  let response : HttpMessage = {
    headers: [{
      name: "Content-Range",
      value: "bytes 4294967296-4294967302/4294967314",
    }],
    body: Bytes::from_array([]),
  }
  assert_eq(
    verify_range_response(response, small_manifest).code,
    "TOTAL_SIZE_MISMATCH",
  )
}

///
test "content range parser rejects values beyond signed 64-bit maximum" {
  assert_eq(
    parse_content_range("bytes 0-1/9223372036854775807"),
    Some({
      start: 0L,
      end_inclusive: 1L,
      total: 9223372036854775807L,
    }),
  )
  assert_eq(
    parse_content_range("bytes 0-1/9223372036854775808"),
    None,
  )
  assert_eq(parse_content_range("bytes -1-1/10"), None)
  assert_eq(parse_content_range("bytes 0-1/+10"), None)
}

///
test "artifact manifest uses 64-bit offsets and safe chunk end calculation" {
  let manifest = create_artifact_manifest(
    @base64.str2bytes("abcdefghij"),
    2147483647,
    algorithm="sha-256",
  )
  assert_eq(manifest.total_bytes, 10L)
  assert_eq(manifest.chunks[0].start, 0L)
  assert_eq(manifest.chunks[0].end_inclusive, 9L)
}
