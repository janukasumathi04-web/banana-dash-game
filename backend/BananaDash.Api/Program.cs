using System.Net.Mail;
using System.Text.RegularExpressions;
using BananaDash.Api;

// Minimal API endpoints provide the HTTP boundary between the Godot/GDScript client
// and the C# services. Requests and responses use JSON over HTTP(S).
// References: https://learn.microsoft.com/aspnet/core/fundamentals/minimal-apis
// AI assistance: OpenAI ChatGPT helped review the CORS and authorization changes; code was adapted to this API.
var builder = WebApplication.CreateBuilder(args);
builder.Services.AddSingleton<Database>();
builder.Services.AddHttpClient<FirebaseAuthClient>(client => client.Timeout = TimeSpan.FromSeconds(20));

var allowedOrigins = (builder.Configuration["ALLOWED_ORIGINS"] ?? "http://localhost:8060,http://127.0.0.1:8060")
    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
builder.Services.AddCors(options => options.AddPolicy("GameClient", policy =>
    policy.WithOrigins(allowedOrigins).AllowAnyHeader().AllowAnyMethod()));

var app = builder.Build();
app.UseCors("GameClient");
// PostgreSQL is hosted separately from the free API container so player data survives restarts.
// The database connection is validated and schema migrations are applied before accepting requests.
app.Services.GetRequiredService<Database>().Initialize();

app.MapGet("/health", (FirebaseAuthClient firebase) => Results.Ok(new
{
    status = "ok",
    service = "Banana Zombie Dash API",
    firebaseConfigured = firebase.IsConfigured,
    database = "PostgreSQL",
    emailVerification = "Firebase Authentication"
}));
app.MapPost("/api/auth/register", HandleRegister);
app.MapPost("/api/auth/resend-verification", HandleResendVerification);
app.MapPost("/api/auth/verify-email", HandleVerifyEmail);
app.MapPost("/api/auth/login", HandleLogin);
app.MapPost("/api/auth/logout", HandleLogout);
app.MapGet("/api/me", HandleMe);
app.MapGet("/api/leaderboard", HandleLeaderboard);
app.MapPost("/api/scores", HandleScore);
app.MapGet("/api/admin/users", HandleAdminUsers);
app.MapGet("/api/admin/runs", HandleAdminRuns);

app.Run();

static async Task<IResult> HandleRegister(
    RegisterRequest request,
    Database db,
    FirebaseAuthClient firebase,
    CancellationToken cancellationToken)
{
    var username = (request.Username ?? string.Empty).Trim();
    var email = (request.Email ?? string.Empty).Trim().ToLowerInvariant();
    var password = request.Password ?? string.Empty;

    db.DeleteExpiredPendings();
    if (!Regex.IsMatch(username, "^[A-Za-z0-9_]{3,16}$"))
        return Results.BadRequest(new ApiMessage("Username must be 3–16 letters, numbers or underscores."));
    if (!IsValidEmail(email))
        return Results.BadRequest(new ApiMessage("Enter a valid email address."));
    if (password.Length < 8 || password.Length > 128)
        return Results.BadRequest(new ApiMessage("Password must contain 8–128 characters."));
    if (!firebase.IsConfigured)
        return Results.Problem("Firebase is not configured. Add your Firebase Web API key to backend/BananaDash.Api/.env.", statusCode: 503);
    if (db.UserExists(username, email))
        return Results.Conflict(new ApiMessage("That username or email is already registered. Please log in."));
    if (db.PendingUsernameTaken(username, email))
        return Results.Conflict(new ApiMessage("That username is being used by another pending registration."));

    var existing = db.GetPending(email);
    if (existing is not null && !existing.Username.Equals(username, StringComparison.OrdinalIgnoreCase))
        return Results.Conflict(new ApiMessage("There is already a pending registration for this email. Continue with the same username."));
    if (existing is not null && existing.ResendCount >= 8)
        return Results.Json(new ApiMessage("Too many verification emails were requested. Please try again later."), statusCode: 429);
    var auth = await firebase.CreateOrSignInAsync(email, password, cancellationToken);
    if (!auth.Success || auth.Value is null)
        return Results.Json(new ApiMessage(auth.ErrorMessage), statusCode: FirebaseStatus(auth.ErrorCode));

    // Firebase owns the password verifier. Do not persist a second copy of the
    // player's password hash in the local game database for Firebase accounts.
    const string unusedLegacySalt = "";
    const string unusedLegacyHash = "";
    var now = DateTime.UtcNow;
    var verified = await firebase.IsEmailVerifiedAsync(auth.Value.IdToken, cancellationToken);
    if (!verified.Success)
        return Results.Json(new ApiMessage(verified.ErrorMessage), statusCode: FirebaseStatus(verified.ErrorCode));

    if (existing is not null && existing.ResendAfter > now)
    {
        var refreshedPending = existing with { PasswordSalt = unusedLegacySalt, PasswordHash = unusedLegacyHash, FirebaseUid = auth.Value.LocalId };
        if (verified.Value == true)
        {
            db.SavePending(refreshedPending);
            return CreateVerifiedPlayer(db, refreshedPending);
        }
        db.SavePending(refreshedPending);
        return Results.Ok(new
        {
            message = "A verification email has already been sent. Open the link in your inbox, then return to the game.",
            email = email,
            resendAfterSeconds = Math.Max(1, (int)Math.Ceiling((existing.ResendAfter - now).TotalSeconds))
        });
    }

    var pending = new PendingRegistration(
        email, username, unusedLegacySalt, unusedLegacyHash, auth.Value.LocalId,
        now.AddDays(1), now.AddSeconds(30), existing is null ? 0 : existing.ResendCount + 1);
    db.SavePending(pending);

    if (verified.Value == true)
        return CreateVerifiedPlayer(db, pending);

    var sent = await firebase.SendVerificationEmailAsync(auth.Value.IdToken, cancellationToken);
    if (!sent.Success)
        return Results.Json(new ApiMessage(sent.ErrorMessage), statusCode: FirebaseStatus(sent.ErrorCode));

    return Results.Ok(new
    {
        message = "Firebase verification email sent. Open the link in your email, then return to the game.",
        email = email,
        resendAfterSeconds = 30
    });
}

