"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
Object.defineProperty(exports, "__esModule", { value: true });
exports.sendFumblePasswordResetEmail = exports.sendFumbleVerificationEmail = void 0;
const admin = __importStar(require("firebase-admin"));
const https_1 = require("firebase-functions/v2/https");
const params_1 = require("firebase-functions/params");
/**
 * Shared Resend key for Auth emails. Set once:
 *   firebase functions:secrets:set RESEND_API_KEY
 */
const resendApiKey = (0, params_1.defineSecret)("RESEND_API_KEY");
const CONTINUE_URL = "https://myfumble.com";
const FROM_EMAIL = "Fumble <hello@myfumble.com>";
const SUPPORT_EMAIL = "hello@myfumble.com";
/**
 * Branded HTML verification email (signed-in user).
 */
exports.sendFumbleVerificationEmail = (0, https_1.onCall)({
    invoker: "public",
    enforceAppCheck: false,
    secrets: [resendApiKey],
    timeoutSeconds: 30,
}, async (request) => {
    if (!request.auth?.uid) {
        throw new https_1.HttpsError("unauthenticated", "Authentication required.");
    }
    const apiKey = requireResendKey();
    const uid = request.auth.uid;
    const user = await admin.auth().getUser(uid);
    const email = user.email?.trim();
    if (!email) {
        throw new https_1.HttpsError("failed-precondition", "This account has no email address.");
    }
    if (user.emailVerified) {
        return { alreadyVerified: true, sent: false };
    }
    const displayName = user.displayName?.trim() || email.split("@")[0] || "there";
    const link = await generateLink("verify", email);
    await sendWithResend({
        apiKey,
        to: email,
        subject: "Verify your Fumble email",
        html: buildVerificationHtml({ displayName, email, link }),
        text: buildVerificationText({ displayName, link }),
    });
    console.info("sendFumbleVerificationEmail sent", { uid, email });
    return { alreadyVerified: false, sent: true };
});
/**
 * Branded HTML password-reset email.
 * No auth required (user is on Forgot Password). Always returns a generic
 * success shape so we don't leak whether an account exists.
 */
