using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace BananaDash.Api;

/// <summary>
/// Firebase Authentication REST API client. Firebase handles account credentials
/// and sends the verification email; the game server only stores the Firebase UID
/// alongside its local player/leaderboard record.
/// </summary>
internal sealed class FirebaseAuthClient(HttpClient http, IConfiguration configuration, ILogger<FirebaseAuthClient> logger)
{
    // Override only in automated tests; production defaults to the official Firebase endpoint.
    private string IdentityToolkitBase =>
        (configuration["FIREBASE_AUTH_BASE_URL"] ?? "https://identitytoolkit.googleapis.com/v1").TrimEnd('/');
    private string? ApiKey => configuration["FIREBASE_API_KEY"];
    public bool IsConfigured => !string.IsNullOrWhiteSpace(ApiKey) && !ApiKey.Contains("your_firebase", StringComparison.OrdinalIgnoreCase);

    public async Task<FirebaseCallResult<FirebaseAuthPayload>> CreateOrSignInAsync(
        string email, string password, CancellationToken cancellationToken)
    {
        if (!IsConfigured)
            return FirebaseCallResult<FirebaseAuthPayload>.Fail("Firebase is not configured. Add FIREBASE_API_KEY to the backend .env file.", "FIREBASE_NOT_CONFIGURED");

        var created = await PostAsync<FirebaseAuthPayload>("accounts:signUp", new
        {
            email,
            password,
            returnSecureToken = true
        }, cancellationToken);

        if (created.Success)
            return created;

        // A previous attempt may have created the Firebase user before the player
        // finished verification. Sign in to that same Firebase account and resend.
        if (created.ErrorCode.Equals("EMAIL_EXISTS", StringComparison.OrdinalIgnoreCase))
            return await SignInAsync(email, password, cancellationToken);

        return created;
    }

    public Task<FirebaseCallResult<FirebaseAuthPayload>> SignInAsync(
        string email, string password, CancellationToken cancellationToken)
    {
        if (!IsConfigured)
            return Task.FromResult(FirebaseCallResult<FirebaseAuthPayload>.Fail(
                "Firebase is not configured. Add FIREBASE_API_KEY to the backend .env file.", "FIREBASE_NOT_CONFIGURED"));
        return PostAsync<FirebaseAuthPayload>("accounts:signInWithPassword", new
        {
            email,
            password,
            returnSecureToken = true
        }, cancellationToken);
    }

    public async Task<FirebaseCallResult<bool>> IsEmailVerifiedAsync(
        string idToken, CancellationToken cancellationToken)
    {
        var lookup = await PostAsync<FirebaseLookupPayload>("accounts:lookup", new { idToken }, cancellationToken);
        if (!lookup.Success || lookup.Value is null)
            return FirebaseCallResult<bool>.Fail(lookup.ErrorMessage, lookup.ErrorCode);

        var user = lookup.Value.Users?.FirstOrDefault();
        if (user is null)
            return FirebaseCallResult<bool>.Fail("Firebase did not return the account details.", "USER_NOT_FOUND");

        return FirebaseCallResult<bool>.Ok(user.EmailVerified);
    }

    public async Task<FirebaseCallResult<bool>> SendVerificationEmailAsync(
        string idToken, CancellationToken cancellationToken)
    {
        var sent = await PostAsync<FirebaseSimplePayload>("accounts:sendOobCode", new
        {
            requestType = "VERIFY_EMAIL",
            idToken
        }, cancellationToken);

        return sent.Success
            ? FirebaseCallResult<bool>.Ok(true)
            : FirebaseCallResult<bool>.Fail(sent.ErrorMessage, sent.ErrorCode);
    }

