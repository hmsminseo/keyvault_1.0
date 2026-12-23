import assert from "node:assert/strict";
import test from "node:test";
import { originsMatch, registrableDomain, hostFromOrigin } from "../src/origin.ts";

test("eTLD+1 matching accepts subdomains of the same site", () => {
  assert.equal(originsMatch("https://login.example.com/path", "https://example.com"), true);
  assert.equal(originsMatch("https://shop.example.co.uk", "https://www.example.co.uk"), true);
});

test("look-alike hosts do not match", () => {
  assert.equal(originsMatch("https://example.com.evil.test", "https://example.com"), false);
  assert.equal(originsMatch("https://evil-example.com", "https://example.com"), false);
  assert.equal(originsMatch("https://example.org", "https://example.com"), false);
});

test("host parsing drops paths and ports", () => {
  assert.equal(hostFromOrigin("https://Login.Example.com:8443/a"), "login.example.com");
  assert.equal(registrableDomain("login.example.com"), "example.com");
});
