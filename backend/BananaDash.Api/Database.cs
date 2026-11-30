using Microsoft.Data.Sqlite;
using System.Globalization;

namespace BananaDash.Api;

internal sealed class Database
{
    private readonly string _connectionString;
    private readonly HashSet<string> _adminEmails;

    public Database(IConfiguration configuration)
    {
        _connectionString = BuildConnectionString(configuration);
        _adminEmails = (configuration["ADMIN_EMAILS"] ?? string.Empty)
            .Split([',', ';'], StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Select(email => email.ToLowerInvariant())
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
    }

    private static string BuildConnectionString(IConfiguration configuration)
    {
        var configured = configuration["DB_PATH"];
        var path = string.IsNullOrWhiteSpace(configured)
            ? Path.Combine(Directory.GetCurrentDirectory(), "data", "banana_dash.db")
            : Path.GetFullPath(configured);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        return new SqliteConnectionStringBuilder { DataSource = path, ForeignKeys = true }.ToString();
    }

    public SqliteConnection Open()
    {
        var connection = new SqliteConnection(_connectionString);
        connection.Open();
        return connection;
    }

    public void Initialize()
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = """
            PRAGMA journal_mode = WAL;
            PRAGMA foreign_keys = ON;
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                username TEXT NOT NULL COLLATE NOCASE UNIQUE,
                email TEXT NOT NULL COLLATE NOCASE UNIQUE,
                password_salt TEXT NOT NULL,
                password_hash TEXT NOT NULL,
                best_score INTEGER NOT NULL DEFAULT 0,
                farthest_phase INTEGER NOT NULL DEFAULT 0,
                puzzles_solved INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                firebase_uid TEXT NULL,
                role TEXT NOT NULL DEFAULT 'player'
            );
            CREATE TABLE IF NOT EXISTS pending_registrations (
                email TEXT PRIMARY KEY COLLATE NOCASE,
                username TEXT NOT NULL COLLATE NOCASE UNIQUE,
                password_salt TEXT NOT NULL,
                password_hash TEXT NOT NULL,
                otp_salt TEXT NOT NULL DEFAULT '',
                otp_hash TEXT NOT NULL DEFAULT '',
                expires_at TEXT NOT NULL,
                resend_after TEXT NOT NULL,
                attempts INTEGER NOT NULL DEFAULT 0,
                resend_count INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                firebase_uid TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE IF NOT EXISTS sessions (
                token_hash TEXT PRIMARY KEY,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                expires_at TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS runs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                score INTEGER NOT NULL,
                phase INTEGER NOT NULL,
                puzzles_solved INTEGER NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_users_leaderboard ON users(best_score DESC, username COLLATE NOCASE ASC);
            CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions(user_id);
            CREATE INDEX IF NOT EXISTS idx_runs_user ON runs(user_id, created_at DESC);
            """;
        command.ExecuteNonQuery();

        // Migrate databases created by earlier OTP/Resend project versions.
        EnsureColumn(connection, "users", "firebase_uid", "TEXT NULL");
        EnsureColumn(connection, "users", "role", "TEXT NOT NULL DEFAULT 'player'");
        EnsureColumn(connection, "pending_registrations", "firebase_uid", "TEXT NOT NULL DEFAULT ''");
        using var cleanup = connection.CreateCommand();
        cleanup.CommandText = "DELETE FROM pending_registrations WHERE firebase_uid IS NULL OR firebase_uid = ''";
        cleanup.ExecuteNonQuery(); // Old OTP-only pending records cannot be verified by Firebase.
        using var index = connection.CreateCommand();
        index.CommandText = "CREATE UNIQUE INDEX IF NOT EXISTS idx_users_firebase_uid ON users(firebase_uid) WHERE firebase_uid IS NOT NULL AND firebase_uid <> ''";
        index.ExecuteNonQuery();

        // Default to player on every start, then grant admin only through server configuration.
        using var resetRoles = connection.CreateCommand();
        resetRoles.CommandText = "UPDATE users SET role = 'player'";
        resetRoles.ExecuteNonQuery();
        foreach (var email in _adminEmails)
        {
            using var grantAdmin = connection.CreateCommand();
            grantAdmin.CommandText = "UPDATE users SET role = 'admin' WHERE email = $email COLLATE NOCASE";
            grantAdmin.Parameters.AddWithValue("$email", email);
            grantAdmin.ExecuteNonQuery();
        }
    }

    private static void EnsureColumn(SqliteConnection connection, string table, string column, string definition)
    {
        using var info = connection.CreateCommand();
        info.CommandText = $"PRAGMA table_info({table})";
        using var reader = info.ExecuteReader();
        while (reader.Read())
        {
            if (reader.GetString(1).Equals(column, StringComparison.OrdinalIgnoreCase))
                return;
        }
        reader.Close();
        using var alter = connection.CreateCommand();
        alter.CommandText = $"ALTER TABLE {table} ADD COLUMN {column} {definition}";
        alter.ExecuteNonQuery();
    }

