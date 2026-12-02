#!/usr/bin/env python3
"""End-to-end API smoke tests using an isolated Firebase Authentication test double.

No real Firebase project, account, API key, or external service is used.
The test exercises the actual ASP.NET Core routes and the actual SQLite database.
"""
from __future__ import annotations

import json
import os
import socket
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "backend" / "BananaDash.Api" / "BananaDash.Api.csproj"
API_DLL = PROJECT.parent / "bin" / "Release" / "net10.0" / "BananaDash.Api.dll"


def free_port() -> int:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


class FakeFirebaseHandler(BaseHTTPRequestHandler):
    server_version = "BananaDashFirebaseTest/1.0"
    protocol_version = "HTTP/1.1"

    def log_message(self, _format: str, *args: object) -> None:
        return

    def send_json(self, status: int, data: dict) -> None:
        body = json.dumps(data).encode("utf-8")
        # Set the handler state as well as the HTTP header before writing. This
        # prevents BaseHTTPRequestHandler from entering another keep-alive request
        # cycle even if the client disconnects while the response is being sent.
        self.close_connection = True
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            # A client may cancel a request while the test double is responding.
            # The connection is already marked for closure, so there is nothing
            # left to keep alive or retry on this handler thread.
            pass

    def do_POST(self) -> None:
        length = int(self.headers.get("Content-Length", "0"))
        payload = json.loads(self.rfile.read(length) or b"{}")
        endpoint = urlparse(self.path).path.rsplit("/", 1)[-1]
        users = self.server.users  # type: ignore[attr-defined]
        tokens = self.server.tokens  # type: ignore[attr-defined]
        self.server.requests.append({  # type: ignore[attr-defined]
            "endpoint": endpoint,
            "keys": sorted(payload.keys()),
            "idToken": str(payload.get("idToken", payload.get("idtoken", ""))),
        })

        if endpoint == "accounts:signUp":
            email = str(payload.get("email", "")).lower()
            password = str(payload.get("password", ""))
            if email in users:
                self.send_json(400, {"error": {"message": "EMAIL_EXISTS"}})
                return
            uid = f"test-uid-{len(users) + 1}"
            token = f"test-id-token-{uid}"
            users[email] = {
                "localId": uid,
                "email": email,
                "password": password,
                "emailVerified": False,
            }
            tokens[token] = email
            self.send_json(200, {
                "localId": uid, "idToken": token, "email": email,
                "refreshToken": "test-refresh-token", "expiresIn": "3600",
            })
            return

        if endpoint == "accounts:signInWithPassword":
            email = str(payload.get("email", "")).lower()
            password = str(payload.get("password", ""))
            user = users.get(email)
            if user is None or user["password"] != password:
                self.send_json(400, {"error": {"message": "INVALID_LOGIN_CREDENTIALS"}})
                return
            token = f"test-id-token-{user['localId']}"
            tokens[token] = email
            self.send_json(200, {
                "localId": user["localId"], "idToken": token, "email": email,
                "refreshToken": "test-refresh-token", "expiresIn": "3600",
            })
            return

        if endpoint == "accounts:lookup":
            email = tokens.get(str(payload.get("idToken", "")))
            user = users.get(email) if email else None
            if user is None:
                self.send_json(400, {"error": {"message": "INVALID_ID_TOKEN"}})
                return
            self.send_json(200, {"users": [{
                "localId": user["localId"],
                "email": user["email"],
                "emailVerified": user["emailVerified"],
            }]})
            return

        if endpoint == "accounts:sendOobCode":
            email = tokens.get(str(payload.get("idToken", "")))
            user = users.get(email) if email else None
            if user is None:
                self.send_json(400, {"error": {"message": "INVALID_ID_TOKEN"}})
                return
            # Sending the link must not mark the account verified. The test explicitly
            # simulates the user clicking the link after checking the blocked state.
            self.send_json(200, {"email": email})
            return

        self.send_json(404, {"error": {"message": "NOT_FOUND"}})


