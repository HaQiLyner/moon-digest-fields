///|
fn emit(label : String, body : Bytes) -> Unit raise {
  let encoded = @base64.std_encode2str(body.to_fixedarray())
  let field = @digest.digest_field_for(body, ["sha-256", "sha-512"]).to_string()
  println("\{label}\t\{encoded}\t\{field}")
}

///|
fn main raise {
  emit("empty", Bytes::from_array([]))
  emit("ascii", @base64.str2bytes("hello world"))
  emit("json", @base64.str2bytes("{\"hello\": \"world\"}\n"))
  emit(
    "binary-zero",
    Bytes::from_array([
      (0 : Int).to_byte(),
      (1 : Int).to_byte(),
      (0 : Int).to_byte(),
      (255 : Int).to_byte(),
    ]),
  )
}