static async Task<IResult> HandleResendVerification(
    EmailVerificationRequest request,
    Database db,
    FirebaseAuthClient firebase,
    CancellationToken cancellationToken)
{
    var email = (request.Email ?? string.Empty).Trim().ToLowerInvariant();
    var password = request.Password ?? string.Empty;
    var pending = db.GetPending(email);
    if (pending is null)
        return Results.NotFound(new ApiMessage("The pending registration was not found. Please register again."));
    if (pending.ExpiresAt <= DateTime.UtcNow)
    {
        db.DeletePending(email);
        return Results.Json(new ApiMessage("This registration expired. Please register again."), statusCode: 410);
    }
    if (pending.ResendCount >= 8)
        return Results.Json(new ApiMessage("You have reached the verification email limit. Please try again later."), statusCode: 429);
    if (pending.ResendAfter > DateTime.UtcNow)
    {
        var wait = Math.Max(1, (int)Math.Ceiling((pending.ResendAfter - DateTime.UtcNow).TotalSeconds));
        return Results.Json(new ApiMessage($"Please wait {wait} seconds before requesting another email."), statusCode: 429);
    }

    var auth = await firebase.SignInAsync(email, password, cancellationToken);
    if (!auth.Success || auth.Value is null)
        return Results.Json(new ApiMessage(auth.ErrorMessage), statusCode: FirebaseStatus(auth.ErrorCode));
    if (!auth.Value.LocalId.Equals(pending.FirebaseUid, StringComparison.Ordinal))
        return Results.Unauthorized();

    var verified = await firebase.IsEmailVerifiedAsync(auth.Value.IdToken, cancellationToken);
    if (!verified.Success)
        return Results.Json(new ApiMessage(verified.ErrorMessage), statusCode: FirebaseStatus(verified.ErrorCode));
    if (verified.Value == true)
        return Results.Ok(new { verified = true, message = "Your email is already verified. Click the confirmation button in the game." });

    var sent = await firebase.SendVerificationEmailAsync(auth.Value.IdToken, cancellationToken);
    if (!sent.Success)
        return Results.Json(new ApiMessage(sent.ErrorMessage), statusCode: FirebaseStatus(sent.ErrorCode));

    db.SavePending(pending with { ResendAfter = DateTime.UtcNow.AddSeconds(30), ResendCount = pending.ResendCount + 1 });
    return Results.Ok(new { verified = false, message = "A new verification link has been sent. Check your inbox and spam folder." });
}

