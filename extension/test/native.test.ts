import assert from "node:assert/strict";
import test from "node:test";
import { decodeNativeMessage, encodeNativeMessage } from "../src/native.ts";

test("native messaging frames use a little-endian length prefix", () => {
  const frame = encodeNativeMessage({ action: "status" });
  const length = new DataView(frame.buffer, frame.byteOffset, 4).getUint32(0, true);
  assert.equal(length, frame.length - 4);
  assert.deepEqual(decodeNativeMessage(frame), { action: "status" });
});

test("locked replies carry no secrets", () => {
  const frame = encodeNativeMessage({ status: "locked" });
  const decoded = decodeNativeMessage(frame) as { status: string; password?: string };
  assert.equal(decoded.status, "locked");
  assert.equal(decoded.password, undefined);
});
