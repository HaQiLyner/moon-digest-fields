///|
/// Reproducible artifact gateway flow: create a manifest at the origin, then
/// validate a partial response at the downloader boundary.
fn main raise {
  let artifact = @base64.str2bytes("moonbit-release-v3")
  let manifest = @digest.create_artifact_manifest(
    artifact,
    7,
    algorithm="sha-512",
  )
  let response : @digest.HttpMessage = {
    headers: [{ name: "Content-Range", value: "bytes 7-13/18", }],
    body: @base64.str2bytes("-releas"),
  }
  let result = @digest.verify_range_response(response, manifest)
  println("chunks: \{manifest.chunks.length()}")
  println("range decision: \{result.code}")
}
