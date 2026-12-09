import { SignJWT, jwtVerify } from "jose";

const issuer = "stockwise-api";
const audience = "stockwise-mobile";
const lifetime = "7d";

function key(secret: string): Uint8Array {
  return new TextEncoder().encode(secret);
}

export async function issueMobileAccessToken(
  secret: string,
  email: string,
): Promise<string> {
  const normalizedEmail = email.trim().toLowerCase();
  return new SignJWT({ email: normalizedEmail, token_use: "mobile_access" })
    .setProtectedHeader({ alg: "HS256", typ: "JWT" })
    .setSubject(normalizedEmail)
    .setIssuer(issuer)
    .setAudience(audience)
    .setIssuedAt()
    .setExpirationTime(lifetime)
    .sign(key(secret));
}

export async function verifyMobileAccessToken(
  secret: string,
  token: string,
): Promise<string> {
  const { payload } = await jwtVerify(token, key(secret), {
    algorithms: ["HS256"],
    issuer,
    audience,
  });
  if (
    payload.token_use !== "mobile_access" ||
    typeof payload.email !== "string" ||
    payload.email.trim().length === 0 ||
    payload.sub !== payload.email
  ) {
    throw new Error("Invalid mobile access token.");
  }
  return payload.email.trim().toLowerCase();
}