def api_request(base: str, path: str, method: str = "GET",
                payload: dict | None = None, token: str | None = None) -> tuple[int, dict]:
    headers = {"Accept": "application/json"}
    body = None
    if payload is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(payload).encode("utf-8")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    request = urllib.request.Request(base + path, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=8) as response:
            return response.status, json.loads(response.read() or b"{}")
    except urllib.error.HTTPError as error:
        try:
            return error.code, json.loads(error.read() or b"{}")
        finally:
            error.close()


def wait_for_api(process: subprocess.Popen, base: str, log_path: Path) -> None:
    deadline = time.monotonic() + 35
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError(f"API process exited early. Log:\n{log_path.read_text(errors='replace')}")
        try:
            status, data = api_request(base, "/health")
            if (status == 200 and data.get("status") == "ok"
                    and data.get("service") == "Banana Zombie Dash API"
                    and data.get("firebaseConfigured") is True):
                return
        except (OSError, TimeoutError, urllib.error.URLError):
            pass
        time.sleep(0.25)
    raise TimeoutError(f"API did not become healthy. Log:\n{log_path.read_text(errors='replace')}")


def start_api(firebase_base: str, db_path: Path,
              log_path: Path) -> tuple[subprocess.Popen, str]:
    if not API_DLL.is_file():
        raise FileNotFoundError(
            f"Built API assembly not found at {API_DLL}. "
            "Build BananaDash.Api in Release configuration before running this test."
        )

    env = os.environ.copy()
    env.update({
        "ASPNETCORE_ENVIRONMENT": "Development",
        "FIREBASE_API_KEY": "isolated-test-key",
        "FIREBASE_AUTH_BASE_URL": firebase_base,
        "DB_PATH": str(db_path),
        "ADMIN_EMAILS": "admin@example.test",
    })

    # Launch the built API assembly directly. Using "dotnet run" starts a CLI
    # wrapper plus the API child process, so terminating only the wrapper can
    # leave the actual HTTP server running between test phases.
    port_markers = (
        "address already in use",
        "eaddrinuse",
        "only one usage of each socket address",
    )
    max_port_attempts = 5
    for attempt in range(1, max_port_attempts + 1):
        base = f"http://127.0.0.1:{free_port()}"
        # Only inspect output from this launch when deciding whether to retry;
        # an earlier port collision must not hide a later, unrelated startup error.
        log_offset = log_path.stat().st_size if log_path.exists() else 0
        # Popen duplicates this handle for the child; close the parent's copy
        # immediately so restarts do not leak file handles.
        with log_path.open("a", encoding="utf-8") as log:
            process = subprocess.Popen(
                ["dotnet", str(API_DLL), "--urls", base],
                cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT,
            )

        try:
            wait_for_api(process, base, log_path)
        except BaseException:
            stop_api(process)
            log_text = log_path.read_bytes()[log_offset:].decode("utf-8", errors="replace").lower()
            address_collision = (
                process.returncode is not None
                and any(marker in log_text for marker in port_markers)
            )
            if address_collision and attempt < max_port_attempts:
                print(
                    f"WARN  API port was claimed during startup; retrying "
                    f"with another port ({attempt}/{max_port_attempts - 1}).",
                    flush=True,
                )
                continue
            raise
        return process, base

    raise RuntimeError("Could not start the API after repeated local-port collisions.")


def stop_api(process: subprocess.Popen) -> None:
    # Handle the race where the process exits between poll() and terminate().
    if process.poll() is not None:
        process.wait()
        return

    try:
        process.terminate()
    except ProcessLookupError:
        pass

    try:
        process.wait(timeout=10)
    except subprocess.TimeoutExpired:
        try:
            process.kill()
        except ProcessLookupError:
            pass
        process.wait(timeout=5)


def require(expected: int, actual: int, label: str, data: dict | None = None) -> dict:
    if actual != expected:
        raise AssertionError(f"{label}: expected HTTP {expected}, got {actual}; response={data}")
    print(f"PASS  {label} (HTTP {actual})", flush=True)
    return data or {}


