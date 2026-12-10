import { randomBytes } from "node:crypto";
import { NextRequest, NextResponse } from "next/server";
import { apiRequest } from "@/lib/api/client";
import { ENDPOINTS } from "@/lib/api/endpoints";

const STATE_COOKIE = "stockwise_google_state";
const NONCE_COOKIE = "stockwise_google_nonce";
const MODE_COOKIE = "stockwise_google_mode";

export async function GET(request: NextRequest) {
  const mode = request.nextUrl.searchParams.get("mode") === "register" ? "register" : "login";
  let googleConfig: {
    client_id: string;
    redirect_uri: string;
    token_exchange_configured: boolean;
  };
  try {
    googleConfig = await apiRequest<{
      client_id: string;
      redirect_uri: string;
      token_exchange_configured: boolean;
    }>(ENDPOINTS.auth.googleWebClient);
  } catch (error) {
    console.error("Unable to load Google Web OAuth configuration.", error);
    return NextResponse.redirect(new URL(`/${mode}?googleError=1`, request.url));
  }
  if (
    !googleConfig.client_id ||
    !googleConfig.redirect_uri ||
    !googleConfig.token_exchange_configured
  ) {
    return NextResponse.redirect(new URL(`/${mode}?googleError=1`, request.url));
  }

  const state = randomBytes(32).toString("base64url");
  const nonce = randomBytes(32).toString("base64url");
  const authUrl = new URL("https://accounts.google.com/o/oauth2/v2/auth");
  authUrl.search = new URLSearchParams({
    client_id: googleConfig.client_id,
    redirect_uri: googleConfig.redirect_uri,
    response_type: "code",
    scope: "openid email profile",
    state,
    nonce,
    prompt: "select_account",
  }).toString();

  const response = NextResponse.redirect(authUrl);
  const options = {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax" as const,
    path: "/",
    maxAge: 600,
  };
  response.cookies.set(STATE_COOKIE, state, options);
  response.cookies.set(NONCE_COOKIE, nonce, options);
  response.cookies.set(MODE_COOKIE, mode, options);
  return response;
}
