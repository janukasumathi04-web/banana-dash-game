@echo off
setlocal
cd /d "%~dp0"
if not exist ".env" copy /Y ".env.example" ".env" >nul
for /f "usebackq eol=# tokens=1,* delims==" %%A in (".env") do set "%%A=%%B"
if "%FIREBASE_API_KEY%"=="" (
  echo ERROR: Configure FIREBASE_API_KEY in .env first. See the project README.
  pause
  exit /b 1
)
if /I "%FIREBASE_API_KEY%"=="your_firebase_web_api_key" (
  echo ERROR: Replace the placeholder FIREBASE_API_KEY in .env first.
  pause
  exit /b 1
)
if "%DATABASE_URL%"=="" (
  echo ERROR: Set DATABASE_URL to your local PostgreSQL connection URI in .env.
  pause
  exit /b 1
)
echo(%DATABASE_URL%| findstr /I /C:"CHANGE_ME" /C:"YOUR_PASSWORD" >nul
if not errorlevel 1 (
  echo ERROR: Replace the PostgreSQL password placeholder in .env first.
  pause
  exit /b 1
)
where dotnet >nul 2>&1 || (echo .NET 10 SDK not found. Install the .NET 10 SDK. & pause & exit /b 1)
dotnet run --project "BananaDash.Api.csproj" --urls "http://127.0.0.1:5080"