    private async Task<FirebaseCallResult<T>> PostAsync<T>(string endpoint, object payload, CancellationToken cancellationToken)
    {
        var url = $"{IdentityToolkitBase}/{endpoint}?key={Uri.EscapeDataString(ApiKey ?? string.Empty)}";
        try
        {
            // Preserve the anonymous payload's runtime properties. Serializing the
            // parameter as a plain object can otherwise send an empty JSON object.
            var json = JsonSerializer.Serialize(payload, payload.GetType(), JsonOptions);
            using var content = new StringContent(json, Encoding.UTF8, "application/json");
            using var response = await http.PostAsync(url, content, cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            if (response.IsSuccessStatusCode)
            {
                var value = JsonSerializer.Deserialize<T>(body, JsonOptions);
                return value is null
                    ? FirebaseCallResult<T>.Fail("Firebase returned an empty response.", "EMPTY_RESPONSE")
                    : FirebaseCallResult<T>.Ok(value);
            }

            var (code, message) = ParseFirebaseError(body);
            var friendly = FriendlyError(code, message);
            logger.LogWarning("Firebase Authentication request {Endpoint} failed with HTTP {StatusCode} ({FirebaseCode}). {FirebaseMessage}",
                endpoint, (int)response.StatusCode, code, LimitForLog(message));
            return FirebaseCallResult<T>.Fail(friendly, code);
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            throw;
        }
        catch (OperationCanceledException ex)
        {
            logger.LogError(ex, "Firebase Authentication request {Endpoint} timed out.", endpoint);
            return FirebaseCallResult<T>.Fail("Firebase did not respond in time. Please try again.", "TIMEOUT");
        }
        catch (HttpRequestException ex)
        {
            logger.LogError(ex, "Could not connect to Firebase Authentication for {Endpoint}.", endpoint);
            return FirebaseCallResult<T>.Fail("Could not connect to Firebase. Check the server's internet connection and try again.", "NETWORK_ERROR");
        }
        catch (JsonException ex)
        {
            logger.LogError(ex, "Firebase returned an unreadable response for {Endpoint}.", endpoint);
            return FirebaseCallResult<T>.Fail("Firebase returned an unexpected response.", "INVALID_RESPONSE");
        }
    }

    private static (string Code, string Message) ParseFirebaseError(string body)
    {
        try
        {
            using var document = JsonDocument.Parse(body);
            var message = document.RootElement.GetProperty("error").GetProperty("message").GetString() ?? "Firebase request failed.";
            var code = message.Split(new[] { ' ', ':' }, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault() ?? "FIREBASE_ERROR";
            return (code, message);
        }
        catch (Exception ex) when (ex is JsonException or KeyNotFoundException or InvalidOperationException)
        {
            return ("FIREBASE_ERROR", "Firebase request failed.");
        }
    }

    private static string FriendlyError(string code, string original) => code.ToUpperInvariant() switch
    {
        "EMAIL_EXISTS" => "An account already exists for this email. Log in or continue the pending registration.",
        "INVALID_LOGIN_CREDENTIALS" or "EMAIL_NOT_FOUND" or "INVALID_PASSWORD" => "The email or password is incorrect.",
        "WEAK_PASSWORD" => "Choose a stronger password (at least 8 characters).",
        "OPERATION_NOT_ALLOWED" or "CONFIGURATION_NOT_FOUND" => "Firebase Email/Password sign-in is disabled. Enable it in Firebase Console → Authentication → Sign-in method.",
        "TOO_MANY_ATTEMPTS_TRY_LATER" => "Too many attempts were made. Please wait and try again later.",
        "INVALID_ID_TOKEN" or "USER_NOT_FOUND" => "Your Firebase sign-in has expired. Please register or log in again.",
        "INVALID_EMAIL" => "Firebase rejected this email address. Check that it is entered correctly.",
        _ => string.IsNullOrWhiteSpace(original) ? "Firebase could not complete the request." : LimitForLog(original)
    };

    private static string LimitForLog(string value) => value.Length <= 500 ? value : value[..500];
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
}

internal sealed record FirebaseCallResult<T>(bool Success, T? Value, string ErrorMessage, string ErrorCode)
{
    public static FirebaseCallResult<T> Ok(T value) => new(true, value, string.Empty, string.Empty);
    public static FirebaseCallResult<T> Fail(string message, string code) => new(false, default, message, code);
}

internal sealed class FirebaseAuthPayload
{
    [JsonPropertyName("localId")] public string LocalId { get; set; } = string.Empty;
    [JsonPropertyName("idToken")] public string IdToken { get; set; } = string.Empty;
    [JsonPropertyName("email")] public string Email { get; set; } = string.Empty;
}

internal sealed class FirebaseLookupPayload
{
    [JsonPropertyName("users")] public List<FirebaseUserPayload>? Users { get; set; }
}

internal sealed class FirebaseUserPayload
{
    [JsonPropertyName("localId")] public string LocalId { get; set; } = string.Empty;
    [JsonPropertyName("email")] public string Email { get; set; } = string.Empty;
    [JsonPropertyName("emailVerified")] public bool EmailVerified { get; set; }
}

internal sealed class FirebaseSimplePayload
{
    [JsonPropertyName("email")] public string Email { get; set; } = string.Empty;
}
