import * as admin from "firebase-admin";
import type {Request} from "firebase-functions/v1";
import {loadReviveConfig} from "./config";
import {HttpError} from "./errors";
import type {ReviveAuthContext} from "./types";

const SUPPORT_OPERATOR_ROLES = ["support_operator", "admin"];
const SIGNAL_SENDER_ROLES = ["service_monitor", "admin"];

function readBearerToken(request: Request): string | null {
  const headerValue = request.headers.authorization;
  if (!headerValue || !headerValue.startsWith("Bearer ")) {
    return null;
  }
  return headerValue.slice("Bearer ".length).trim();
}

function normalizeRoles(decoded: admin.auth.DecodedIdToken): string[] {
  const dynamicRoles = new Set<string>();
  const claims = decoded as unknown as Record<string, unknown>;

  const roleClaim = claims.role;
  if (typeof roleClaim === "string" && roleClaim.trim().length > 0) {
    dynamicRoles.add(roleClaim.trim());
  }

  const rolesClaim = claims.roles;
  if (Array.isArray(rolesClaim)) {
    rolesClaim.forEach((item) => {
      if (typeof item === "string" && item.trim().length > 0) {
        dynamicRoles.add(item.trim());
      }
    });
  }

  if (claims.support_operator === true) {
    dynamicRoles.add("support_operator");
  }
  if (claims.service_monitor === true) {
    dynamicRoles.add("service_monitor");
  }
  if (claims.admin === true) {
    dynamicRoles.add("admin");
  }

  return Array.from(dynamicRoles);
}

function assertRole(context: ReviveAuthContext, allowedRoles: string[], scope: string): void {
  const hasAllowedRole = context.roles.some((role) => allowedRoles.includes(role));
  if (!hasAllowedRole) {
    throw new HttpError(
      403,
      "forbidden",
      `Caller lacks required role for ${scope}`,
      {allowedRoles, providedRoles: context.roles},
    );
  }
}

async function verifyBearerToken(request: Request): Promise<ReviveAuthContext> {
  const token = readBearerToken(request);
  if (!token) {
    throw new HttpError(401, "unauthorized", "Missing bearer authentication token");
  }

  let decodedToken: admin.auth.DecodedIdToken;
  try {
    decodedToken = await admin.auth().verifyIdToken(token);
  } catch (error) {
    throw new HttpError(401, "unauthorized", "Invalid authentication token", error);
  }

  return {
    uid: decodedToken.uid,
    email: decodedToken.email,
    roles: normalizeRoles(decodedToken),
  };
}

export async function requireSupportOperatorAuth(request: Request): Promise<ReviveAuthContext> {
  const config = loadReviveConfig();
  if (config.allowUnsafeLocalAuth && request.headers["x-revive-local-role"] === "support_operator") {
    return {uid: "local-support", email: "local@operator", roles: ["support_operator"]};
  }

  const context = await verifyBearerToken(request);
  assertRole(context, SUPPORT_OPERATOR_ROLES, "support operations");
  return context;
}

export async function requireSignalSenderAuth(request: Request): Promise<ReviveAuthContext> {
  const config = loadReviveConfig();
  const secretHeader = request.headers["x-revive-signal-secret"];
  if (config.signalSharedSecret && secretHeader === config.signalSharedSecret) {
    return {uid: "signal-secret", roles: ["service_monitor"]};
  }

  if (config.allowUnsafeLocalAuth && request.headers["x-revive-local-role"] === "service_monitor") {
    return {uid: "local-signal", email: "local@signal", roles: ["service_monitor"]};
  }

  const context = await verifyBearerToken(request);
  assertRole(context, SIGNAL_SENDER_ROLES, "signal ingestion");
  return context;
}
