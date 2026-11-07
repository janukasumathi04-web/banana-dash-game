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
	int Rank);

public sealed record AuthResponse(string Token, PlayerDto User, string Message);
public sealed record ApiMessage(string Message);
