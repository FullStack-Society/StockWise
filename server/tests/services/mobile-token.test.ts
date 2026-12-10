import assert from "node:assert/strict";
import { jwtVerify } from "jose";
import { test } from "node:test";
import { issueMobileAccessToken } from "../../src/services/mobile-token.js";

const secret = "test-mobile-token-secret-that-is-long-enough";

async function tokenLifetime(rememberMe: boolean): Promise<number> {
  const token = await issueMobileAccessToken(
    secret,
    "owner@example.com",
    rememberMe,
  );
  const { payload } = await jwtVerify(token, new TextEncoder().encode(secret), {
    algorithms: ["HS256"],
    issuer: "stockwise-api",
    audience: "stockwise-mobile",
  });
  assert.equal(typeof payload.exp, "number");
  assert.equal(typeof payload.iat, "number");
  return payload.exp! - payload.iat!;
}

test("mobile access tokens last seven days without remember me", async () => {
  assert.equal(await tokenLifetime(false), 7 * 24 * 60 * 60);
});

test("remembered mobile access tokens last thirty days", async () => {
  assert.equal(await tokenLifetime(true), 30 * 24 * 60 * 60);
});
