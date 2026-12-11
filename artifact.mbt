///|
/// One independently verifiable byte range in an artifact manifest.
##derive(Eq, @debug.Debug)
pub(all) struct ArtifactChunk {
  index : Int32
  start : Int32
  end_inclusive : Int32
  digest : String
}

///|
/// A deterministic manifest for resumable artifact downloads.
##derive(Eq, @debug.Debug)
pub(all) struct ArtifactManifest {
  total_bytes : Int32
  chunk_size : Int32
  algorithm : String
  whole_digest : String
  chunks : Array[ArtifactChunk]
}

///|
##derive(Eq, @debug.Debug)
pub(all) enum RangeDecision {
  RangeVerified
  InvalidRange
  TotalMismatch
  MisalignedRange
  ChunkSizeMismatch
  ChunkDigestMismatch
}

///|
##derive(Eq, @debug.Debug)
pub(all) struct RangeVerification {
  decision : RangeDecision
  chunk_index : Int32
  code : String
}

///|
##derive(Eq, @debug.Debug)
pub(all) struct ContentRange {
  start : Int64
  end_inclusive : Int64
  total : Int64
}

///|
fn byte_range(input : Bytes, start : Int32, end_exclusive : Int32) -> Bytes {
  let output : Array[Byte] = []
  for i = start; i < end_exclusive; i = i + 1 {
    output.push(input[i])
  }
  Bytes::from_array(output)
}

///|
fn one_digest(
  body : Bytes,
  algorithm : String,
) -> String raise DigestFieldError {
  digest_field_for(body, [algorithm]).to_string()
}

///|
/// Build a chunk manifest that allows a downloader to validate each HTTP 206
/// response before assembling the complete artifact.
pub fn create_artifact_manifest(
  body : Bytes,
  chunk_size : Int32,
  algorithm? : String = "sha-512",
) -> ArtifactManifest raise DigestFieldError {
  if chunk_size <= 0 {
    raise Policy("CHUNK_SIZE_REQUIRED", 0)
  }
  let normalized = ascii_lower(algorithm)
  let whole_digest = one_digest(body, normalized)
  let chunks : Array[ArtifactChunk] = []
  let mut start = 0
  let mut index = 0
  while start < body.length() {
    let end_exclusive = start + chunk_size.min(body.length() - start)
    chunks.push({
      index,
      start,
      end_inclusive: end_exclusive - 1,
      digest: one_digest(byte_range(body, start, end_exclusive), normalized),
    })
    start = end_exclusive
    index += 1
  }
  {
    total_bytes: body.length(),
    chunk_size,
    algorithm: normalized,
    whole_digest,
    chunks,
  }
}

///|
/// Validate one aligned chunk against a precomputed artifact manifest.
pub fn verify_artifact_chunk(
  manifest : ArtifactManifest,
  start : Int32,
  chunk : Bytes,
) -> RangeVerification {
  if start < 0 || start >= manifest.total_bytes {
    return {
      decision: InvalidRange,
      chunk_index: -1,
      code: "RANGE_OUT_OF_BOUNDS",
    }
  }
  if manifest.chunk_size <= 0 {
    return {
      decision: InvalidRange,
      chunk_index: -1,
      code: "CHUNK_SIZE_REQUIRED",
    }
  }
  if start % manifest.chunk_size != 0 {
    return {
      decision: MisalignedRange,
      chunk_index: -1,
      code: "RANGE_NOT_ALIGNED",
    }
  }
  let index = start / manifest.chunk_size
  if index >= manifest.chunks.length() {
    return {
      decision: InvalidRange,
      chunk_index: index,
      code: "CHUNK_NOT_FOUND",
    }
  }
  let expected = manifest.chunks[index]
  let expected_size = expected.end_inclusive - expected.start + 1
  if chunk.length() != expected_size {
    return {
      decision: ChunkSizeMismatch,
      chunk_index: index,
      code: "CHUNK_SIZE_MISMATCH",
    }
  }
  let policy = VerificationPolicy::{
    allowed_algorithms: [manifest.algorithm],
    reject_deprecated: true,
    require_all_supported: true,
    max_body_bytes: expected_size,
    max_field_members: 1,
  }
  let result = verify_digest_field(Content, expected.digest, chunk, policy)
  if result.decision == Verified {
    { decision: RangeVerified, chunk_index: index, code: "OK", }
  } else {
    { decision: ChunkDigestMismatch, chunk_index: index, code: result.code, }
  }
}

///|
fn parse_decimal(
  input : String,
  start : Int32,
  end_exclusive : Int32,
) -> Int64? {
  if start >= end_exclusive {
    return None
  }
  let mut value : Int64 = 0
  for i = start; i < end_exclusive; i = i + 1 {
    let c = input[i].to_int()
    if c < 48 || c > 57 {
      return None
    }
    let digit = (c - 48).to_int64()
    if value > (9223372036854775807L - digit) / 10L {
      return None
    }
    value = value * 10L + digit
  }
  Some(value)
}

///|
/// Parse the common satisfied form `bytes START-END/TOTAL` used by HTTP 206.
pub fn parse_content_range(input : String) -> ContentRange? {
  if input.length() < 10 || input[0:6].to_owned() != "bytes " {
    return None
  }
  let mut dash = -1
  let mut slash = -1
  for i = 6; i < input.length(); i = i + 1 {
    if input[i].to_int() == 45 && dash < 0 {
      dash = i
    } else if input[i].to_int() == 47 && slash < 0 {
      slash = i
    }
  }
  if dash <= 6 || slash <= dash + 1 {
    return None
  }
  guard parse_decimal(input, 6, dash) is Some(start) else { return None }
  guard parse_decimal(input, dash + 1, slash) is Some(end_inclusive) else {
    return None
  }
  guard parse_decimal(input, slash + 1, input.length()) is Some(total) else {
    return None
  }
  if start > end_inclusive || end_inclusive >= total {
    None
  } else {
    Some({ start, end_inclusive, total, })
  }
}

///|
/// Validate an HTTP 206-style response using Content-Range plus the manifest.
pub fn verify_range_response(
  message : HttpMessage,
  manifest : ArtifactManifest,
) -> RangeVerification {
  let ranges = header_values(message.headers, "Content-Range")
  if ranges.length() != 1 {
    return {
      decision: InvalidRange,
      chunk_index: -1,
      code: "CONTENT_RANGE_REQUIRED",
    }
  }
  guard parse_content_range(ranges[0]) is Some(range) else {
    return {
      decision: InvalidRange,
      chunk_index: -1,
      code: "INVALID_CONTENT_RANGE",
    }
  }
  if range.total != manifest.total_bytes.to_int64() {
    return {
      decision: TotalMismatch,
      chunk_index: -1,
      code: "TOTAL_SIZE_MISMATCH",
    }
  }
  if range.end_inclusive - range.start + 1L != message.body.length().to_int64() {
    return {
      decision: ChunkSizeMismatch,
      chunk_index: -1,
      code: "CONTENT_RANGE_LENGTH_MISMATCH",
    }
  }
  // The parsed start is nonnegative and below the already matched Int total.
  verify_artifact_chunk(manifest, range.start.to_int(), message.body)
}
