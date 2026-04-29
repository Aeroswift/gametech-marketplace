@echo off
REM ---------------------------------------------------------------------------
REM GameTech Marketplace - one-shot setup + launch script for Windows.
REM Usage: double-click run_windows.bat (or run from cmd.exe inside the
REM gametech_marketplace folder).
REM Safe to re-run: it resets the database each time.
REM Requires: Python 3.11+ and MySQL 8 already installed, with `python` and
REM `mysql` on your PATH.
REM ---------------------------------------------------------------------------
setlocal EnableDelayedExpansion

cd /d "%~dp0"

REM Add MySQL bin to PATH if mysql.exe is not already findable
where mysql >nul 2>&1
if errorlevel 1 (
  for /d %%d in ("C:\Program Files\MySQL\MySQL Server *") do (
    if exist "%%d\bin\mysql.exe" set "PATH=%%d\bin;%PATH%"
  )
)

if not exist "manage.py" (
  echo Error: run_windows.bat must sit next to manage.py.
  pause & exit /b 1
)

where python >nul 2>&1
if errorlevel 1 (
  echo Python not found. Install Python 3.11+ from https://python.org
  echo Make sure to check "Add Python to PATH" during setup.
  pause & exit /b 1
)

where mysql >nul 2>&1
if errorlevel 1 (
  echo MySQL client not found. Install MySQL 8 from:
  echo   https://dev.mysql.com/downloads/installer/
  echo and add the MySQL bin folder to your PATH.
  pause & exit /b 1
)

if not exist ".venv" (
  echo ^>^> Creating Python virtualenv...
  python -m venv .venv
)
call ".venv\Scripts\activate.bat"

echo ^>^> Installing Python dependencies...
python -m pip install --upgrade pip
pip install -r requirements.txt
if errorlevel 1 (
  echo.
  echo pip install failed. On Windows, mysqlclient needs the MySQL
  echo Connector/C libraries. Install MySQL Server with the C connector,
  echo or run: pip install mysqlclient==2.2.4  ^(prebuilt wheel^).
  pause & exit /b 1
)

if not exist ".env" (
  echo.
  set /p DB_PW_INPUT=Enter MySQL root password ^(blank if none^):
  copy /Y ".env.example" ".env" >nul
  if not "!DB_PW_INPUT!"=="" (
    powershell -NoProfile -Command "(Get-Content .env) -replace '^DB_PASSWORD=.*','DB_PASSWORD=!DB_PW_INPUT!' | Set-Content .env"
  )
)

REM Read DB_PASSWORD from .env
set "DB_PW="
for /f "usebackq tokens=1,* delims==" %%a in (".env") do (
  if /i "%%a"=="DB_PASSWORD" set "DB_PW=%%b"
)

echo ^>^> Resetting database...
if defined DB_PW (
  mysql -u root -p"%DB_PW%" -e "DROP DATABASE IF EXISTS gametech_marketplace; CREATE DATABASE gametech_marketplace CHARACTER SET utf8mb4;"
) else (
  mysql -u root -e "DROP DATABASE IF EXISTS gametech_marketplace; CREATE DATABASE gametech_marketplace CHARACTER SET utf8mb4;"
)
if errorlevel 1 (
  echo.
  echo Could not reach MySQL. Is the MySQL service running?
  echo   services.msc -^> MySQL -^> Start
  pause & exit /b 1
)

echo ^>^> Applying migrations...
python manage.py makemigrations marketplace
python manage.py migrate

echo ^>^> Seeding sample data...
python manage.py seed_data

echo.
echo ===========================================================
echo  GameTech Marketplace running at http://127.0.0.1:8000/
echo  Press Ctrl+C to stop.
echo ===========================================================
python manage.py runserver

endlocal
