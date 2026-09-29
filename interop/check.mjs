import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";

const run = spawnSync("moon", ["run", "cmd/interop", "--target", "js"], {
  cwd: new URL("..", import.meta.url),
  encoding: "utf8",
});

if (run.status !== 0) {
  process.stderr.write(run.stderr);
  process.exit(run.status ?? 1);
}

const lines = run.stdout.trim().split(/\r?\n/).filter(Boolean);
if (lines.length !== 4) {
  throw new Error(`expected 4 MoonBit vectors, received ${lines.length}`);
}

for (const line of lines) {
  const [label, encoded, actual] = line.split("\t");
  const body = Buffer.from(encoded, "base64");
  const sha256 = createHash("sha256").update(body).digest("base64");
  const sha512 = createHash("sha512").update(body).digest("base64");
  const expected = `sha-256=:${sha256}:, sha-512=:${sha512}:`;
  if (actual !== expected) {
    throw new Error(`${label}: MoonBit and Node.js digest fields differ`);
  }
  process.stdout.write(`interop ${label}: ok\n`);
}
