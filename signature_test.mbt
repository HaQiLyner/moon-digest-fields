///|
test "signature composition requires coverage and a matching body" {
  let body = @base64.str2bytes("signed artifact")
  let message = apply_digest_header({ headers: [], body, }, Content)
  assert_eq(
    verify_authenticated_http_message(message, Content, true, [
      "@status", "content-digest",
    ]).decision,
    AuthenticatedIntegrity,
  )
  assert_eq(
    verify_authenticated_http_message(message, Content, true, ["@status"]).decision,
    DigestComponentNotCovered,
  )
  assert_eq(
    verify_authenticated_http_message(message, Content, false, [
      "content-digest",
    ]).decision,
    SignatureRejected,
  )
  let changed : HttpMessage = {
    headers: message.headers,
    body: @base64.str2bytes("changed artifact"),
  }
  assert_eq(
    verify_authenticated_http_message(changed, Content, true, ["content-digest"]).decision,
    IntegrityRejected,
  )
}
