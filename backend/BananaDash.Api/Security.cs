using System.Security.Cryptography;
using System.Text;

namespace BananaDash.Api;

internal static class Security
{
	private const int PasswordIterations = 310_000;

	public static string NewToken() => Base64Url(RandomNumberGenerator.GetBytes(32));
	public static string TokenHash(string token) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
	public static string NewSalt() => Convert.ToBase64String(RandomNumberGenerator.GetBytes(16));

	public static (string Salt, string Hash) HashPassword(string password)
	{
		var salt = NewSalt();
		var hash = Rfc2898DeriveBytes.Pbkdf2(password, Convert.FromBase64String(salt), PasswordIterations, HashAlgorithmName.SHA256, 32);
		return (salt, Convert.ToBase64String(hash));
	}

	public static bool VerifyPassword(string password, string salt, string expectedHash)
	{
		try
		{
			var actual = Rfc2898DeriveBytes.Pbkdf2(password, Convert.FromBase64String(salt), PasswordIterations, HashAlgorithmName.SHA256, 32);
			return CryptographicOperations.FixedTimeEquals(actual, Convert.FromBase64String(expectedHash));
		}
		catch (FormatException) { return false; }
	}


	private static string Base64Url(byte[] bytes) => Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');
}