    public void DeleteExpiredPendings()
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "DELETE FROM pending_registrations WHERE expires_at <= $now";
        command.Parameters.AddWithValue("$now", DateText(DateTime.UtcNow));
        command.ExecuteNonQuery();
    }

    public bool UserExists(string username, string email)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT EXISTS(SELECT 1 FROM users WHERE username = $username COLLATE NOCASE OR email = $email COLLATE NOCASE)";
        command.Parameters.AddWithValue("$username", username);
        command.Parameters.AddWithValue("$email", email);
        return Convert.ToInt32(command.ExecuteScalar(), CultureInfo.InvariantCulture) == 1;
    }

    public bool PendingUsernameTaken(string username, string email)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT EXISTS(SELECT 1 FROM pending_registrations WHERE username = $username COLLATE NOCASE AND email <> $email COLLATE NOCASE)";
        command.Parameters.AddWithValue("$username", username);
        command.Parameters.AddWithValue("$email", email);
        return Convert.ToInt32(command.ExecuteScalar(), CultureInfo.InvariantCulture) == 1;
    }

    public PendingRegistration? GetPending(string email) => GetPendingBySql(
        "SELECT email, username, password_salt, password_hash, firebase_uid, expires_at, resend_after, resend_count FROM pending_registrations WHERE email = $id COLLATE NOCASE", email);

    public PendingRegistration? GetPendingByIdentifier(string identifier) => GetPendingBySql(
        "SELECT email, username, password_salt, password_hash, firebase_uid, expires_at, resend_after, resend_count FROM pending_registrations WHERE email = $id COLLATE NOCASE OR username = $id COLLATE NOCASE LIMIT 1", identifier);

    private PendingRegistration? GetPendingBySql(string sql, string identifier)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = sql;
        command.Parameters.AddWithValue("$id", identifier);
        using var reader = command.ExecuteReader();
        if (!reader.Read()) return null;
        return new PendingRegistration(
            reader.GetString(0), reader.GetString(1), reader.GetString(2), reader.GetString(3),
            reader.GetString(4), ParseDate(reader.GetString(5)), ParseDate(reader.GetString(6)), reader.GetInt32(7));
    }

    public void SavePending(PendingRegistration pending)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = """
            INSERT INTO pending_registrations(email, username, password_salt, password_hash, otp_salt, otp_hash,
                expires_at, resend_after, attempts, resend_count, created_at, firebase_uid)
            VALUES($email, $username, $passwordSalt, $passwordHash, '', '', $expires, $resend, 0, $resendCount, $created, $firebaseUid)
            ON CONFLICT(email) DO UPDATE SET username=excluded.username, password_salt=excluded.password_salt,
                password_hash=excluded.password_hash, otp_salt='', otp_hash='', expires_at=excluded.expires_at,
                resend_after=excluded.resend_after, attempts=0, resend_count=excluded.resend_count,
                created_at=excluded.created_at, firebase_uid=excluded.firebase_uid;
            """;
        command.Parameters.AddWithValue("$email", pending.Email);
        command.Parameters.AddWithValue("$username", pending.Username);
        command.Parameters.AddWithValue("$passwordSalt", pending.PasswordSalt);
        command.Parameters.AddWithValue("$passwordHash", pending.PasswordHash);
        command.Parameters.AddWithValue("$expires", DateText(pending.ExpiresAt));
        command.Parameters.AddWithValue("$resend", DateText(pending.ResendAfter));
        command.Parameters.AddWithValue("$resendCount", pending.ResendCount);
        command.Parameters.AddWithValue("$created", DateText(DateTime.UtcNow));
        command.Parameters.AddWithValue("$firebaseUid", pending.FirebaseUid);
        command.ExecuteNonQuery();
    }

    public void DeletePending(string email)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "DELETE FROM pending_registrations WHERE email = $email COLLATE NOCASE";
        command.Parameters.AddWithValue("$email", email);
        command.ExecuteNonQuery();
    }

    public PlayerDto CreateUserAndSession(PendingRegistration pending, string rawToken)
    {
        using var connection = Open();
        using var transaction = connection.BeginTransaction();
        long userId;
        using (var insert = connection.CreateCommand())
        {
            insert.Transaction = transaction;
            insert.CommandText = "INSERT INTO users(username,email,password_salt,password_hash,created_at,firebase_uid,role) VALUES($username,$email,$salt,$hash,$created,$firebaseUid,$role)";
            insert.Parameters.AddWithValue("$username", pending.Username);
            insert.Parameters.AddWithValue("$email", pending.Email);
            insert.Parameters.AddWithValue("$salt", pending.PasswordSalt);
            insert.Parameters.AddWithValue("$hash", pending.PasswordHash);
            insert.Parameters.AddWithValue("$created", DateText(DateTime.UtcNow));
            insert.Parameters.AddWithValue("$firebaseUid", pending.FirebaseUid);
            insert.Parameters.AddWithValue("$role", _adminEmails.Contains(pending.Email) ? "admin" : "player");
            insert.ExecuteNonQuery();
        }
        using (var getId = connection.CreateCommand())
        {
            getId.Transaction = transaction;
            getId.CommandText = "SELECT last_insert_rowid()";
            userId = (long)getId.ExecuteScalar()!;
        }
        using (var session = connection.CreateCommand())
        {
            session.Transaction = transaction;
            session.CommandText = "INSERT INTO sessions(token_hash,user_id,expires_at,created_at) VALUES($token,$user,$expires,$created)";
            session.Parameters.AddWithValue("$token", Security.TokenHash(rawToken));
            session.Parameters.AddWithValue("$user", userId);
            session.Parameters.AddWithValue("$expires", DateText(DateTime.UtcNow.AddDays(30)));
            session.Parameters.AddWithValue("$created", DateText(DateTime.UtcNow));
            session.ExecuteNonQuery();
        }
        using (var delete = connection.CreateCommand())
        {
            delete.Transaction = transaction;
            delete.CommandText = "DELETE FROM pending_registrations WHERE email = $email COLLATE NOCASE";
            delete.Parameters.AddWithValue("$email", pending.Email);
            delete.ExecuteNonQuery();
        }
        transaction.Commit();
        return GetPlayer(userId)!;
    }

    public LoginRecord? FindLogin(string identifier)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT id,username,email,password_salt,password_hash,firebase_uid FROM users WHERE username = $id COLLATE NOCASE OR email = $id COLLATE NOCASE LIMIT 1";
        command.Parameters.AddWithValue("$id", identifier);
        using var reader = command.ExecuteReader();
        if (!reader.Read()) return null;
        return new LoginRecord(reader.GetInt64(0), reader.GetString(1), reader.GetString(2),
            reader.GetString(3), reader.GetString(4), reader.IsDBNull(5) ? null : reader.GetString(5));
    }

    public void CreateSession(long userId, string rawToken)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "INSERT INTO sessions(token_hash,user_id,expires_at,created_at) VALUES($token,$user,$expires,$created)";
        command.Parameters.AddWithValue("$token", Security.TokenHash(rawToken));
        command.Parameters.AddWithValue("$user", userId);
        command.Parameters.AddWithValue("$expires", DateText(DateTime.UtcNow.AddDays(30)));
        command.Parameters.AddWithValue("$created", DateText(DateTime.UtcNow));
        command.ExecuteNonQuery();
    }

    public PlayerDto? GetPlayerBySession(string rawToken)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT user_id FROM sessions WHERE token_hash = $token AND expires_at > $now";
        command.Parameters.AddWithValue("$token", Security.TokenHash(rawToken));
        command.Parameters.AddWithValue("$now", DateText(DateTime.UtcNow));
        var value = command.ExecuteScalar();
        if (value is null || value is DBNull) return null;
        return GetPlayer(Convert.ToInt64(value, CultureInfo.InvariantCulture));
    }

    public void DeleteSession(string rawToken)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "DELETE FROM sessions WHERE token_hash = $token";
        command.Parameters.AddWithValue("$token", Security.TokenHash(rawToken));
        command.ExecuteNonQuery();
    }

    public PlayerDto? GetPlayer(long userId)
    {
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT id,username,email,best_score,farthest_phase,puzzles_solved,role FROM users WHERE id = $id";
        command.Parameters.AddWithValue("$id", userId);
        using var reader = command.ExecuteReader();
        if (!reader.Read()) return null;
        var id = reader.GetInt64(0);
        var username = reader.GetString(1);
        var dto = new PlayerDto(id, username, reader.GetString(2), reader.GetInt32(3), reader.GetInt32(4), reader.GetInt32(5), 1, reader.GetString(6));
        reader.Close();
        return dto with { Rank = GetRank(connection, username, dto.BestScore) };
    }

    public IReadOnlyList<LeaderboardPlayerDto> GetLeaderboard(int limit)
    {
        var rows = new List<LeaderboardPlayerDto>();
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = """
            SELECT id,username,best_score,farthest_phase,puzzles_solved,
                   ROW_NUMBER() OVER (ORDER BY best_score DESC, username COLLATE NOCASE ASC) AS player_rank
            FROM users
            ORDER BY best_score DESC, username COLLATE NOCASE ASC
            LIMIT $limit;
            """;
        command.Parameters.AddWithValue("$limit", limit);
        using var reader = command.ExecuteReader();
        while (reader.Read())
            rows.Add(new LeaderboardPlayerDto(reader.GetInt64(0), reader.GetString(1), reader.GetInt32(2), reader.GetInt32(3), reader.GetInt32(4), reader.GetInt32(5)));
        return rows;
    }

    // These queries are called only after Program.cs validates the player's session and admin role.
    public IReadOnlyList<AdminUserDto> GetAdminUsers(int limit)
    {
        var rows = new List<AdminUserDto>();
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT id, username, email, role, best_score, farthest_phase, created_at FROM users ORDER BY created_at DESC LIMIT $limit";
        command.Parameters.AddWithValue("$limit", limit);
        using var reader = command.ExecuteReader();
        while (reader.Read())
            rows.Add(new AdminUserDto(reader.GetInt64(0), reader.GetString(1), reader.GetString(2),
                reader.GetString(3), reader.GetInt32(4), reader.GetInt32(5), reader.GetString(6)));
        return rows;
    }

    public IReadOnlyList<AdminRunDto> GetRecentRuns(int limit)
    {
        var rows = new List<AdminRunDto>();
        using var connection = Open();
        using var command = connection.CreateCommand();
        command.CommandText = """
            SELECT runs.id, users.username, runs.score, runs.phase, runs.puzzles_solved, runs.created_at
            FROM runs INNER JOIN users ON users.id = runs.user_id
            ORDER BY runs.created_at DESC LIMIT $limit;
            """;
        command.Parameters.AddWithValue("$limit", limit);
        using var reader = command.ExecuteReader();
        while (reader.Read())
            rows.Add(new AdminRunDto(reader.GetInt64(0), reader.GetString(1), reader.GetInt32(2),
                reader.GetInt32(3), reader.GetInt32(4), reader.GetString(5)));
        return rows;
    }

    public ScoreResult SubmitScore(long userId, int score, int phase, int puzzlesSolved)
    {
        using var connection = Open();
        using var transaction = connection.BeginTransaction();
        int before;
        using (var select = connection.CreateCommand())
        {
            select.Transaction = transaction;
            select.CommandText = "SELECT best_score FROM users WHERE id = $id";
            select.Parameters.AddWithValue("$id", userId);
            before = Convert.ToInt32(select.ExecuteScalar() ?? 0, CultureInfo.InvariantCulture);
        }
        using (var update = connection.CreateCommand())
        {
            update.Transaction = transaction;
            update.CommandText = "UPDATE users SET best_score = MAX(best_score,$score), farthest_phase = MAX(farthest_phase,$phase), puzzles_solved = puzzles_solved + $solved WHERE id = $id";
            update.Parameters.AddWithValue("$score", score);
            update.Parameters.AddWithValue("$phase", phase);
            update.Parameters.AddWithValue("$solved", puzzlesSolved);
            update.Parameters.AddWithValue("$id", userId);
            update.ExecuteNonQuery();
        }
        using (var run = connection.CreateCommand())
        {
            run.Transaction = transaction;
            run.CommandText = "INSERT INTO runs(user_id,score,phase,puzzles_solved,created_at) VALUES($id,$score,$phase,$solved,$created)";
            run.Parameters.AddWithValue("$id", userId);
            run.Parameters.AddWithValue("$score", score);
            run.Parameters.AddWithValue("$phase", phase);
            run.Parameters.AddWithValue("$solved", puzzlesSolved);
            run.Parameters.AddWithValue("$created", DateText(DateTime.UtcNow));
            run.ExecuteNonQuery();
        }
        transaction.Commit();
        var player = GetPlayer(userId)!;
        return new ScoreResult(before, player.BestScore, score > before, player.Rank, player);
    }

    private static int GetRank(SqliteConnection connection, string username, int score)
    {
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT COUNT(*) + 1 FROM users WHERE best_score > $score OR (best_score = $score AND username COLLATE NOCASE < $username COLLATE NOCASE)";
        command.Parameters.AddWithValue("$score", score);
        command.Parameters.AddWithValue("$username", username);
        return Convert.ToInt32(command.ExecuteScalar(), CultureInfo.InvariantCulture);
    }

    private static string DateText(DateTime date) => date.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture);
    private static DateTime ParseDate(string value) => DateTime.Parse(value, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind);
}

internal sealed record PendingRegistration(
    string Email, string Username, string PasswordSalt, string PasswordHash, string FirebaseUid,
    DateTime ExpiresAt, DateTime ResendAfter, int ResendCount);

internal sealed record LoginRecord(long Id, string Username, string Email, string Salt, string Hash, string? FirebaseUid);
public sealed record LeaderboardPlayerDto(long Id, string Username, int BestScore, int FarthestPhase, int PuzzlesSolved, int Rank);
public sealed record ScoreResult(int BestBefore, int Best, bool NewBest, int Rank, PlayerDto User);
