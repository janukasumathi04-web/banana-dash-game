namespace BananaDash.Api;

public sealed record RegisterRequest(string Username, string Email, string Password);
public sealed record EmailVerificationRequest(string Email, string Password);
public sealed record LoginRequest(string Identifier, string Password);
public sealed record ScoreRequest(int Score, int Phase, int PuzzlesSolved);

public sealed record PlayerDto(
    long Id,
    string Username,
    string Email,
    int BestScore,
    int FarthestPhase,
    int PuzzlesSolved,
    int Rank,
    string Role = "player");

public sealed record AuthResponse(string Token, PlayerDto User, string Message);
public sealed record ApiMessage(string Message);

public sealed record AdminUserDto(
    long Id, string Username, string Email, string Role, int BestScore, int FarthestPhase, string CreatedAt);

public sealed record AdminRunDto(
    long Id, string Username, int Score, int Phase, int PuzzlesSolved, string CreatedAt);
