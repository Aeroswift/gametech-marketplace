#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# GameTech Marketplace - one-shot setup + launch script for macOS.
# Usage:  ./run_mac.sh
# Safe to re-run: it resets the database each time so you always get a clean
# seeded environment.
# ---------------------------------------------------------------------------
set -euo pipefail

# Move into the script's own directory so paths work no matter where it's run
cd "$(dirname "$0")"

# 0. Sanity check
if [ ! -f "manage.py" ]; then
  echo "Error: run_mac.sh must sit next to manage.py." >&2
  exit 1
fi

# 1. Homebrew
if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is required. Install it from https://brew.sh and re-run." >&2
  exit 1
fi

# 2. MySQL 8
if ! brew list mysql >/dev/null 2>&1; then
  echo ">> Installing MySQL 8 via Homebrew (this may take a few minutes)..."
  brew install mysql pkg-config
fi
brew services start mysql >/dev/null 2>&1 || true

# 3. Virtualenv
if [ ! -d ".venv" ]; then
  echo ">> Creating Python virtualenv..."
  python3 -m venv .venv
fi
# shellcheck disable=SC1091
source .venv/bin/activate

# 4. Python dependencies (PKG_CONFIG_PATH fixes mysqlclient on Apple Silicon)
echo ">> Installing Python dependencies..."
export PKG_CONFIG_PATH="$(brew --prefix mysql)/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
python -m pip install --upgrade pip >/dev/null
pip install -r requirements.txt

# 5. .env
if [ ! -f ".env" ]; then
  echo
  read -r -s -p "Enter your MySQL root password (leave blank if none): " DB_PW
  echo
  cp .env.example .env
  if [ -n "$DB_PW" ]; then
    sed -i '' "s|^DB_PASSWORD=.*|DB_PASSWORD=${DB_PW}|" .env
  fi
fi

# 6. Read password back from .env
DB_PW=$(grep '^DB_PASSWORD=' .env | cut -d= -f2- || true)

# 7. (Re)create the database
echo ">> Resetting database..."
if [ -n "$DB_PW" ]; then
  mysql -u root -p"$DB_PW" -e \
    "DROP DATABASE IF EXISTS gametech_marketplace; CREATE DATABASE gametech_marketplace CHARACTER SET utf8mb4;"
else
  mysql -u root -e \
    "DROP DATABASE IF EXISTS gametech_marketplace; CREATE DATABASE gametech_marketplace CHARACTER SET utf8mb4;"
fi

# 8. Build schema + seed sample data
echo ">> Applying migrations..."
python manage.py makemigrations marketplace
python manage.py migrate
echo ">> Seeding sample data..."
python manage.py seed_data

# 9. Launch the server
echo
echo "==========================================================="
echo "  GameTech Marketplace running at http://127.0.0.1:8000/"
echo "  Press Ctrl+C to stop."
echo "==========================================================="
python manage.py runserver