def register_and_verify(base: str, firebase: ThreadingHTTPServer,
                        username: str, email: str, password: str) -> tuple[str, dict]:
    status, data = api_request(base, "/api/auth/register", "POST", {
        "username": username, "email": email, "password": password,
    })
    require(200, status, f"register {username}", data)
    if "verification" not in str(data.get("message", "")).lower():
        raise AssertionError(f"Registration did not confirm verification email flow: {data}")

    firebase_user = firebase.users.get(email)  # type: ignore[attr-defined]
    if firebase_user is None or firebase_user.get("emailVerified") is not False:
        raise AssertionError("A new Firebase test account must remain unverified after the email is sent.")

    status, blocked_login = api_request(base, "/api/auth/login", "POST", {
        "identifier": email, "password": password,
    })
    require(403, status, f"unverified account cannot log in ({username})", blocked_login)

    status, pending = api_request(base, "/api/auth/verify-email", "POST", {
        "email": email, "password": password,
    })
    require(202, status, f"verification remains pending before email confirmation ({username})", pending)
    if pending.get("verified") is not False:
        raise AssertionError(f"Unverified account should remain pending: {pending}")

    # Simulate the user opening the real email and clicking Firebase's verification link.
    firebase_user["emailVerified"] = True
    status, data = api_request(base, "/api/auth/verify-email", "POST", {
        "email": email, "password": password,
    })
    require(200, status, f"verify email and create player {username}", data)
    token = data.get("token")
    user = data.get("user", {})
    if not token or user.get("username") != username:
        raise AssertionError(f"Verification did not return the expected player and session: {data}")
    return token, user