static async Task<IResult> HandleVerifyEmail(
    EmailVerificationRequest request,
    Database db,
    FirebaseAuthClient firebase,
    CancellationToken cancellationToken)
{
    var email = (request.Email ?? string.Empty).Trim().ToLowerInvariant();
    var password = request.Password ?? string.Empty;
    var pending = db.GetPending(email);
    if (pending is null)
        return Results.NotFound(new ApiMessage("The pending registration was not found. Please register again."));
    if (pending.ExpiresAt <= DateTime.UtcNow)
    {
        db.DeletePending(email);
        return Results.Json(new ApiMessage("This registration expired. Please register again."), statusCode: 410);
    }

    var auth = await firebase.SignInAsync(email, password, cancellationToken);
    if (!auth.Success || auth.Value is null)
        return Results.Json(new ApiMessage(auth.ErrorMessage), statusCode: FirebaseStatus(auth.ErrorCode));
    if (!auth.Value.LocalId.Equals(pending.FirebaseUid, StringComparison.Ordinal))
        return Results.Unauthorized();

    var verified = await firebase.IsEmailVerifiedAsync(auth.Value.IdToken, cancellationToken);
    if (!verified.Success)
        return Results.Json(new ApiMessage(verified.ErrorMessage), statusCode: FirebaseStatus(verified.ErrorCode));
    if (verified.Value != true)
    {
        return Results.Json(new
        {
            verified = false,
            message = "Your email is not verified yet. Open the Firebase verification link from your email, then try again."
        }, statusCode: 202);
    }

    return CreateVerifiedPlayer(db, pending);
}

static IResult CreateVerifiedPlayer(Database db, PendingRegistration pending)
{
    if (db.UserExists(pending.Username, pending.Email))
    {
        db.DeletePending(pending.Email);
        return Results.Conflict(new ApiMessage("That username or email is already registered. Please log in."));
    }

    var token = Security.NewToken();
    var player = db.CreateUserAndSession(pending, token);
    return Results.Ok(new AuthResponse(token, player, "Your email is verified. Your Banana Zombie Dash account is ready!"));
}

static async Task<IResult> HandleLogin(
    LoginRequest request,
    Database db,
    FirebaseAuthClient firebase,
    CancellationToken cancellationToken)
{
    var identifier = (request.Identifier ?? string.Empty).Trim();
    var password = request.Password ?? string.Empty;
    db.DeleteExpiredPendings();
    var credentials = db.FindLogin(identifier);

    // Existing accounts created by earlier versions of the project remain usable.
    // New accounts authenticate through Firebase Authentication.
    if (credentials is not null && string.IsNullOrWhiteSpace(credentials.FirebaseUid))
    {
        if (!Security.VerifyPassword(password, credentials.Salt, credentials.Hash))
            return Results.Json(new ApiMessage("Email/username or password is incorrect."), statusCode: 401);
        var legacyToken = Security.NewToken();
        db.CreateSession(credentials.Id, legacyToken);
        return Results.Ok(new AuthResponse(legacyToken, db.GetPlayer(credentials.Id)!, "Welcome back!"));
    }

    var email = credentials?.Email ?? identifier.ToLowerInvariant();
    var pending = credentials is null ? db.GetPendingByIdentifier(identifier) : null;
    if (credentials is null && pending is null)
        return Results.Json(new ApiMessage("Email/username or password is incorrect."), statusCode: 401);
    if (pending is not null)
        email = pending.Email;

    var auth = await firebase.SignInAsync(email, password, cancellationToken);
    if (!auth.Success || auth.Value is null)
        return Results.Json(new ApiMessage(auth.ErrorMessage), statusCode: FirebaseStatus(auth.ErrorCode));

    var verified = await firebase.IsEmailVerifiedAsync(auth.Value.IdToken, cancellationToken);
    if (!verified.Success)
        return Results.Json(new ApiMessage(verified.ErrorMessage), statusCode: FirebaseStatus(verified.ErrorCode));
    if (verified.Value != true)
        return Results.Json(new ApiMessage("Please verify your email using the link Firebase sent before logging in."), statusCode: 403);

    if (credentials is not null)
    {
        if (!string.Equals(credentials.FirebaseUid, auth.Value.LocalId, StringComparison.Ordinal))
            return Results.Json(new ApiMessage("This Firebase account does not match the saved player account."), statusCode: 401);
        var token = Security.NewToken();
        db.CreateSession(credentials.Id, token);
        return Results.Ok(new AuthResponse(token, db.GetPlayer(credentials.Id)!, "Welcome back!"));
    }

    if (pending is null || !pending.FirebaseUid.Equals(auth.Value.LocalId, StringComparison.Ordinal))
        return Results.Json(new ApiMessage("A matching pending game registration was not found. Please register again."), statusCode: 404);

    var newToken = Security.NewToken();
    var newPlayer = db.CreateUserAndSession(pending, newToken);
    return Results.Ok(new AuthResponse(newToken, newPlayer, "Your email is verified. Welcome to the run!"));
}

