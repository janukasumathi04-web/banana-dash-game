const FIREBASE_BASE = "https://identitytoolkit.googleapis.com/v1";
const json = (data, status = 200, origin = null) => {
  const headers = { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" };
  if (origin) { headers["Access-Control-Allow-Origin"] = origin; headers["Vary"] = "Origin"; }
  return new Response(JSON.stringify(data), { status, headers });
};
const nowIso = () => new Date().toISOString();
const dateAfter = (seconds) => new Date(Date.now() + seconds * 1000).toISOString();
const safeEmail = (value) => String(value || "").trim().toLowerCase();
const validEmail = (value) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value) && value.length <= 254;
function readBearer(request) {
  const value = request.headers.get("Authorization") || "";
  return value.toLowerCase().startsWith("bearer ") ? value.slice(7).trim() : null;
}
function randomToken() {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}
async function tokenHash(token) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  return [...new Uint8Array(digest)].map((n) => n.toString(16).padStart(2, "0")).join("").toUpperCase();
}
async function firebase(env, endpoint, payload) {
  if (!env.FIREBASE_API_KEY) return { ok: false, code: "FIREBASE_NOT_CONFIGURED", message: "Firebase is not configured. Add FIREBASE_API_KEY to the Pages Functions secrets." };
  try {
    const response = await fetch(FIREBASE_BASE + "/" + endpoint + "?key=" + encodeURIComponent(env.FIREBASE_API_KEY), {
      method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload)
    });
    const body = await response.json().catch(() => ({}));
    if (response.ok) return { ok: true, value: body };
    const raw = body && body.error ? body.error.message : "Firebase request failed.";
    const code = String(raw).split(/[ :]/)[0] || "FIREBASE_ERROR";
    const messages = {
      EMAIL_EXISTS: "An account already exists for this email. Log in or continue the pending registration.",
      INVALID_LOGIN_CREDENTIALS: "The email or password is incorrect.",
      EMAIL_NOT_FOUND: "The email or password is incorrect.",
      INVALID_PASSWORD: "The email or password is incorrect.",
      WEAK_PASSWORD: "Choose a stronger password (at least 8 characters).",
      OPERATION_NOT_ALLOWED: "Firebase Email/Password sign-in is disabled. Enable it in Firebase Console → Authentication → Sign-in method.",
      CONFIGURATION_NOT_FOUND: "Firebase Authentication is not configured for this project.",
      TOO_MANY_ATTEMPTS_TRY_LATER: "Too many attempts were made. Please wait and try again later.",
      INVALID_ID_TOKEN: "Your Firebase sign-in has expired. Please log in again.",
      USER_NOT_FOUND: "The Firebase account was not found.",
      INVALID_EMAIL: "Firebase rejected this email address. Check that it is entered correctly."
    };
    return { ok: false, code, status: response.status, message: messages[code] || String(raw).slice(0, 500) };
  } catch {
    return { ok: false, code: "NETWORK_ERROR", status: 502, message: "Could not connect to Firebase. Please try again." };
  }
}
const signIn = (env, email, password) => firebase(env, "accounts:signInWithPassword", { email, password, returnSecureToken: true });
async function createOrSignIn(env, email, password) {
  const created = await firebase(env, "accounts:signUp", { email, password, returnSecureToken: true });
  return !created.ok && created.code === "EMAIL_EXISTS" ? signIn(env, email, password) : created;
}
async function isVerified(env, idToken) {
  const lookup = await firebase(env, "accounts:lookup", { idToken });
  if (!lookup.ok) return lookup;
  const user = lookup.value && lookup.value.users && lookup.value.users[0];
  if (!user) return { ok: false, code: "USER_NOT_FOUND", message: "Firebase did not return the account details." };
  return { ok: true, value: { verified: Boolean(user.emailVerified), uid: user.localId, email: user.email } };
}
const sendVerification = (env, idToken) => firebase(env, "accounts:sendOobCode", { requestType: "VERIFY_EMAIL", idToken });
function firebaseStatus(code) {
  if (code === "EMAIL_EXISTS") return 409;
  if (["INVALID_LOGIN_CREDENTIALS", "EMAIL_NOT_FOUND", "INVALID_PASSWORD"].includes(code)) return 401;
  if (code === "TOO_MANY_ATTEMPTS_TRY_LATER") return 429;
  if (["FIREBASE_NOT_CONFIGURED", "OPERATION_NOT_ALLOWED", "CONFIGURATION_NOT_FOUND"].includes(code)) return 503;
  if (code === "NETWORK_ERROR") return 502;
  return 400;
}
async function playerById(db, id) {
  const row = await db.prepare("SELECT id, username, email, best_score, farthest_phase, puzzles_solved FROM users WHERE id = ?").bind(id).first();
  if (!row) return null;
  const rank = await db.prepare("SELECT COUNT(*) + 1 AS rank FROM users WHERE best_score > ? OR (best_score = ? AND lower(username) < lower(?))").bind(row.best_score, row.best_score, row.username).first();
  return {
    id: Number(row.id), username: row.username, email: row.email,
    bestScore: Number(row.best_score), farthestPhase: Number(row.farthest_phase),
    puzzlesSolved: Number(row.puzzles_solved), rank: Number((rank && rank.rank) || 1)
  };
}
async function playerByIdentifier(db, identifier) {
  return db.prepare("SELECT id, username, email, firebase_uid FROM users WHERE lower(username) = lower(?) OR lower(email) = lower(?) LIMIT 1").bind(identifier, identifier).first();
}
async function pendingByEmail(db, email) {
  return db.prepare("SELECT email, username, firebase_uid, expires_at, resend_after, resend_count FROM pending_registrations WHERE lower(email) = lower(?)").bind(email).first();
}
async function pendingByIdentifier(db, identifier) {
  return db.prepare("SELECT email, username, firebase_uid, expires_at, resend_after, resend_count FROM pending_registrations WHERE lower(email) = lower(?) OR lower(username) = lower(?) LIMIT 1").bind(identifier, identifier).first();
}
async function createSession(db, userId) {
  const token = randomToken();
  const hash = await tokenHash(token);
  await db.prepare("INSERT INTO sessions (token_hash, user_id, expires_at, created_at) VALUES (?, ?, ?, ?)")
    .bind(hash, userId, dateAfter(30 * 24 * 60 * 60), nowIso()).run();
  return token;
}
async function createVerifiedPlayer(db, pending) {
  const existing = await db.prepare("SELECT id FROM users WHERE lower(username) = lower(?) OR lower(email) = lower(?) LIMIT 1")
    .bind(pending.username, pending.email).first();
  if (existing) {
    await db.prepare("DELETE FROM pending_registrations WHERE lower(email) = lower(?)").bind(pending.email).run();
    return { response: json({ message: "That username or email is already registered. Please log in." }, 409) };
  }
  const created = await db.prepare(
    "INSERT INTO users (username, email, password_salt, password_hash, best_score, farthest_phase, puzzles_solved, created_at, firebase_uid) VALUES (?, ?, '', '', 0, 0, 0, ?, ?)"
  ).bind(pending.username, pending.email, nowIso(), pending.firebase_uid).run();
  const userId = Number(created.meta.last_row_id);
  const token = await createSession(db, userId);
  await db.prepare("DELETE FROM pending_registrations WHERE lower(email) = lower(?)").bind(pending.email).run();
  return { response: json({ token, user: await playerById(db, userId), message: "Your email is verified. Your Banana Zombie Dash account is ready!" }) };
}
async function register(request, env) {
  const body = await request.json().catch(() => ({}));
  const username = String(body.username || "").trim();
  const email = safeEmail(body.email);
  const password = String(body.password || "");
  await env.DB.prepare("DELETE FROM pending_registrations WHERE expires_at <= ?").bind(nowIso()).run();
  if (!/^[A-Za-z0-9_]{3,16}$/.test(username)) return json({ message: "Username must be 3–16 letters, numbers or underscores." }, 400);
  if (!validEmail(email)) return json({ message: "Enter a valid email address." }, 400);
  if (password.length < 8 || password.length > 128) return json({ message: "Password must contain 8–128 characters." }, 400);
  const userExists = await env.DB.prepare("SELECT id FROM users WHERE lower(username) = lower(?) OR lower(email) = lower(?) LIMIT 1").bind(username, email).first();
  if (userExists) return json({ message: "That username or email is already registered. Please log in." }, 409);
  const usernameUsed = await env.DB.prepare("SELECT email FROM pending_registrations WHERE lower(username) = lower(?) AND lower(email) <> lower(?) LIMIT 1").bind(username, email).first();
  if (usernameUsed) return json({ message: "That username is being used by another pending registration." }, 409);
  let pending = await pendingByEmail(env.DB, email);
  if (pending && pending.username.toLowerCase() !== username.toLowerCase()) return json({ message: "There is already a pending registration for this email. Continue with the same username." }, 409);
  if (pending && Number(pending.resend_count) >= 8) return json({ message: "Too many verification emails were requested. Please try again later." }, 429);
  const auth = await createOrSignIn(env, email, password);
  if (!auth.ok) return json({ message: auth.message }, firebaseStatus(auth.code));
  const verified = await isVerified(env, auth.value.idToken);
  if (!verified.ok) return json({ message: verified.message }, firebaseStatus(verified.code));
  const now = Date.now();
  if (pending && Date.parse(pending.resend_after) > now) {
    pending = { ...pending, firebase_uid: auth.value.localId };
    if (verified.value.verified) return (await createVerifiedPlayer(env.DB, pending)).response;
    await env.DB.prepare("UPDATE pending_registrations SET firebase_uid = ? WHERE lower(email) = lower(?)").bind(auth.value.localId, email).run();
    return json({ message: "A verification email has already been sent. Open the link in your inbox, then return to the game.", email, resendAfterSeconds: Math.max(1, Math.ceil((Date.parse(pending.resend_after) - now) / 1000)) });
  }
  const record = {
    email, username, firebase_uid: auth.value.localId,
    expires_at: dateAfter(24 * 60 * 60), resend_after: dateAfter(30),
    resend_count: pending ? Number(pending.resend_count) + 1 : 0
  };
  await env.DB.prepare(
    "INSERT INTO pending_registrations (email, username, firebase_uid, expires_at, resend_after, resend_count) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(email) DO UPDATE SET username=excluded.username, firebase_uid=excluded.firebase_uid, expires_at=excluded.expires_at, resend_after=excluded.resend_after, resend_count=excluded.resend_count"
  ).bind(record.email, record.username, record.firebase_uid, record.expires_at, record.resend_after, record.resend_count).run();
  if (verified.value.verified) return (await createVerifiedPlayer(env.DB, record)).response;
  const sent = await sendVerification(env, auth.value.idToken);
  if (!sent.ok) return json({ message: sent.message }, firebaseStatus(sent.code));
  return json({ message: "Firebase verification email sent. Open the link in your email, then return to the game.", email, resendAfterSeconds: 30 });
}
async function resendVerification(request, env) {
  const body = await request.json().catch(() => ({}));
  const email = safeEmail(body.email);
  const password = String(body.password || "");
  const pending = await pendingByEmail(env.DB, email);
  if (!pending) return json({ message: "The pending registration was not found. Please register again." }, 404);
  if (Date.parse(pending.expires_at) <= Date.now()) {
    await env.DB.prepare("DELETE FROM pending_registrations WHERE lower(email) = lower(?)").bind(email).run();
    return json({ message: "This registration expired. Please register again." }, 410);
  }
  if (Number(pending.resend_count) >= 8) return json({ message: "You have reached the verification email limit. Please try again later." }, 429);
  if (Date.parse(pending.resend_after) > Date.now()) {
    const wait = Math.max(1, Math.ceil((Date.parse(pending.resend_after) - Date.now()) / 1000));
    return json({ message: "Please wait " + wait + " seconds before requesting another email." }, 429);
  }
  const auth = await signIn(env, email, password);
  if (!auth.ok) return json({ message: auth.message }, firebaseStatus(auth.code));
  if (auth.value.localId !== pending.firebase_uid) return json({ message: "The Firebase account does not match this pending registration." }, 401);
  const verified = await isVerified(env, auth.value.idToken);
  if (!verified.ok) return json({ message: verified.message }, firebaseStatus(verified.code));
  if (verified.value.verified) return json({ verified: true, message: "Your email is already verified. Click the confirmation button in the game." });
  const sent = await sendVerification(env, auth.value.idToken);
  if (!sent.ok) return json({ message: sent.message }, firebaseStatus(sent.code));
  await env.DB.prepare("UPDATE pending_registrations SET resend_after = ?, resend_count = resend_count + 1 WHERE lower(email) = lower(?)").bind(dateAfter(30), email).run();
  return json({ verified: false, message: "A new verification link has been sent. Check your inbox and spam folder." });
}
async function verifyEmail(request, env) {
  const body = await request.json().catch(() => ({}));
  const email = safeEmail(body.email);
  const password = String(body.password || "");
  const pending = await pendingByEmail(env.DB, email);
  if (!pending) return json({ message: "The pending registration was not found. Please register again." }, 404);
  if (Date.parse(pending.expires_at) <= Date.now()) {
    await env.DB.prepare("DELETE FROM pending_registrations WHERE lower(email) = lower(?)").bind(email).run();
    return json({ message: "This registration expired. Please register again." }, 410);
  }
  const auth = await signIn(env, email, password);
  if (!auth.ok) return json({ message: auth.message }, firebaseStatus(auth.code));
  if (auth.value.localId !== pending.firebase_uid) return json({ message: "The Firebase account does not match this pending registration." }, 401);
  const verified = await isVerified(env, auth.value.idToken);
  if (!verified.ok) return json({ message: verified.message }, firebaseStatus(verified.code));
  if (!verified.value.verified) return json({ verified: false, message: "Your email is not verified yet. Open the Firebase verification link from your email, then try again." }, 202);
  return (await createVerifiedPlayer(env.DB, pending)).response;
}
async function login(request, env) {
  const body = await request.json().catch(() => ({}));
  const identifier = String(body.identifier || "").trim();
  const password = String(body.password || "");
  const player = await playerByIdentifier(env.DB, identifier);
  const pending = player ? null : await pendingByIdentifier(env.DB, identifier);
  if (!player && !pending) return json({ message: "Email/username or password is incorrect." }, 401);
  const email = player ? player.email : pending.email;
  const auth = await signIn(env, email, password);
  if (!auth.ok) return json({ message: auth.message }, firebaseStatus(auth.code));
  const verified = await isVerified(env, auth.value.idToken);
  if (!verified.ok) return json({ message: verified.message }, firebaseStatus(verified.code));
  if (!verified.value.verified) return json({ message: "Please verify your email using the link Firebase sent before logging in." }, 403);
  if (player) {
    if (player.firebase_uid && player.firebase_uid !== auth.value.localId) return json({ message: "This Firebase account does not match the saved player account." }, 401);
    const token = await createSession(env.DB, player.id);
    return json({ token, user: await playerById(env.DB, player.id), message: "Welcome back!" });
  }
  if (!pending || pending.firebase_uid !== auth.value.localId) return json({ message: "A matching pending game registration was not found. Please register again." }, 404);
  return (await createVerifiedPlayer(env.DB, pending)).response;
}
async function getPlayerBySession(db, rawToken) {
  const hash = await tokenHash(rawToken);
  const row = await db.prepare("SELECT users.id FROM sessions INNER JOIN users ON users.id = sessions.user_id WHERE sessions.token_hash = ? AND sessions.expires_at > ?").bind(hash, nowIso()).first();
  return row ? playerById(db, row.id) : null;
}
async function logout(request, env) {
  const token = readBearer(request);
  if (token) await env.DB.prepare("DELETE FROM sessions WHERE token_hash = ?").bind(await tokenHash(token)).run();
  return json({ message: "You have been logged out." });
}
async function me(request, env) {
  const token = readBearer(request);
  if (!token) return json({ message: "Authentication is required." }, 401);
  const user = await getPlayerBySession(env.DB, token);
  return user ? json({ user }) : json({ message: "Your session is invalid or expired." }, 401);
}
async function leaderboard(request, env) {
  const raw = new URL(request.url).searchParams.get("limit") || "50";
  const limit = Math.max(1, Math.min(100, Number.parseInt(raw, 10) || 50));
  const result = await env.DB.prepare(
    "SELECT id, username, best_score, farthest_phase, puzzles_solved, ROW_NUMBER() OVER (ORDER BY best_score DESC, lower(username) ASC) AS player_rank FROM users ORDER BY best_score DESC, lower(username) ASC LIMIT ?"
  ).bind(limit).all();
  return json({ players: (result.results || []).map((row) => ({
    id: Number(row.id), username: row.username, bestScore: Number(row.best_score),
    farthestPhase: Number(row.farthest_phase), puzzlesSolved: Number(row.puzzles_solved), rank: Number(row.player_rank)
  })) });
}
async function submitScore(request, env) {
  const token = readBearer(request);
  if (!token) return json({ message: "Authentication is required." }, 401);
  const user = await getPlayerBySession(env.DB, token);
  if (!user) return json({ message: "Your session is invalid or expired." }, 401);
  const body = await request.json().catch(() => ({}));
  const score = Number(body.score);
  const phase = Number(body.phase);
  const puzzlesSolved = Number(body.puzzlesSolved);
  if (!Number.isInteger(score) || score < 0 || score > 10000000 ||
      !Number.isInteger(phase) || phase < 1 || phase > 3 ||
      !Number.isInteger(puzzlesSolved) || puzzlesSolved < 0 || puzzlesSolved > 10000) {
    return json({ message: "The submitted run data is invalid." }, 400);
  }
  const before = user.bestScore;
  await env.DB.batch([
    env.DB.prepare("UPDATE users SET best_score = MAX(best_score, ?), farthest_phase = MAX(farthest_phase, ?), puzzles_solved = puzzles_solved + ? WHERE id = ?").bind(score, phase, puzzlesSolved, user.id),
    env.DB.prepare("INSERT INTO runs (user_id, score, phase, puzzles_solved, created_at) VALUES (?, ?, ?, ?, ?)").bind(user.id, score, phase, puzzlesSolved, nowIso())
  ]);
  const updated = await playerById(env.DB, user.id);
  return json({ bestBefore: before, best: updated.bestScore, newBest: score > before, rank: updated.rank, user: updated });
}
export async function onRequest(context) {
  const request = context.request;
  const env = context.env;
  const url = new URL(request.url);
  const origin = request.headers.get("Origin");
  if (origin && origin !== url.origin) return json({ message: "Cross-origin request is not allowed." }, 403);
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: {
      "Access-Control-Allow-Origin": url.origin, "Access-Control-Allow-Methods": "GET,POST,OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type,Authorization", "Vary": "Origin"
    }});
  }
  if (!env.DB) return json({ message: "The D1 database binding 'DB' is not configured." }, 503, origin);
  try {
    const path = url.pathname.replace(/\/+$/, "");
    if (path === "/api/health" && request.method === "GET") {
      return json({ status: "ok", service: "Banana Zombie Dash API", firebaseConfigured: Boolean(env.FIREBASE_API_KEY), database: "Cloudflare D1", emailVerification: "Firebase Authentication" }, 200, origin);
    }
    let response;
    if (path === "/api/auth/register" && request.method === "POST") response = await register(request, env);
    else if (path === "/api/auth/resend-verification" && request.method === "POST") response = await resendVerification(request, env);
    else if (path === "/api/auth/verify-email" && request.method === "POST") response = await verifyEmail(request, env);
    else if (path === "/api/auth/login" && request.method === "POST") response = await login(request, env);
    else if (path === "/api/auth/logout" && request.method === "POST") response = await logout(request, env);
    else if (path === "/api/me" && request.method === "GET") response = await me(request, env);
    else if (path === "/api/leaderboard" && request.method === "GET") response = await leaderboard(request, env);
    else if (path === "/api/scores" && request.method === "POST") response = await submitScore(request, env);
    else response = json({ message: "Endpoint not found." }, 404);
    if (origin) {
      const headers = new Headers(response.headers);
      headers.set("Access-Control-Allow-Origin", origin);
      headers.set("Vary", "Origin");
      response = new Response(response.body, { status: response.status, headers });
    }
    return response;
  } catch (error) {
    console.error("Banana Zombie Dash API error:", error);
    return json({ message: "The game server could not complete that request. Please try again." }, 500, origin);
  }
}
