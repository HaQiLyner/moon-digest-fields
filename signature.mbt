///|
/// Result of composing a digest verifier with an HTTP Message Signatures
/// implementation. Cryptographic signature verification stays in that library.
pub(all) enum AuthenticatedIntegrityDecision {
  AuthenticatedIntegrity
  SignatureRejected
  DigestComponentNotCovered
  IntegrityRejected
} derive(Eq, @debug.Debug)

///|
pub(all) struct AuthenticatedIntegrityResult {
  decision : AuthenticatedIntegrityDecision
  integrity : Verification
  code : String
} derive(Eq, @debug.Debug)

///|
fn uncovered_verification(
  target : IntegrityTarget,
  code : String,
) -> Verification {
  {
    target,
    decision: PolicyBlocked,
    algorithm: "",
    code,
    checked: 0,
    ignored: 0,
  }
}

///|
/// Compose an external signature verdict with body-integrity verification.
/// `covered_components` is the normalized component list returned by the
/// signature library, for example `["@method", "content-digest"]`.
pub fn verify_authenticated_http_message(
  message : HttpMessage,
  target : IntegrityTarget,
  signature_valid : Bool,
  covered_components : Array[String],
  policy? : VerificationPolicy = VerificationPolicy::default(),
) -> AuthenticatedIntegrityResult {
  if !signature_valid {
    return {
      decision: SignatureRejected,
      integrity: uncovered_verification(target, "SIGNATURE_REJECTED"),
      code: "SIGNATURE_REJECTED",
    }
  }
  let required = ascii_lower(digest_header_name(target))
  if !string_in(covered_components, required) {
    return {
      decision: DigestComponentNotCovered,
      integrity: uncovered_verification(target, "DIGEST_COMPONENT_NOT_COVERED"),
      code: "DIGEST_COMPONENT_NOT_COVERED",
    }
  }
  let integrity = verify_http_message(message, target, policy~).verification
  if integrity.decision == Verified {
    { decision: AuthenticatedIntegrity, integrity, code: "OK", }
  } else {
    { decision: IntegrityRejected, code: integrity.code, integrity, }
  }
}
