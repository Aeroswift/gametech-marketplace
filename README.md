# GameTech Marketplace

A CS4354 (Spring 2026) database-systems project by **Team DataBased**
(Mikkal Mullen, Shams Al Waeli, Geethika Sanjeev, Jean Carlo Almario).

A Django + MySQL web application built from the EER diagram and
relational schema in the proposal. Gamers, Developers, Publishers, and
Administrators interact through a single relational database that
captures specialization, weak entities, M:N relationships, multi-valued
and composite attributes, and derived attributes.

The graded code deliverable is `sql/gametech_marketplace.sql` — a
standalone DDL + seed data + role views + basic and complex DML file
aligned with the rubric.

---

## Quick start (one command)

If you just want to run the app, use the provided setup script. It
installs dependencies, (re)creates the database, applies migrations,
seeds sample data, and launches the server.

```bash
# macOS
chmod +x run_mac.sh && ./run_mac.sh
```

```bat
:: Windows (cmd.exe, from inside the gametech_marketplace folder)
run_windows.bat
```

The manual steps below are equivalent — use them if you want to run
each command yourself.

---

## Run it manually (MacBook Air, Apple Silicon)

Copy/paste each block from a fresh terminal, in order.

### 1. Install MySQL 8

```bash
brew install mysql pkg-config
brew services start mysql
mysql_secure_installation
```

> First-time only. Accept the defaults, or set a root password when prompted.

### 2. Enter the project

```bash
cd ~/Desktop/"Database Project"/gametech_marketplace
```

> Adjust the path if you unpacked the project somewhere other than
> `~/Desktop/Database Project/`. Every remaining command runs from
> inside the `gametech_marketplace` folder.

### 3. Install Python dependencies

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

### 4. Configure the database password

```bash
cp .env.example .env
open -e .env
```

> In the editor, set `DB_PASSWORD=` to your MySQL root password, save, and close.

### 5. Create an empty database

```bash
mysql -u root -p -e "DROP DATABASE IF EXISTS gametech_marketplace; CREATE DATABASE gametech_marketplace CHARACTER SET utf8mb4;"
```

> Safe to re-run — the `DROP` wipes any previous state so you get a
> clean DB every time.

### 6. Build the schema and load sample data

```bash
python manage.py makemigrations marketplace
python manage.py migrate
python manage.py seed_data
```

### 7. Run the server

```bash
python manage.py runserver
```

Open <http://127.0.0.1:8000/> and use **Switch user** in the top nav to
act as any gamer, developer, or admin.

---

## What the demo shows

- **Homepage** with live stats, top-rated games, and new releases.
- **Catalog** with keyword search plus genre / platform / max-price filters.
- **Game detail** page with publisher, developers, genres, platforms,
  supported languages, DLCs, achievements, and reviews.
- **Checkout** creating real `ORDERS` + `TRANSACTIONS` rows (weak-entity
  parent/child).
- **Gamer dashboard** — purchase history, reviews, unlocked achievements.
- **Developer dashboard** — games credited, review averages, revenue by title.
- **Admin dashboard** — moderation queue + user-activity audit.
- **Reports** page that mirrors the complex-DML queries in the SQL file.

---

## Database design recap

| EER construct | Relational realization |
| --- | --- |
| User specialization (total, disjoint) | `GAMERS`, `DEVELOPERS`, `ADMINISTRATORS` share `UserID` as PK via 1:1 FK. |
| Weak entity `DLC` | PK `(GameID, DLC_Num)`; cascaded from `GAMES`. |
| Weak entity `TRANSACTION` | PK `(OrderID, Transaction_Num)`; cascaded from `ORDERS`. |
| Multi-valued `SupportedLanguages` | `GAME_SUPPORTED_LANG(GameID, Language)`. |
| Composite `MinSystemReq` | Flattened to `MinOS, MinCPU, MinGPU, MinRAM` on `PLATFORMS`. |
| Derived `TotalDLCs` | View `v_game_total_dlcs` + Python property `Game.total_dlcs`. |
| M:N w/ attribute (Unlocks) | `UNLOCKS(UserID, AchievementID, UnlockTimestamp)`. |
| Employs (1:N) | `PublisherID` FK on `DEVELOPERS`. |
| Published_By (1:N) | `PublisherID` FK on `GAMES`. |

---

## Rubric alignment (`sql/gametech_marketplace.sql`)

| Criterion | Where to find it |
| --- | --- |
| Code runs cleanly | Runs start-to-finish with `mysql -u root -p < sql/gametech_marketplace.sql`. |
| Complete DDL | Section 2 — all tables, PKs, FKs, CHECK constraints. |
| Basic DML | Section 5 — 12 annotated retrieval queries. |
| Role views | Section 4 — 7 named views: `v_gamer_game_catalog`, `v_gamer_purchase_history`, `v_developer_my_games`, `v_publisher_portfolio`, `v_admin_review_queue`, `v_admin_user_activity`, `v_game_total_dlcs`. |
| Complex DML | Section 6 — 20 queries covering joins (inner/left), aggregations, `GROUP BY / HAVING`, nested and correlated subqueries, relational division via `NOT EXISTS`, `UNION ALL`, time-bucket reports. |
| Readability | Every query has a comment explaining its real-world intent. |

---

## Troubleshooting

- **`pip install mysqlclient` fails on Apple Silicon** — run
  `export PKG_CONFIG_PATH="$(brew --prefix mysql)/lib/pkgconfig:$PKG_CONFIG_PATH"`
  then retry `pip install mysqlclient`.
- **`OperationalError: (1045, ...)`** — `DB_PASSWORD` in `.env` doesn't
  match your MySQL root password.
- **Any "table doesn't exist" error** — you skipped a command in step 6.
  Run `makemigrations marketplace`, `migrate`, `seed_data` in order.
