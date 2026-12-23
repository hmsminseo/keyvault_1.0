import assert from "node:assert/strict";
import test from "node:test";
import { looksLikeUsername } from "../src/forms.ts";

test("username and email fields are detected", () => {
  assert.equal(looksLikeUsername({ type: "email" }), true);
  assert.equal(looksLikeUsername({ type: "text", name: "username" }), true);
  assert.equal(looksLikeUsername({ type: "text", autocomplete: "username" }), true);
  assert.equal(looksLikeUsername({ type: "password", name: "password" }), false);
  assert.equal(looksLikeUsername({ type: "text", name: "search" }), false);
});
