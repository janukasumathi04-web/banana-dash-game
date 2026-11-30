# Code references and attribution

This file lists the main external documentation and services used by the project. The relevant source files also contain comments identifying selected references and AI-assisted review.

## Technical documentation

- [Godot Engine documentation](https://docs.godotengine.org/en/stable/) — game engine, GDScript, input handling, signals and HTTPRequest.
- [Godot HTTPRequest class](https://docs.godotengine.org/en/stable/classes/class_httprequest.html) — HTTP calls from the game client.
- [ASP.NET Core Minimal APIs](https://learn.microsoft.com/aspnet/core/fundamentals/minimal-apis) — HTTP API routes and request handling.
- [Firebase Authentication REST API](https://firebase.google.com/docs/reference/rest/auth) — email/password authentication and email verification.
- [Npgsql documentation](https://www.npgsql.org/doc/) — .NET PostgreSQL data access.
- [PostgreSQL documentation](https://www.postgresql.org/docs/current/) — relational database and SQL reference.

## External puzzle service

- [Banana API](https://marcconrad.com/uob/banana/api.php?out=json&base64=no) — provides the image-based banana puzzles used by the game. The game includes an arithmetic fallback when the service cannot be reached.

## Attribution

- The project uses Godot Engine, .NET, Firebase Authentication and PostgreSQL/Npgsql as described above.
- The source comments identify places where AI assistance was used for code review, explanations or implementation suggestions. The final project code should be reviewed and understood by the student presenting it.
- Do not include private credentials in source control. Local environment files such as `backend/BananaDash.Api/.env` are excluded by `.gitignore`.