static IResult HandleLogout(HttpContext context, Database db)
{
    var token = ReadBearerToken(context);
    if (token is not null) db.DeleteSession(token);
    return Results.Ok(new ApiMessage("You have been logged out."));
}

static IResult HandleMe(HttpContext context, Database db)
{
    var token = ReadBearerToken(context);
    if (token is null) return Results.Unauthorized();
    var player = db.GetPlayerBySession(token);
    return player is null ? Results.Unauthorized() : Results.Ok(new { user = player });
}

static IResult HandleLeaderboard(HttpRequest request, Database db)
{
    var requested = int.TryParse(request.Query["limit"], out var parsed) ? parsed : 50;
    return Results.Ok(new { players = db.GetLeaderboard(Math.Clamp(requested, 1, 100)) });
}

static IResult HandleScore(ScoreRequest request, HttpContext context, Database db)
{
    var token = ReadBearerToken(context);
    if (token is null) return Results.Unauthorized();
    var player = db.GetPlayerBySession(token);
    if (player is null) return Results.Unauthorized();
    if (request.Score < 0 || request.Score > 10_000_000 || request.Phase is < 1 or > 3 || request.PuzzlesSolved is < 0 or > 10_000)
        return Results.BadRequest(new ApiMessage("The submitted run data is invalid."));
    return Results.Ok(db.SubmitScore(player.Id, request.Score, request.Phase, request.PuzzlesSolved));
}

// These routes perform authorization in the API layer. Hiding the Admin button in Godot
// is only a UI convenience; the role check here is the actual security boundary.
static IResult HandleAdminUsers(HttpContext context, HttpRequest request, Database db)
{
    var player = GetRequestPlayer(context, db);
    if (player is null) return Results.Unauthorized();
    if (!string.Equals(player.Role, "admin", StringComparison.OrdinalIgnoreCase))
        return Results.Json(new ApiMessage("Administrator permission is required."), statusCode: StatusCodes.Status403Forbidden);
    var limit = int.TryParse(request.Query["limit"], out var parsed) ? Math.Clamp(parsed, 1, 100) : 50;
    return Results.Ok(new { users = db.GetAdminUsers(limit) });
}

static IResult HandleAdminRuns(HttpContext context, HttpRequest request, Database db)
{
    var player = GetRequestPlayer(context, db);
    if (player is null) return Results.Unauthorized();
    if (!string.Equals(player.Role, "admin", StringComparison.OrdinalIgnoreCase))
        return Results.Json(new ApiMessage("Administrator permission is required."), statusCode: StatusCodes.Status403Forbidden);
    var limit = int.TryParse(request.Query["limit"], out var parsed) ? Math.Clamp(parsed, 1, 100) : 50;
    return Results.Ok(new { runs = db.GetRecentRuns(limit) });
}

static PlayerDto? GetRequestPlayer(HttpContext context, Database db)
{
    var token = ReadBearerToken(context);
    return string.IsNullOrWhiteSpace(token) ? null : db.GetPlayerBySession(token);
}

static string? ReadBearerToken(HttpContext context)
{
    var header = context.Request.Headers.Authorization.ToString();
    return header.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase) ? header[7..].Trim() : null;
}

static int FirebaseStatus(string errorCode) => errorCode switch
{
    "EMAIL_EXISTS" => StatusCodes.Status409Conflict,
    "INVALID_LOGIN_CREDENTIALS" or "EMAIL_NOT_FOUND" or "INVALID_PASSWORD" => StatusCodes.Status401Unauthorized,
    "TOO_MANY_ATTEMPTS_TRY_LATER" => StatusCodes.Status429TooManyRequests,
    "FIREBASE_NOT_CONFIGURED" => StatusCodes.Status503ServiceUnavailable,
    "TIMEOUT" or "NETWORK_ERROR" => StatusCodes.Status502BadGateway,
    "OPERATION_NOT_ALLOWED" or "CONFIGURATION_NOT_FOUND" => StatusCodes.Status503ServiceUnavailable,
    _ => StatusCodes.Status400BadRequest
};

static bool IsValidEmail(string email)
{
    try { return email.Length <= 254 && new MailAddress(email).Address.Equals(email, StringComparison.OrdinalIgnoreCase); }
    catch (FormatException) { return false; }
}
