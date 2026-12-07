// Supabase Edge Function: send-password-reset
// Generates an official Supabase Auth recovery link and sends it via Hostinger SMTP.
//
// Deploy: supabase functions deploy send-password-reset --no-verify-jwt

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.9.16";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const SMTP_HOST = Deno.env.get("SMTP_HOST") ?? "smtp.hostinger.com";
const SMTP_PORT = Number(Deno.env.get("SMTP_PORT") ?? "465");
const SMTP_USER = Deno.env.get("SMTP_USER") ?? "hello@savereats.com";
const SMTP_PASS = Deno.env.get("SMTP_PASS") ?? "";
const FROM_NAME = Deno.env.get("SMTP_FROM_NAME") ?? "SaverEats";

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  try {
    const { email, redirectTo } = await req.json();
    const cleanEmail = String(email ?? "").trim().toLowerCase();

    if (!cleanEmail || !cleanEmail.includes("@")) {
      return new Response(
        JSON.stringify({ success: false, error: "Please enter a valid email address." }),
        { status: 400, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
      );
    }

    if (!SMTP_PASS) {
      return new Response(
        JSON.stringify({ success: false, error: "SMTP is not configured on the server." }),
        { status: 500, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
      );
    }

    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const targetRedirect = typeof redirectTo === "string" && redirectTo.trim().length > 0
      ? redirectTo.trim()
      : "https://savereats.com";

    const { data, error } = await supabaseAdmin.auth.admin.generateLink({
      type: "recovery",
      email: cleanEmail,
      options: { redirectTo: targetRedirect },
    });

    if (error) {
      // Do not leak whether an email exists; log server-side and return generic success
      // for "User not found", or surface real errors.
      const msg = error.message ?? "";
      if (msg.toLowerCase().includes("user not found") || msg.toLowerCase().includes("not found")) {
        console.log(`Password reset requested for unregistered email: ${cleanEmail}`);
        return new Response(
          JSON.stringify({ success: true, message: "If an account exists, a reset link has been sent." }),
          { status: 200, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
        );
      }
      console.error("generateLink error:", error);
      return new Response(
        JSON.stringify({ success: false, error: msg || "Could not generate reset link." }),
        { status: 500, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
      );
    }

    const hashedToken = data?.properties?.hashed_token;
    if (!hashedToken) {
      return new Response(
        JSON.stringify({ success: false, error: "Failed to create recovery link." }),
        { status: 500, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
      );
    }

    // 100% SaverEats-branded URL (no supabase.co link anywhere in the email)
    const resetUrl = `https://savereats.com/reset-password.html?token_hash=${encodeURIComponent(hashedToken)}&type=recovery`;

    const transporter = nodemailer.createTransport({
      host: SMTP_HOST,
      port: SMTP_PORT,
      secure: SMTP_PORT === 465,
      auth: { user: SMTP_USER, pass: SMTP_PASS },
    });

    const html = `
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"></head>
<body style="margin:0;padding:0;background:#F6F8F6;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;">
  <div style="max-width:560px;margin:32px auto;background:#FFFFFF;border-radius:18px;overflow:hidden;border:1px solid #E5E7EB;">
    <div style="background:#0F3D26;padding:28px 32px;text-align:center;">
      <div style="display:inline-block;background:#FFFFFF;padding:8px 16px;border-radius:10px;font-weight:900;font-size:20px;color:#0F3D26;letter-spacing:-0.4px;">
        Saver<span style="color:#F59E0B;">eats</span>
      </div>
      <h1 style="color:#FFFFFF;font-size:22px;margin:18px 0 0;font-weight:800;">Reset Your Password</h1>
    </div>
    <div style="padding:32px;color:#1F2937;line-height:1.6;">
      <p style="margin:0 0 16px;font-size:15px;">We received a request to reset the password for your SaverEats account (<strong>${cleanEmail}</strong>).</p>
      <p style="margin:0 0 24px;font-size:15px;">Click the button below to choose a new password on savereats.com:</p>
      <div style="text-align:center;margin:28px 0;">
        <a href="${resetUrl}" style="display:inline-block;background:#1A7A42;color:#FFFFFF;text-decoration:none;font-weight:800;font-size:15px;padding:14px 30px;border-radius:12px;">Reset Password</a>
      </div>
      <p style="margin:0 0 8px;font-size:12.5px;color:#6B7280;">Or open this link in your browser:</p>
      <p style="margin:0 0 20px;font-size:12px;word-break:break-all;"><a href="${resetUrl}" style="color:#1A7A42;">${resetUrl}</a></p>
      <p style="margin:0;font-size:12.5px;color:#6B7280;">If you didn't request this, you can safely ignore this email. Need help? Reply to this email or call/WhatsApp 059 1953 409.</p>
    </div>
  </div>
</body>
</html>`;

    const info = await transporter.sendMail({
      from: `"${FROM_NAME}" <${SMTP_USER}>`,
      replyTo: SMTP_USER,
      to: cleanEmail,
      subject: "Reset your SaverEats password",
      html,
      text: `Reset your SaverEats password by opening this link:\n\n${resetUrl}\n\nIf you didn't request this, you can safely ignore this email.\n\nSaverEats Ghana — https://savereats.com`,
    });

    console.log(`Password reset email sent via Hostinger SMTP to ${cleanEmail} (${info.messageId})`);
    return new Response(
      JSON.stringify({ success: true, messageId: info.messageId }),
      { status: 200, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
    );
  } catch (err) {
    console.error("send-password-reset error:", err);
    return new Response(
      JSON.stringify({ success: false, error: err?.message ?? "Failed to send reset email." }),
      { status: 500, headers: { ...CORS_HEADERS, "Content-Type": "application/json" } }
    );
  }
});