def main() -> int:
    if not PROJECT.is_file():
        raise FileNotFoundError(PROJECT)
    if not API_DLL.is_file():
        raise FileNotFoundError(
            f"Built API assembly not found at {API_DLL}. "
            "Run dotnet build backend/BananaDash.Api/BananaDash.Api.csproj --configuration Release first."
        )

    # Bind the fake Firebase server to an OS-selected port before reserving the
    # API port, so the two local services cannot receive the same port.
    firebase = ThreadingHTTPServer(("127.0.0.1", 0), FakeFirebaseHandler)
    firebase_thread = None
    try:
        firebase_port = int(firebase.server_address[1])
        firebase_base = f"http://127.0.0.1:{firebase_port}/v1"
        firebase.users = {}  # type: ignore[attr-defined]
        firebase.tokens = {}  # type: ignore[attr-defined]
        firebase.requests = []  # type: ignore[attr-defined]

        firebase_thread = threading.Thread(
            target=firebase.serve_forever,
            kwargs={"poll_interval": 0.1},
            daemon=True,
        )
        firebase_thread.start()
        with tempfile.TemporaryDirectory(prefix="banana-dash-tests-") as temp:
            temp_path = Path(temp)
            db_path = temp_path / "banana_dash_test.db"
            log_path = temp_path / "api.log"
            api = None
            try:
                api, api_base = start_api(firebase_base, db_path, log_path)
                status, health = api_request(api_base, "/health")
                require(200, status, "API health check", health)

                status, invalid = api_request(api_base, "/api/auth/register", "POST", {
                    "username": "x", "email": "not-an-email", "password": "short",
                })
                require(400, status, "registration input validation", invalid)

                try:
                    player_token, player = register_and_verify(
                        api_base, firebase, "testplayer", "player@example.test", "TestPass123!"
                    )
                except Exception as error:
                    raise RuntimeError(f"{error}; fake Firebase request trace={firebase.requests}") from error
                if player.get("role") != "player":
                    raise AssertionError(f"New standard account should have player role: {player}")
                print("PASS  new account receives standard player role")

                status, me = api_request(api_base, "/api/me", token=player_token)
                require(200, status, "session accepted by /api/me", me)
                if me.get("user", {}).get("username") != "testplayer":
                    raise AssertionError(f"Session resolved to the wrong player: {me}")

                status, wrong_login = api_request(api_base, "/api/auth/login", "POST", {
                    "identifier": "player@example.test", "password": "WrongPassword!",
                })
                require(401, status, "incorrect password rejected", wrong_login)

                status, score = api_request(api_base, "/api/scores", "POST", {
                    "score": 1200, "phase": 2, "puzzlesSolved": 3,
                }, player_token)
                require(200, status, "authenticated score submission", score)
                if score.get("best") != 1200 or score.get("rank") != 1:
                    raise AssertionError(f"Score was not persisted as the best run: {score}")

                status, board = api_request(api_base, "/api/leaderboard?limit=20")
                require(200, status, "leaderboard endpoint", board)
                players = board.get("players", [])
                if not any(p.get("username") == "testplayer" and p.get("bestScore") == 1200 for p in players):
                    raise AssertionError(f"Leaderboard did not contain the submitted score: {board}")
                print("PASS  leaderboard reflects submitted score")

                status, duplicate = api_request(api_base, "/api/auth/register", "POST", {
                    "username": "testplayer", "email": "player@example.test", "password": "TestPass123!",
                })
                require(409, status, "duplicate registration rejected", duplicate)

                status, no_auth = api_request(api_base, "/api/admin/users")
                require(401, status, "admin endpoint rejects missing session", no_auth)
                status, forbidden = api_request(api_base, "/api/admin/users", token=player_token)
                require(403, status, "admin endpoint rejects standard player", forbidden)

                try:
                    admin_token, admin = register_and_verify(
                        api_base, firebase, "testadmin", "admin@example.test", "AdminPass123!"
                    )
                except Exception as error:
                    raise RuntimeError(f"{error}; fake Firebase request trace={firebase.requests}") from error
                if admin.get("role") != "admin":
                    raise AssertionError(f"Configured admin email was not assigned admin role: {admin}")
                print("PASS  server allowlist assigns admin role")
                status, admin_users = api_request(api_base, "/api/admin/users?limit=20", token=admin_token)
                require(200, status, "admin can read protected player list", admin_users)
                status, admin_runs = api_request(api_base, "/api/admin/runs?limit=20", token=admin_token)
                require(200, status, "admin can read protected run history", admin_runs)

                # Restart API with the same SQLite file and prove that sessions and scores survive.
                stop_api(api)
                api = None
                api, api_base = start_api(firebase_base, db_path, log_path)
                status, restored = api_request(api_base, "/api/me", token=player_token)
                require(200, status, "session survives API restart", restored)
                status, board_after_restart = api_request(api_base, "/api/leaderboard?limit=20")
                require(200, status, "leaderboard survives API restart", board_after_restart)
                if not any(p.get("username") == "testplayer" and p.get("bestScore") == 1200
                           for p in board_after_restart.get("players", [])):
                    raise AssertionError(f"SQLite leaderboard data was lost after restart: {board_after_restart}")
                print("PASS  SQLite player and score data persists across restart")

                status, logout = api_request(api_base, "/api/auth/logout", "POST", {}, player_token)
                require(200, status, "logout endpoint", logout)
                status, after_logout = api_request(api_base, "/api/me", token=player_token)
                require(401, status, "logged-out session is rejected", after_logout)
                status, score_after_logout = api_request(api_base, "/api/scores", "POST", {
                    "score": 1500, "phase": 3, "puzzlesSolved": 4,
                }, player_token)
                require(401, status, "logged-out player cannot submit scores", score_after_logout)

                print("\nRESULT: All isolated API integration checks passed.", flush=True)
                print("NOTE: Firebase was simulated locally; no real Firebase account was created.", flush=True)
                return 0
            finally:
                if api is not None:
                    stop_api(api)

    finally:
        # Cleanup is deliberately nested: even if stopping the API raises, the
        # fake Firebase listener is still shut down and its socket is closed.
        try:
            if firebase_thread is not None and firebase_thread.is_alive():
                firebase.shutdown()
        finally:
            try:
                firebase.server_close()
            finally:
                if firebase_thread is not None and firebase_thread.ident is not None:
                    firebase_thread.join(timeout=3)
                    if firebase_thread.is_alive():
                        raise RuntimeError("Fake Firebase server thread did not stop cleanly.")


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"\nFAIL: {error}", file=sys.stderr, flush=True)
        raise