exports.sendFumblePasswordResetEmail = (0, https_1.onCall)({
    invoker: "public",
    enforceAppCheck: false,
    secrets: [resendApiKey],
    timeoutSeconds: 30,
}, async (request) => {
    const apiKey = requireResendKey();
    const email = String(request.data?.email ?? "")
        .trim()
        .toLowerCase();
    if (!email || !email.includes("@")) {
        throw new https_1.HttpsError("invalid-argument", "A valid email is required.");
    }
    try {
        const user = await admin.auth().getUserByEmail(email);
        const displayName = user.displayName?.trim() || email.split("@")[0] || "there";
        const link = await generateLink("reset", email);
        await sendWithResend({
            apiKey,
            to: email,
            subject: "Reset your Fumble password",
            html: buildPasswordResetHtml({ displayName, email, link }),
            text: buildPasswordResetText({ displayName, link }),
        });
        console.info("sendFumblePasswordResetEmail sent", {
            uid: user.uid,
            email,
        });
    }
    catch (error) {
        // Avoid account enumeration — log and still return sent:true.
        console.warn("sendFumblePasswordResetEmail skipped/failed", {
            email,
            error,
        });
    }
    return { sent: true };
});
function requireResendKey() {
    const apiKey = resendApiKey.value().trim();
    if (!apiKey) {
        throw new https_1.HttpsError("failed-precondition", "Auth email delivery is not configured.");
    }
    return apiKey;
}
async function generateLink(kind, email) {
    const settings = {
        url: CONTINUE_URL,
        handleCodeInApp: false,
    };
    try {
        if (kind === "verify") {
            return await admin.auth().generateEmailVerificationLink(email, settings);
        }
        return await admin.auth().generatePasswordResetLink(email, settings);
    }
    catch (error) {
        console.error(`generate${kind}Link failed`, error);
        throw new https_1.HttpsError("internal", "Could not create an email action link. Please try again.");
    }
}
async function sendWithResend(params) {
    const response = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: {
            Authorization: `Bearer ${params.apiKey}`,
            "Content-Type": "application/json",
        },
        body: JSON.stringify({
            from: FROM_EMAIL,
            to: [params.to],
            reply_to: SUPPORT_EMAIL,
            subject: params.subject,
            html: params.html,
            text: params.text,
        }),
    });
    if (!response.ok) {
        const body = await response.text();
        throw new Error(`Resend ${response.status}: ${body}`);
    }
}
function escapeHtml(value) {
    return value
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;");
}
function emailShell(params) {
    const name = escapeHtml(params.greetingName);
    const link = escapeHtml(params.link);
    return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${escapeHtml(params.title)}</title>
</head>
<body style="margin:0;padding:0;background:#14110B;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#14110B;padding:32px 16px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:560px;background:#1C1812;border:1px solid rgba(197,148,53,0.35);border-radius:20px;overflow:hidden;">
          <tr>
            <td style="padding:28px 28px 8px 28px;">
              <p style="margin:0;font-size:12px;letter-spacing:0.18em;font-weight:700;color:#C59435;text-transform:uppercase;">Fumble</p>
              <h1 style="margin:14px 0 0 0;font-size:24px;line-height:1.3;color:#F7F5EF;font-weight:800;">${escapeHtml(params.heading)}</h1>
            </td>
          </tr>
          <tr>
            <td style="padding:8px 28px 0 28px;">
              <p style="margin:0;font-size:15px;line-height:1.55;color:#D6D0C4;">
                Hi ${name},
              </p>
              ${params.bodyHtml}
            </td>
          </tr>
          <tr>
            <td align="center" style="padding:28px;">
              <a href="${link}"
                 style="display:inline-block;background:#C59435;color:#14110B;text-decoration:none;font-weight:800;font-size:14px;letter-spacing:0.08em;text-transform:uppercase;padding:14px 28px;border-radius:999px;">
                ${escapeHtml(params.ctaLabel)}
              </a>
            </td>
          </tr>
          <tr>
            <td style="padding:0 28px 24px 28px;">
              <p style="margin:0;font-size:12px;line-height:1.5;color:#9A9386;">
                If the button doesn’t work, copy and paste this link into your browser:
              </p>
              <p style="margin:8px 0 0 0;font-size:12px;line-height:1.5;word-break:break-all;">
                <a href="${link}" style="color:#C59435;">${link}</a>
              </p>
              <p style="margin:18px 0 0 0;font-size:12px;line-height:1.5;color:#9A9386;">
                ${escapeHtml(params.footerNote)}
              </p>
            </td>
          </tr>
        </table>
        <p style="margin:18px 0 0 0;font-size:11px;color:#6F685C;">
          Need help? ${SUPPORT_EMAIL}
        </p>
      </td>
    </tr>
  </table>
</body>
</html>`;
}
function buildVerificationHtml(input) {
    const email = escapeHtml(input.email);
    return emailShell({
        title: "Verify your Fumble email",
        heading: "Verify your email",
        greetingName: input.displayName,
        bodyHtml: `<p style="margin:14px 0 0 0;font-size:15px;line-height:1.55;color:#D6D0C4;">
      Confirm <strong style="color:#F7F5EF;">${email}</strong> to finish setting up your Fumble account and unlock invites.
    </p>`,
        ctaLabel: "Verify email",
        link: input.link,
        footerNote: "If you didn’t create a Fumble account, you can ignore this email.",
    });
}
function buildVerificationText(input) {
    return [
        `Hi ${input.displayName},`,
        "",
        "Verify your email to finish setting up your Fumble account.",
        "",
        `Verification link: ${input.link}`,
        "",
        "If you didn’t create a Fumble account, you can ignore this email.",
        "",
        `Need help? ${SUPPORT_EMAIL}`,
    ].join("\n");
}
function buildPasswordResetHtml(input) {
    const email = escapeHtml(input.email);
    return emailShell({
        title: "Reset your Fumble password",
        heading: "Reset your password",
        greetingName: input.displayName,
        bodyHtml: `<p style="margin:14px 0 0 0;font-size:15px;line-height:1.55;color:#D6D0C4;">
      We received a request to reset the password for <strong style="color:#F7F5EF;">${email}</strong>.
      Tap the button below to choose a new password.
    </p>`,
        ctaLabel: "Reset password",
        link: input.link,
        footerNote: "If you didn’t ask to reset your password, you can ignore this email. Your password will stay the same.",
    });
}
function buildPasswordResetText(input) {
    return [
        `Hi ${input.displayName},`,
        "",
        "We received a request to reset your Fumble password.",
        "",
        `Reset link: ${input.link}`,
        "",
        "If you didn’t ask to reset your password, you can ignore this email.",
        "",
        `Need help? ${SUPPORT_EMAIL}`,
    ].join("\n");
}
//# sourceMappingURL=sendAuthEmails.js.map