-- =============================================================================
-- GameTech Marketplace - Relational Database Implementation
-- CS4354: Concepts of Database Systems - Spring 2026
-- Team: DataBased
--   - Mikkal Mullen     (R11833253) - Team Lead / Database Designer
--   - Shams Al Waeli    (R11919038) - Relational Schema
--   - Geethika Sanjeev  (R11846019) - Data Preparation
--   - Jean Carlo Almario(R11888681) - Proposal & Formatting
--
-- This file is the complete, standalone SQL deliverable. It builds the
-- schema, seeds realistic sample data, defines role-based views, and
-- demonstrates basic + complex DML queries used by the application.
--
-- ORGANIZATION
--   Section 1: Database creation
--   Section 2: Table creation (DDL) with constraints
--   Section 3: Sample data insertion (DML)
--   Section 4: Role-based SQL views (Gamer / Developer / Publisher / Admin)
--   Section 5: Basic retrieval DML examples
--   Section 6: Complex DML (joins, aggregations, subqueries, reporting)
--   Section 7: Update / Delete examples
-- =============================================================================


-- =============================================================================
-- SECTION 1: DATABASE CREATION
-- Drop any previous instance and rebuild so the script is idempotent.
-- =============================================================================
DROP DATABASE IF EXISTS gametech_marketplace;
CREATE DATABASE gametech_marketplace
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE gametech_marketplace;


-- =============================================================================
-- SECTION 2: TABLE CREATION (DDL)
-- Tables are created in dependency order so every FOREIGN KEY resolves.
-- Reserved words (USER, ORDER, TRANSACTION) are avoided via plural names.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- USERS : superclass of the user specialization (total, disjoint).
-- Every account has exactly one subclass row (GAMERS, DEVELOPERS, or
-- ADMINISTRATORS). UserID is inherited as the PK in each subclass table.
-- -----------------------------------------------------------------------------
CREATE TABLE USERS (
  UserID           INT AUTO_INCREMENT PRIMARY KEY,
  Username         VARCHAR(50)  NOT NULL UNIQUE,
  Email            VARCHAR(120) NOT NULL UNIQUE,
  Password         VARCHAR(128) NOT NULL,      -- stored as salted hash in app
  RegistrationDate DATE         NOT NULL,
  AccountStatus    ENUM('ACTIVE','SUSPENDED','BANNED','DELETED')
                   NOT NULL DEFAULT 'ACTIVE'
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- PUBLISHERS : strong entity. Referenced by DEVELOPERS (Employs) and GAMES
-- (Published_By).
-- -----------------------------------------------------------------------------
CREATE TABLE PUBLISHERS (
  PublisherID  INT AUTO_INCREMENT PRIMARY KEY,
  CompanyName  VARCHAR(120) NOT NULL UNIQUE,
  Headquarters VARCHAR(120) NOT NULL,
  FoundingYear SMALLINT     NOT NULL,
  CONSTRAINT chk_pub_year CHECK (FoundingYear BETWEEN 1950 AND 2100)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- GAMERS : subclass of USERS. 1:1 specialization via shared PK.
-- -----------------------------------------------------------------------------
CREATE TABLE GAMERS (
  UserID         INT PRIMARY KEY,
  Bio            TEXT,
  Level          INT NOT NULL DEFAULT 1,
  TotalPlaytime  INT NOT NULL DEFAULT 0,         -- hours played lifetime
  CONSTRAINT fk_gamer_user FOREIGN KEY (UserID)
    REFERENCES USERS(UserID) ON DELETE CASCADE,
  CONSTRAINT chk_gamer_level CHECK (Level BETWEEN 1 AND 100),
  CONSTRAINT chk_gamer_playtime CHECK (TotalPlaytime >= 0)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- DEVELOPERS : subclass of USERS. Each developer is employed by exactly
-- one publisher (Employs 1:N).
-- -----------------------------------------------------------------------------
CREATE TABLE DEVELOPERS (
  UserID      INT PRIMARY KEY,
  StudioName  VARCHAR(120) NOT NULL,
  WebsiteURL  VARCHAR(200),
  DevTaxID    VARCHAR(40)  NOT NULL UNIQUE,
  PublisherID INT          NOT NULL,
  CONSTRAINT fk_dev_user FOREIGN KEY (UserID)
    REFERENCES USERS(UserID) ON DELETE CASCADE,
  CONSTRAINT fk_dev_pub FOREIGN KEY (PublisherID)
    REFERENCES PUBLISHERS(PublisherID) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- ADMINISTRATORS : subclass of USERS. Elevated privileges.
-- -----------------------------------------------------------------------------
CREATE TABLE ADMINISTRATORS (
  UserID              INT PRIMARY KEY,
  AdminLevel          ENUM('MODERATOR','SUPERADMIN') NOT NULL DEFAULT 'MODERATOR',
  EmployeeID          VARCHAR(30) NOT NULL UNIQUE,
  LastActionTimestamp DATETIME,
  CONSTRAINT fk_admin_user FOREIGN KEY (UserID)
    REFERENCES USERS(UserID) ON DELETE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- GAMES : strong entity. Published by exactly one publisher.
-- -----------------------------------------------------------------------------
CREATE TABLE GAMES (
  GameID       INT AUTO_INCREMENT PRIMARY KEY,
  Title        VARCHAR(150) NOT NULL,
  Price        DECIMAL(6,2) NOT NULL,
  ReleaseDate  DATE         NOT NULL,
  AgeRating    ENUM('E','E10','T','M','AO') NOT NULL DEFAULT 'E',
  PublisherID  INT NOT NULL,
  CONSTRAINT fk_game_pub FOREIGN KEY (PublisherID)
    REFERENCES PUBLISHERS(PublisherID) ON DELETE RESTRICT,
  CONSTRAINT chk_game_price CHECK (Price >= 0)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- DLCS : weak entity of GAMES. Composite PK (GameID, DLC_Num).
-- Identifying relationship: a DLC cannot exist without its parent game.
-- -----------------------------------------------------------------------------
CREATE TABLE DLCS (
  GameID      INT NOT NULL,
  DLC_Num     INT NOT NULL,
  Title       VARCHAR(150) NOT NULL,
  Price       DECIMAL(6,2) NOT NULL,
  ContentSize INT          NOT NULL,            -- size in MB
  PRIMARY KEY (GameID, DLC_Num),
  CONSTRAINT fk_dlc_game FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE,
  CONSTRAINT chk_dlc_price CHECK (Price >= 0),
  CONSTRAINT chk_dlc_size  CHECK (ContentSize > 0)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- GAME_SUPPORTED_LANG : relational realization of the multi-valued
-- {SupportedLanguages} attribute on GAME.
-- -----------------------------------------------------------------------------
CREATE TABLE GAME_SUPPORTED_LANG (
  GameID   INT NOT NULL,
  Language VARCHAR(40) NOT NULL,
  PRIMARY KEY (GameID, Language),
  CONSTRAINT fk_gsl_game FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- DEVELOPED_BY : M:N between GAMES and DEVELOPERS.
-- -----------------------------------------------------------------------------
CREATE TABLE DEVELOPED_BY (
  GameID INT NOT NULL,
  UserID INT NOT NULL,
  PRIMARY KEY (GameID, UserID),
  CONSTRAINT fk_db_game FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE,
  CONSTRAINT fk_db_dev  FOREIGN KEY (UserID)
    REFERENCES DEVELOPERS(UserID) ON DELETE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- GENRES : lookup table.
-- -----------------------------------------------------------------------------
CREATE TABLE GENRES (
  GenreID   INT AUTO_INCREMENT PRIMARY KEY,
  GenreName VARCHAR(40) NOT NULL UNIQUE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- CATEGORIZED : M:N between GAMES and GENRES.
-- -----------------------------------------------------------------------------
CREATE TABLE CATEGORIZED (
  GameID  INT NOT NULL,
  GenreID INT NOT NULL,
  PRIMARY KEY (GameID, GenreID),
  CONSTRAINT fk_cat_game  FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE,
  CONSTRAINT fk_cat_genre FOREIGN KEY (GenreID)
    REFERENCES GENRES(GenreID) ON DELETE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- PLATFORMS : composite attribute MinSystemReq is flattened into four
-- columns (MinOS, MinCPU, MinGPU, MinRAM) so each sub-part is queryable
-- for search filters.
-- -----------------------------------------------------------------------------
CREATE TABLE PLATFORMS (
  PlatformID   INT AUTO_INCREMENT PRIMARY KEY,
  PlatformName VARCHAR(60) NOT NULL UNIQUE,
  MinOS        VARCHAR(60),
  MinCPU       VARCHAR(80),
  MinGPU       VARCHAR(80),
  MinRAM       INT,                              -- minimum RAM in GB
  CONSTRAINT chk_plat_ram CHECK (MinRAM IS NULL OR MinRAM > 0)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- RUNS_ON : M:N between GAMES and PLATFORMS.
-- -----------------------------------------------------------------------------
CREATE TABLE RUNS_ON (
  GameID     INT NOT NULL,
  PlatformID INT NOT NULL,
  PRIMARY KEY (GameID, PlatformID),
  CONSTRAINT fk_ro_game FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE,
  CONSTRAINT fk_ro_plat FOREIGN KEY (PlatformID)
    REFERENCES PLATFORMS(PlatformID) ON DELETE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- ACHIEVEMENTS : each achievement belongs to exactly one game (Provides).
-- -----------------------------------------------------------------------------
CREATE TABLE ACHIEVEMENTS (
  AchievementID INT AUTO_INCREMENT PRIMARY KEY,
  Name          VARCHAR(100) NOT NULL,
  Description   VARCHAR(255),
  PointValue    INT NOT NULL,
  GameID        INT NOT NULL,
  CONSTRAINT fk_ach_game FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE,
  CONSTRAINT chk_ach_points CHECK (PointValue > 0)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- UNLOCKS : M:N between GAMERS and ACHIEVEMENTS with relationship
-- attribute UnlockTimestamp.
-- -----------------------------------------------------------------------------
CREATE TABLE UNLOCKS (
  UserID          INT NOT NULL,
  AchievementID   INT NOT NULL,
  UnlockTimestamp DATETIME NOT NULL,
  PRIMARY KEY (UserID, AchievementID),
  CONSTRAINT fk_unl_gamer FOREIGN KEY (UserID)
    REFERENCES GAMERS(UserID) ON DELETE CASCADE,
  CONSTRAINT fk_unl_ach   FOREIGN KEY (AchievementID)
    REFERENCES ACHIEVEMENTS(AchievementID) ON DELETE CASCADE
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- REVIEWS : written by exactly one gamer and targets exactly one game.
-- AdminID is optional because moderation is (0,1).
-- -----------------------------------------------------------------------------
CREATE TABLE REVIEWS (
  ReviewID    INT AUTO_INCREMENT PRIMARY KEY,
  CommentText TEXT,
  StarRating  TINYINT NOT NULL,
  LastUpdated DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
              ON UPDATE CURRENT_TIMESTAMP,
  UserID      INT NOT NULL,                      -- author (gamer)
  GameID      INT NOT NULL,
  AdminID     INT NULL,                          -- optional moderator
  CONSTRAINT fk_rev_gamer FOREIGN KEY (UserID)
    REFERENCES GAMERS(UserID) ON DELETE CASCADE,
  CONSTRAINT fk_rev_game  FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE CASCADE,
  CONSTRAINT fk_rev_admin FOREIGN KEY (AdminID)
    REFERENCES ADMINISTRATORS(UserID) ON DELETE SET NULL,
  CONSTRAINT chk_rev_star CHECK (StarRating BETWEEN 1 AND 5)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- ORDERS : placed by exactly one gamer.
-- -----------------------------------------------------------------------------
CREATE TABLE ORDERS (
  OrderID       INT AUTO_INCREMENT PRIMARY KEY,
  OrderDate     DATETIME NOT NULL,
  TotalAmount   DECIMAL(8,2) NOT NULL,
  PaymentMethod ENUM('CARD','PAYPAL','WALLET','CRYPTO') NOT NULL,
  UserID        INT NOT NULL,
  CONSTRAINT fk_ord_gamer FOREIGN KEY (UserID)
    REFERENCES GAMERS(UserID) ON DELETE CASCADE,
  CONSTRAINT chk_ord_total CHECK (TotalAmount >= 0)
) ENGINE=InnoDB;

-- -----------------------------------------------------------------------------
-- TRANSACTIONS : weak entity of ORDERS. PK (OrderID, Transaction_Num).
-- Each transaction line references exactly one GAME.
-- -----------------------------------------------------------------------------
CREATE TABLE TRANSACTIONS (
  OrderID         INT NOT NULL,
  Transaction_Num INT NOT NULL,
  SalePrice       DECIMAL(6,2) NOT NULL,
  DiscountApplied DECIMAL(5,2) NOT NULL DEFAULT 0,   -- percent discount
  GameID          INT NOT NULL,
  PRIMARY KEY (OrderID, Transaction_Num),
  CONSTRAINT fk_txn_order FOREIGN KEY (OrderID)
    REFERENCES ORDERS(OrderID) ON DELETE CASCADE,
  CONSTRAINT fk_txn_game  FOREIGN KEY (GameID)
    REFERENCES GAMES(GameID) ON DELETE RESTRICT,
  CONSTRAINT chk_txn_price CHECK (SalePrice >= 0),
  CONSTRAINT chk_txn_disc  CHECK (DiscountApplied BETWEEN 0 AND 100)
) ENGINE=InnoDB;


-- =============================================================================
-- SECTION 3: SAMPLE DATA (DML - INSERT)
-- Realistic records so aggregate queries and reports produce meaningful
-- output. Insert order mirrors FK dependencies.
-- =============================================================================

-- --- PUBLISHERS ---------------------------------------------------------------
INSERT INTO PUBLISHERS (CompanyName, Headquarters, FoundingYear) VALUES
  ('Pixelforge Studios',   'Austin, TX',        2008),
  ('Cascade Interactive',  'Seattle, WA',       2012),
  ('Nova Games',           'Montreal, Canada',  2005),
  ('Kurogane Entertainment','Kyoto, Japan',     1998);

-- --- USERS (15 = 8 gamers + 5 developers + 2 admins) --------------------------
INSERT INTO USERS (Username, Email, Password, RegistrationDate, AccountStatus) VALUES
  ('jaredc',    'jared.carson@example.com',   'pbkdf2_hash_01', '2024-01-12', 'ACTIVE'),
  ('lilyw',     'lily.wu@example.com',        'pbkdf2_hash_02', '2024-02-03', 'ACTIVE'),
  ('mariot',    'mario.torres@example.com',   'pbkdf2_hash_03', '2024-03-19', 'ACTIVE'),
  ('theoa',     'theo.armstrong@example.com', 'pbkdf2_hash_04', '2024-04-22', 'ACTIVE'),
  ('suniw',     'suni.washington@example.com','pbkdf2_hash_05', '2024-05-30', 'SUSPENDED'),
  ('kaivega',   'kai.vega@example.com',       'pbkdf2_hash_06', '2024-06-11', 'ACTIVE'),
  ('ivyparker', 'ivy.parker@example.com',     'pbkdf2_hash_07', '2024-07-04', 'ACTIVE'),
  ('oliverk',   'oliver.knox@example.com',    'pbkdf2_hash_08', '2024-08-15', 'ACTIVE'),
  ('bendev',    'ben.rivera@pixelforge.com',  'pbkdf2_hash_09', '2023-02-02', 'ACTIVE'),
  ('karadev',   'kara.lin@cascade.com',       'pbkdf2_hash_10', '2023-03-03', 'ACTIVE'),
  ('luisdev',   'luis.munoz@novagames.com',   'pbkdf2_hash_11', '2022-11-14', 'ACTIVE'),
  ('zoedev',    'zoe.nakamura@kurogane.jp',   'pbkdf2_hash_12', '2022-12-21', 'ACTIVE'),
  ('maidev',    'mai.chen@pixelforge.com',    'pbkdf2_hash_13', '2024-01-09', 'ACTIVE'),
  ('adminroot', 'alex.stone@gametech.com',    'pbkdf2_hash_14', '2023-01-01', 'ACTIVE'),
  ('modcasey',  'casey.brown@gametech.com',   'pbkdf2_hash_15', '2023-06-18', 'ACTIVE');

-- --- GAMERS (users 1-8) -------------------------------------------------------
INSERT INTO GAMERS (UserID, Bio, Level, TotalPlaytime) VALUES
  (1, 'Competitive FPS enthusiast and part-time streamer.',        42, 1280),
  (2, 'Cozy game collector. 100%-completion fan.',                 67, 2100),
  (3, 'Strategy and city-builder nerd.',                           31,  540),
  (4, 'RPG storyline hunter. Loves long campaigns.',               58, 1760),
  (5, 'Racing sim fan. Currently taking a break.',                 22,  310),
  (6, 'Indie game explorer. Writes reviews weekly.',               49, 1420),
  (7, 'Speedrunner-in-training.',                                  74, 2550),
  (8, 'Puzzle/strategy hybrid enjoyer.',                           38,  880);

-- --- DEVELOPERS (users 9-13) --------------------------------------------------
INSERT INTO DEVELOPERS (UserID, StudioName, WebsiteURL, DevTaxID, PublisherID) VALUES
  (9,  'Bronze Hammer Studio', 'https://bronzehammer.dev', 'TAX-BH-0091', 1),
  (10, 'Halcyon Works',        'https://halcyonworks.io',  'TAX-HW-0132', 2),
  (11, 'Nightlamp Labs',       'https://nightlamp.games',  'TAX-NL-0417', 3),
  (12, 'Shiro Forge',          'https://shiroforge.jp',    'TAX-SF-0220', 4),
  (13, 'Ember Glass',          'https://emberglass.art',   'TAX-EG-0538', 1);

-- --- ADMINISTRATORS (users 14-15) ---------------------------------------------
INSERT INTO ADMINISTRATORS (UserID, AdminLevel, EmployeeID, LastActionTimestamp) VALUES
  (14, 'SUPERADMIN', 'EMP-0001', '2026-04-10 14:22:00'),
  (15, 'MODERATOR',  'EMP-0014', '2026-04-18 09:05:00');

-- --- GAMES (15) ---------------------------------------------------------------
INSERT INTO GAMES (Title, Price, ReleaseDate, AgeRating, PublisherID) VALUES
  ('Aetherbound',         39.99, '2023-05-10', 'T', 1),
  ('Neon Drift X',        29.99, '2024-02-14', 'E', 2),
  ('Mythic Forge',        49.99, '2022-09-01', 'T', 1),
  ('Shadow Protocol',     59.99, '2023-11-20', 'M', 3),
  ('Starlance Odyssey',   69.99, '2025-03-03', 'T', 4),
  ('Tidebreaker',         24.99, '2023-07-18', 'E10',1),
  ('Cosmic Cartographer', 19.99, '2024-06-05', 'E', 2),
  ('Chrome Kingdom',      44.99, '2022-10-30', 'T', 3),
  ('Hollow Reign',        54.99, '2023-08-22', 'M', 4),
  ('Echo Lab 2049',       34.99, '2024-04-09', 'T', 1),
  ('Pixel Racers GT',     14.99, '2023-12-01', 'E', 2),
  ('Stormwatcher',        27.99, '2022-05-25', 'T', 3),
  ('Forest of Verse',     21.99, '2024-09-12', 'E', 4),
  ('Orbital Wrath',       59.99, '2025-01-15', 'M', 1),
  ('Velvet Chamber',       9.99, '2021-11-04', 'M', 2);

-- --- DLCS ---------------------------------------------------------------------
INSERT INTO DLCS (GameID, DLC_Num, Title, Price, ContentSize) VALUES
  (1, 1, 'Aetherbound: Crystal Expedition',      9.99, 2048),
  (1, 2, 'Aetherbound: Skybound Chapter',       14.99, 3072),
  (3, 1, 'Mythic Forge: Iron Age Pack',         12.99, 4096),
  (3, 2, 'Mythic Forge: Shadow Smithing',        7.99, 1024),
  (3, 3, 'Mythic Forge: Dragon Heart',          19.99, 5120),
  (4, 1, 'Shadow Protocol: Deep Cover',         14.99, 3584),
  (5, 1, 'Starlance Odyssey: Nebula Edge',      19.99, 6144),
  (5, 2, 'Starlance Odyssey: Wayfarer Fleet',   12.99, 2560),
  (9, 1, 'Hollow Reign: Season of Ash',         11.99, 4608),
  (14, 1,'Orbital Wrath: Eclipse Operations',   16.99, 4096);

-- --- GAME_SUPPORTED_LANG (multi-valued attribute) -----------------------------
INSERT INTO GAME_SUPPORTED_LANG (GameID, Language) VALUES
  (1,'English'),(1,'Spanish'),(1,'French'),
  (2,'English'),(2,'Japanese'),
  (3,'English'),(3,'Spanish'),(3,'German'),(3,'French'),
  (4,'English'),(4,'German'),(4,'Russian'),
  (5,'English'),(5,'Japanese'),(5,'Spanish'),(5,'French'),(5,'Korean'),
  (6,'English'),(6,'Portuguese'),
  (7,'English'),(7,'French'),
  (8,'English'),(8,'Russian'),(8,'Polish'),
  (9,'English'),(9,'Japanese'),(9,'Chinese'),
  (10,'English'),(10,'Spanish'),
  (11,'English'),
  (12,'English'),(12,'Spanish'),
  (13,'English'),(13,'Japanese'),
  (14,'English'),(14,'French'),(14,'Spanish'),
  (15,'English');

-- --- DEVELOPED_BY -------------------------------------------------------------
INSERT INTO DEVELOPED_BY (GameID, UserID) VALUES
  (1,9),(1,13),
  (2,10),
  (3,9),(3,13),
  (4,11),
  (5,12),
  (6,9),
  (7,10),
  (8,11),
  (9,12),
  (10,13),
  (11,10),
  (12,11),
  (13,12),
  (14,9),(14,13),
  (15,10);

-- --- GENRES -------------------------------------------------------------------
INSERT INTO GENRES (GenreName) VALUES
  ('Action'),('Adventure'),('RPG'),('Strategy'),
  ('Racing'),('Simulation'),('Shooter'),('Puzzle');

-- --- CATEGORIZED --------------------------------------------------------------
INSERT INTO CATEGORIZED (GameID, GenreID) VALUES
  (1,1),(1,3),(1,2),
  (2,5),(2,6),
  (3,3),(3,2),
  (4,7),(4,1),
  (5,3),(5,2),(5,4),
  (6,2),(6,8),
  (7,2),(7,6),
  (8,4),(8,1),
  (9,3),(9,1),
  (10,8),(10,4),
  (11,5),
  (12,4),(12,6),
  (13,2),(13,8),
  (14,7),(14,1),(14,3),
  (15,2);

-- --- PLATFORMS ----------------------------------------------------------------
INSERT INTO PLATFORMS (PlatformName, MinOS, MinCPU, MinGPU, MinRAM) VALUES
  ('PC (Windows)',        'Windows 11',    'Intel i5-10400 / Ryzen 5 3600', 'GTX 1660 / RX 5600',  16),
  ('PlayStation 5',       'PS5 System SW', 'AMD Zen 2 (8-core)',            'AMD RDNA 2',          16),
  ('Xbox Series X',       'Xbox OS',       'AMD Zen 2 (8-core)',            'AMD RDNA 2',          16),
  ('Nintendo Switch 2',   'Switch 2 OS',   'NVIDIA Tegra T239',             'NVIDIA Ampere',        8),
  ('macOS (Apple Silicon)','macOS 14',     'Apple M1',                      'Apple M1 GPU',         8);

-- --- RUNS_ON ------------------------------------------------------------------
INSERT INTO RUNS_ON (GameID, PlatformID) VALUES
  (1,1),(1,2),(1,3),(1,5),
  (2,1),(2,2),(2,3),(2,4),
  (3,1),(3,2),(3,3),(3,5),
  (4,1),(4,2),(4,3),
  (5,1),(5,2),(5,3),(5,5),
  (6,1),(6,4),(6,5),
  (7,1),(7,4),(7,5),
  (8,1),(8,2),(8,3),
  (9,1),(9,2),(9,3),
  (10,1),(10,5),
  (11,1),(11,2),(11,3),(11,4),
  (12,1),(12,3),
  (13,1),(13,4),(13,5),
  (14,1),(14,2),(14,3),
  (15,1),(15,5);

-- --- ACHIEVEMENTS -------------------------------------------------------------
INSERT INTO ACHIEVEMENTS (Name, Description, PointValue, GameID) VALUES
  ('First Flight',       'Complete the prologue of Aetherbound',        10, 1),
  ('Crystal Collector',  'Collect 50 crystals in Aetherbound',          25, 1),
  ('Sky Master',         'Beat all sky challenges in Aetherbound',      50, 1),
  ('Gearhead',           'Win 10 races in Neon Drift X',                15, 2),
  ('Nitro King',         'Perform 100 drift combos in Neon Drift X',    30, 2),
  ('Blade Smith',        'Forge 25 weapons in Mythic Forge',            20, 3),
  ('Dragon Slayer',      'Defeat the Dragon Heart boss',                75, 3),
  ('Ghost Protocol',     'Finish Shadow Protocol on Hard difficulty',   60, 4),
  ('Navigator',          'Chart 20 star systems in Starlance Odyssey',  30, 5),
  ('Captain''s Log',     'Complete the Wayfarer Fleet DLC',             40, 5),
  ('Tide Tamer',         'Win a Tidebreaker tournament',                20, 6),
  ('Cartographer',       'Map 10 planets in Cosmic Cartographer',       25, 7),
  ('King Maker',         'Build a kingdom in Chrome Kingdom',           35, 8),
  ('Silent Reign',       'Finish Hollow Reign without dying',          100, 9),
  ('Lab Rat',            'Solve 30 puzzles in Echo Lab 2049',           20,10),
  ('Checkered Flag',     'Win all Pixel Racers GT tracks',              40,11),
  ('Storm Chaser',       'Track 50 storms in Stormwatcher',             15,12),
  ('Poet Laureate',      'Find all sonnets in Forest of Verse',         25,13),
  ('Orbit Breaker',      'Clear the Orbital Wrath campaign',            70,14),
  ('Final Cut',          'Finish Velvet Chamber',                       10,15);

-- --- UNLOCKS (M:N with UnlockTimestamp relationship attribute) ----------------
INSERT INTO UNLOCKS (UserID, AchievementID, UnlockTimestamp) VALUES
  (1, 1, '2024-06-02 20:11:00'),
  (1, 2, '2024-07-14 22:40:00'),
  (1, 8, '2024-10-09 23:55:00'),
  (1, 9, '2025-04-01 21:12:00'),
  (2, 1, '2024-05-20 19:03:00'),
  (2, 4, '2024-08-15 18:33:00'),
  (2, 6, '2024-09-11 20:20:00'),
  (2, 7, '2024-11-23 21:45:00'),
  (2, 12,'2025-01-09 22:04:00'),
  (2, 20,'2025-02-17 23:10:00'),
  (3, 13,'2024-03-18 17:20:00'),
  (3, 17,'2024-04-22 18:15:00'),
  (3, 15,'2024-10-30 20:30:00'),
  (4, 6, '2024-07-01 21:18:00'),
  (4, 7, '2024-08-22 22:47:00'),
  (4, 14,'2024-12-14 23:59:00'),
  (4, 19,'2025-03-10 22:02:00'),
  (6, 4, '2024-09-03 19:40:00'),
  (6, 16,'2024-12-28 20:15:00'),
  (6, 11,'2025-02-02 18:25:00'),
  (6, 18,'2025-03-07 19:35:00'),
  (7, 1, '2024-08-04 20:20:00'),
  (7, 2, '2024-09-19 21:40:00'),
  (7, 3, '2024-11-08 23:00:00'),
  (7, 10,'2025-04-14 22:35:00'),
  (7, 14,'2025-02-22 23:44:00'),
  (8, 6, '2024-12-01 20:05:00'),
  (8, 15,'2025-01-16 19:18:00'),
  (8, 18,'2025-02-27 21:42:00');

-- --- ORDERS -------------------------------------------------------------------
INSERT INTO ORDERS (OrderDate, TotalAmount, PaymentMethod, UserID) VALUES
  ('2024-06-10 15:22:00',  69.98, 'CARD',   1),
  ('2024-07-20 12:05:00',  39.99, 'PAYPAL', 1),
  ('2024-09-28 18:47:00',  54.99, 'WALLET', 1),
  ('2024-05-15 10:11:00',  94.98, 'CARD',   2),
  ('2024-08-01 14:03:00',  64.98, 'CARD',   2),
  ('2024-11-02 09:33:00',  29.99, 'WALLET', 2),
  ('2025-01-12 22:08:00',  49.99, 'CARD',   2),
  ('2024-03-17 13:27:00',  44.99, 'PAYPAL', 3),
  ('2024-12-14 19:50:00',  14.99, 'CARD',   3),
  ('2024-07-02 20:15:00', 124.97, 'CARD',   4),
  ('2024-10-19 17:33:00',  59.99, 'CRYPTO', 4),
  ('2024-08-30 16:44:00',  19.99, 'WALLET', 6),
  ('2025-02-05 18:12:00',  89.98, 'CARD',   6),
  ('2024-09-05 14:22:00',  59.98, 'PAYPAL', 7),
  ('2025-03-22 12:30:00', 139.97, 'CARD',   7),
  ('2024-11-28 21:04:00',  79.98, 'CARD',   8);

-- --- TRANSACTIONS (weak entity of ORDERS) -------------------------------------
-- Order 1: Aetherbound + Tidebreaker (1, 6)
INSERT INTO TRANSACTIONS (OrderID, Transaction_Num, SalePrice, DiscountApplied, GameID) VALUES
  (1, 1, 39.99,  0.00, 1),
  (1, 2, 24.99,  0.00, 6),
  -- Order 2: Aetherbound sequel purchase (for user 1)
  (2, 1, 39.99,  0.00, 10),
  -- Order 3: Shadow Protocol
  (3, 1, 54.99,  8.33, 4),
  -- Order 4: Mythic Forge + Cosmic Cartographer + Pixel Racers GT
  (4, 1, 49.99, 0.00, 3),
  (4, 2, 19.99, 0.00, 7),
  (4, 3, 24.99, 16.67,2),
  -- Order 5: Tidebreaker + Neon Drift X + Chrome Kingdom (discount stack)
  (5, 1, 19.99, 20.00, 6),
  (5, 2, 29.99,  0.00, 2),
  (5, 3, 14.99, 66.68, 8),
  -- Order 6: Neon Drift X
  (6, 1, 29.99,  0.00, 2),
  -- Order 7: Hollow Reign (discounted)
  (7, 1, 49.99,  9.09, 9),
  -- Order 8: Chrome Kingdom (full price)
  (8, 1, 44.99,  0.00, 8),
  -- Order 9: Pixel Racers GT
  (9, 1, 14.99,  0.00,11),
  -- Order 10: Starlance Odyssey + Mythic Forge
  (10, 1, 69.99, 0.00, 5),
  (10, 2, 44.99,10.00, 3),
  (10, 3,  9.99,  0.00,15),
  -- Order 11: Shadow Protocol
  (11, 1, 59.99, 0.00, 4),
  -- Order 12: Cosmic Cartographer
  (12, 1, 19.99, 0.00, 7),
  -- Order 13: Orbital Wrath + Echo Lab 2049
  (13, 1, 54.99, 8.33,14),
  (13, 2, 34.99, 0.00,10),
  -- Order 14: Hollow Reign + Forest of Verse
  (14, 1, 49.99, 9.09, 9),
  (14, 2,  9.99,54.57,13),
  -- Order 15: Starlance Odyssey + Aetherbound + Mythic Forge
  (15, 1, 69.99, 0.00, 5),
  (15, 2, 39.99, 0.00, 1),
  (15, 3, 29.99,40.00, 3),
  -- Order 16: Shadow Protocol + Stormwatcher
  (16, 1, 59.99,  0.00, 4),
  (16, 2, 19.99,28.58,12);

-- --- REVIEWS ------------------------------------------------------------------
INSERT INTO REVIEWS (CommentText, StarRating, LastUpdated, UserID, GameID, AdminID) VALUES
  ('Beautiful art, tight controls. Loved it.',                  5, '2024-06-15 10:00:00', 1,  1, 15),
  ('Boss fights drag but music is incredible.',                 4, '2024-08-03 09:14:00', 1, 10, NULL),
  ('Story felt rushed but combat is addictive.',                3, '2024-10-05 20:12:00', 1,  4, 15),
  ('Cozy perfection. 200 hours in.',                            5, '2024-05-21 12:30:00', 2,  6, NULL),
  ('Neon Drift X nails arcade racing.',                         5, '2024-06-01 14:00:00', 2,  2, NULL),
  ('Mythic Forge DLC is essential.',                            4, '2024-09-20 17:15:00', 2,  3, 15),
  ('Crashes too often on Switch.',                              2, '2024-11-10 22:40:00', 2,  8, 14),
  ('Final Cut is a masterpiece.',                               5, '2025-02-18 11:05:00', 2, 15, NULL),
  ('Chrome Kingdom is deeper than it looks.',                   4, '2024-04-02 18:00:00', 3,  8, NULL),
  ('Stormwatcher is niche but great.',                          4, '2024-05-10 19:35:00', 3, 12, NULL),
  ('Echo Lab 2049 puzzles made me feel smart.',                 5, '2024-10-29 21:00:00', 3, 10, NULL),
  ('Mythic Forge changed how I play RPGs.',                     5, '2024-07-03 13:14:00', 4,  3, NULL),
  ('Hollow Reign difficulty spike is brutal.',                  3, '2024-08-30 20:22:00', 4,  9, 15),
  ('Orbital Wrath feels like a sequel worth waiting for.',      5, '2025-03-15 14:48:00', 4, 14, NULL),
  ('Neon Drift X is fun in bursts.',                            4, '2024-09-04 16:12:00', 6,  2, NULL),
  ('Pixel Racers GT is a charming indie.',                      4, '2024-12-29 20:04:00', 6, 11, NULL),
  ('Tidebreaker surprised me. Lovely chill vibes.',             5, '2025-02-05 18:55:00', 6,  6, NULL),
  ('Forest of Verse is a poem.',                                5, '2025-03-09 11:24:00', 6, 13, NULL),
  ('Aetherbound nails traversal.',                              5, '2024-08-06 10:40:00', 7,  1, NULL),
  ('Echo Lab 2049 bugged out on a puzzle. Wasted my time.',     2, '2024-12-15 22:32:00', 7, 10, 15),
  ('Starlance Odyssey is massive and gorgeous.',                5, '2025-04-15 19:47:00', 7,  5, NULL),
  ('Hollow Reign broke my controller. Worth it.',               4, '2025-02-25 20:10:00', 7,  9, NULL),
  ('Mythic Forge is still my favorite after all these years.',  5, '2024-12-10 15:22:00', 8,  3, NULL),
  ('Echo Lab 2049 will keep you up past 3AM.',                  4, '2025-01-18 23:00:00', 8, 10, NULL),
  ('Forest of Verse is short but memorable.',                   4, '2025-03-01 14:12:00', 8, 13, NULL),
  ('Velvet Chamber is bleak. Not for everyone.',                3, '2025-03-20 22:45:00', 2, 15, 14);


-- =============================================================================
-- SECTION 4: ROLE-BASED SQL VIEWS
-- Each user class of the GameTech Marketplace sees only what is relevant
-- to them. Views are defined directly in SQL (not in the Django layer)
-- per rubric requirement #4.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 4.1 Derived attribute TotalDLCs (Section 6 of the design doc).
-- This view exposes the count of DLC rows per game, matching the derived
-- attribute modeled on the EER.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_game_total_dlcs AS
  SELECT g.GameID, g.Title,
         COUNT(d.DLC_Num) AS TotalDLCs
  FROM GAMES g
  LEFT JOIN DLCS d ON d.GameID = g.GameID
  GROUP BY g.GameID, g.Title;

-- -----------------------------------------------------------------------------
-- 4.2 GAMER VIEW: marketplace catalog a gamer sees when browsing.
-- Exposes public-facing game information plus average star rating so the
-- storefront can sort/filter on reception.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_gamer_game_catalog AS
  SELECT g.GameID,
         g.Title,
         g.Price,
         g.ReleaseDate,
         g.AgeRating,
         p.CompanyName AS Publisher,
         ROUND(AVG(r.StarRating), 2) AS AvgRating,
         COUNT(DISTINCT r.ReviewID)  AS ReviewCount
  FROM GAMES g
  JOIN PUBLISHERS p ON p.PublisherID = g.PublisherID
  LEFT JOIN REVIEWS r ON r.GameID = g.GameID
  GROUP BY g.GameID, g.Title, g.Price, g.ReleaseDate, g.AgeRating, p.CompanyName;

-- -----------------------------------------------------------------------------
-- 4.3 GAMER VIEW: a gamer's own purchase history (personalised).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_gamer_purchase_history AS
  SELECT o.UserID,
         o.OrderID,
         o.OrderDate,
         o.PaymentMethod,
         t.Transaction_Num,
         g.Title       AS GameTitle,
         t.SalePrice,
         t.DiscountApplied
  FROM ORDERS o
  JOIN TRANSACTIONS t ON t.OrderID = o.OrderID
  JOIN GAMES g       ON g.GameID  = t.GameID;

-- -----------------------------------------------------------------------------
-- 4.4 DEVELOPER VIEW: games a developer has contributed to, plus rollup
-- metrics they care about (revenue earned, review score, active DLCs).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_developer_my_games AS
  SELECT d.UserID       AS DeveloperUserID,
         d.StudioName,
         g.GameID,
         g.Title,
         g.Price,
         (SELECT COUNT(*) FROM DLCS dl WHERE dl.GameID = g.GameID)      AS TotalDLCs,
         (SELECT COUNT(*) FROM REVIEWS rv WHERE rv.GameID = g.GameID)   AS ReviewCount,
         (SELECT ROUND(AVG(rv.StarRating),2) FROM REVIEWS rv
          WHERE rv.GameID = g.GameID)                                    AS AvgRating,
         (SELECT COALESCE(SUM(t.SalePrice * (1 - t.DiscountApplied/100)),0)
          FROM TRANSACTIONS t WHERE t.GameID = g.GameID)                 AS GrossRevenue
  FROM DEVELOPERS d
  JOIN DEVELOPED_BY db ON db.UserID = d.UserID
  JOIN GAMES g        ON g.GameID  = db.GameID;

-- -----------------------------------------------------------------------------
-- 4.5 PUBLISHER VIEW: portfolio of a publisher (all games + revenue).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_publisher_portfolio AS
  SELECT p.PublisherID,
         p.CompanyName,
         g.GameID,
         g.Title,
         g.Price,
         COUNT(DISTINCT db.UserID)  AS DeveloperCount,
         COALESCE(SUM(t.SalePrice * (1 - t.DiscountApplied/100)), 0) AS GrossRevenue
  FROM PUBLISHERS p
  JOIN GAMES g         ON g.PublisherID = p.PublisherID
  LEFT JOIN DEVELOPED_BY db ON db.GameID = g.GameID
  LEFT JOIN TRANSACTIONS t  ON t.GameID  = g.GameID
  GROUP BY p.PublisherID, p.CompanyName, g.GameID, g.Title, g.Price;

-- -----------------------------------------------------------------------------
-- 4.6 ADMIN VIEW: moderation queue - reviews that have not yet been
-- moderated (AdminID IS NULL). Useful for moderators to claim work.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_admin_review_queue AS
  SELECT r.ReviewID,
         r.StarRating,
         r.CommentText,
         r.LastUpdated,
         u.Username AS Author,
         g.Title    AS GameTitle
  FROM REVIEWS r
  JOIN USERS u ON u.UserID = r.UserID
  JOIN GAMES g ON g.GameID = r.GameID
  WHERE r.AdminID IS NULL;

-- -----------------------------------------------------------------------------
-- 4.7 ADMIN VIEW: consolidated user/account activity. Superadmins use this
-- for audit decisions (e.g. suspensions).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_admin_user_activity AS
  SELECT u.UserID,
         u.Username,
         u.Email,
         u.AccountStatus,
         CASE
           WHEN ga.UserID IS NOT NULL THEN 'GAMER'
           WHEN dv.UserID IS NOT NULL THEN 'DEVELOPER'
           WHEN ad.UserID IS NOT NULL THEN 'ADMIN'
           ELSE 'UNKNOWN'
         END                                   AS Role,
         (SELECT COUNT(*) FROM ORDERS o   WHERE o.UserID = u.UserID)  AS OrderCount,
         (SELECT COUNT(*) FROM REVIEWS rv WHERE rv.UserID = u.UserID) AS ReviewCount,
         (SELECT COUNT(*) FROM UNLOCKS un WHERE un.UserID = u.UserID) AS AchievementCount
  FROM USERS u
  LEFT JOIN GAMERS         ga ON ga.UserID = u.UserID
  LEFT JOIN DEVELOPERS     dv ON dv.UserID = u.UserID
  LEFT JOIN ADMINISTRATORS ad ON ad.UserID = u.UserID;


-- =============================================================================
-- SECTION 5: BASIC DML - RETRIEVAL EXAMPLES
-- Every query is annotated with its real-world meaning in the application.
-- =============================================================================

-- 5.1 List every game in the catalog with its price and publisher name.
SELECT g.Title, g.Price, p.CompanyName AS Publisher
FROM GAMES g
JOIN PUBLISHERS p ON p.PublisherID = g.PublisherID
ORDER BY g.Title;

-- 5.2 Look up a specific game by exact title.
SELECT * FROM GAMES WHERE Title = 'Aetherbound';

-- 5.3 Search games by keyword (LIKE) - used by the storefront search bar.
SELECT GameID, Title, Price FROM GAMES
WHERE Title LIKE '%Forge%';

-- 5.4 Games released in 2024.
SELECT Title, ReleaseDate, Price
FROM GAMES
WHERE YEAR(ReleaseDate) = 2024
ORDER BY ReleaseDate DESC;

-- 5.5 All active gamer usernames.
SELECT u.Username, u.Email, g.Level, g.TotalPlaytime
FROM USERS u
JOIN GAMERS g ON g.UserID = u.UserID
WHERE u.AccountStatus = 'ACTIVE';

-- 5.6 All supported languages for a specific game (multi-valued attribute).
SELECT Language FROM GAME_SUPPORTED_LANG WHERE GameID = 5;

-- 5.7 All DLCs for a specific game.
SELECT DLC_Num, Title, Price FROM DLCS WHERE GameID = 3 ORDER BY DLC_Num;

-- 5.8 All achievements for a specific game.
SELECT Name, PointValue FROM ACHIEVEMENTS WHERE GameID = 1;

-- 5.9 A gamer's order list.
SELECT OrderID, OrderDate, TotalAmount, PaymentMethod
FROM ORDERS
WHERE UserID = 2
ORDER BY OrderDate DESC;

-- 5.10 All reviews for a game.
SELECT r.StarRating, r.CommentText, u.Username AS Author, r.LastUpdated
FROM REVIEWS r
JOIN USERS u ON u.UserID = r.UserID
WHERE r.GameID = 3
ORDER BY r.LastUpdated DESC;

-- 5.11 All platforms and their minimum RAM requirement.
SELECT PlatformName, MinOS, MinCPU, MinGPU, MinRAM FROM PLATFORMS;

-- 5.12 Games available on macOS (Apple Silicon).
SELECT g.Title
FROM GAMES g
JOIN RUNS_ON ro ON ro.GameID = g.GameID
JOIN PLATFORMS p ON p.PlatformID = ro.PlatformID
WHERE p.PlatformName = 'macOS (Apple Silicon)';


-- =============================================================================
-- SECTION 6: COMPLEX DML - JOINS, AGGREGATIONS, SUBQUERIES, REPORTS
-- These demonstrate the full range required by the rubric.
-- =============================================================================

-- 6.1 Top 5 highest-rated games (aggregation + HAVING + ORDER BY).
-- Only counts games with at least two reviews to avoid noisy 5-star singletons.
SELECT g.Title,
       ROUND(AVG(r.StarRating), 2) AS AvgRating,
       COUNT(r.ReviewID)           AS ReviewCount
FROM GAMES g
JOIN REVIEWS r ON r.GameID = g.GameID
GROUP BY g.GameID, g.Title
HAVING COUNT(r.ReviewID) >= 2
ORDER BY AvgRating DESC, ReviewCount DESC
LIMIT 5;

-- 6.2 Total marketplace revenue per publisher (multi-table join + GROUP BY).
SELECT p.CompanyName,
       COUNT(DISTINCT g.GameID)                                          AS TitleCount,
       COUNT(t.OrderID)                                                  AS UnitsSold,
       ROUND(SUM(t.SalePrice * (1 - t.DiscountApplied/100)), 2)          AS GrossRevenue
FROM PUBLISHERS p
JOIN GAMES g        ON g.PublisherID = p.PublisherID
JOIN TRANSACTIONS t ON t.GameID      = g.GameID
GROUP BY p.PublisherID, p.CompanyName
ORDER BY GrossRevenue DESC;

-- 6.3 Top-spending gamers (JOIN + GROUP BY + ORDER BY).
SELECT u.Username,
       COUNT(DISTINCT o.OrderID) AS OrderCount,
       ROUND(SUM(o.TotalAmount), 2) AS LifetimeSpend
FROM USERS u
JOIN GAMERS ga ON ga.UserID = u.UserID
JOIN ORDERS o  ON o.UserID  = u.UserID
GROUP BY u.UserID, u.Username
ORDER BY LifetimeSpend DESC
LIMIT 10;

-- 6.4 Monthly revenue trend for the marketplace (time-bucket aggregation).
SELECT DATE_FORMAT(o.OrderDate, '%Y-%m') AS YearMonth,
       COUNT(DISTINCT o.OrderID)         AS Orders,
       ROUND(SUM(o.TotalAmount), 2)      AS Revenue
FROM ORDERS o
GROUP BY DATE_FORMAT(o.OrderDate, '%Y-%m')
ORDER BY YearMonth;

-- 6.5 Games that have more DLCs than the average (NESTED SUBQUERY).
SELECT g.Title,
       (SELECT COUNT(*) FROM DLCS d WHERE d.GameID = g.GameID) AS DLCCount
FROM GAMES g
WHERE (SELECT COUNT(*) FROM DLCS d WHERE d.GameID = g.GameID)
      > (SELECT AVG(c) FROM (
           SELECT COUNT(*) AS c FROM DLCS GROUP BY GameID
        ) AS per_game)
ORDER BY DLCCount DESC;

-- 6.6 Games that have never been reviewed (LEFT JOIN + IS NULL).
SELECT g.GameID, g.Title
FROM GAMES g
LEFT JOIN REVIEWS r ON r.GameID = g.GameID
WHERE r.ReviewID IS NULL;

-- 6.7 Games priced ABOVE the average price of their own genre
-- (CORRELATED SUBQUERY with GROUP BY in the outer query).
SELECT g.Title, gn.GenreName, g.Price
FROM GAMES g
JOIN CATEGORIZED c ON c.GameID = g.GameID
JOIN GENRES gn     ON gn.GenreID = c.GenreID
WHERE g.Price > (
  SELECT AVG(g2.Price)
  FROM GAMES g2
  JOIN CATEGORIZED c2 ON c2.GameID = g2.GameID
  WHERE c2.GenreID = c.GenreID
)
ORDER BY gn.GenreName, g.Price DESC;

-- 6.8 Gamers who have unlocked achievements for EVERY game they have
-- purchased (relational-division style, NOT EXISTS nesting).
-- i.e., "for every game they bought, there exists at least one unlocked
-- achievement from that game".
SELECT DISTINCT u.Username
FROM USERS u
JOIN GAMERS ga ON ga.UserID = u.UserID
WHERE NOT EXISTS (
  SELECT 1
  FROM TRANSACTIONS t
  JOIN ORDERS o ON o.OrderID = t.OrderID
  WHERE o.UserID = u.UserID
    AND NOT EXISTS (
      SELECT 1
      FROM UNLOCKS un
      JOIN ACHIEVEMENTS a ON a.AchievementID = un.AchievementID
      WHERE un.UserID = u.UserID
        AND a.GameID  = t.GameID
    )
)
AND EXISTS (SELECT 1 FROM ORDERS o2 WHERE o2.UserID = u.UserID);

-- 6.9 Top 3 achievements by unlock count (aggregation + LIMIT).
SELECT a.Name,
       g.Title AS GameTitle,
       COUNT(un.UserID) AS TimesUnlocked
FROM ACHIEVEMENTS a
JOIN GAMES    g  ON g.GameID = a.GameID
LEFT JOIN UNLOCKS un ON un.AchievementID = a.AchievementID
GROUP BY a.AchievementID, a.Name, g.Title
ORDER BY TimesUnlocked DESC, a.Name
LIMIT 3;

-- 6.10 Publisher whose games have the highest average price (SUBQUERY
-- in FROM clause / derived table).
SELECT CompanyName, AvgPrice
FROM (
  SELECT p.CompanyName, ROUND(AVG(g.Price), 2) AS AvgPrice
  FROM PUBLISHERS p
  JOIN GAMES g ON g.PublisherID = p.PublisherID
  GROUP BY p.PublisherID, p.CompanyName
) AS pub_avg
ORDER BY AvgPrice DESC
LIMIT 1;

-- 6.11 Developer productivity report: games contributed + average rating
-- across those games (multi-join + GROUP BY).
SELECT u.Username                           AS Developer,
       d.StudioName,
       COUNT(DISTINCT db.GameID)            AS GamesWorkedOn,
       ROUND(AVG(r.StarRating), 2)          AS AvgGameRating
FROM USERS u
JOIN DEVELOPERS d   ON d.UserID = u.UserID
LEFT JOIN DEVELOPED_BY db ON db.UserID = u.UserID
LEFT JOIN REVIEWS r       ON r.GameID  = db.GameID
GROUP BY u.UserID, u.Username, d.StudioName
ORDER BY GamesWorkedOn DESC;

-- 6.12 Low-rated hits: games with AVG rating < 3.5 but total gross
-- revenue greater than $100 (HAVING + compound aggregate).
SELECT g.Title,
       ROUND(AVG(r.StarRating), 2)                                 AS AvgRating,
       ROUND(SUM(t.SalePrice * (1 - t.DiscountApplied/100)), 2)    AS GrossRevenue
FROM GAMES g
JOIN REVIEWS r      ON r.GameID = g.GameID
JOIN TRANSACTIONS t ON t.GameID = g.GameID
GROUP BY g.GameID, g.Title
HAVING AVG(r.StarRating) < 3.5
   AND SUM(t.SalePrice * (1 - t.DiscountApplied/100)) > 100
ORDER BY GrossRevenue DESC;

-- 6.13 Games available on EVERY platform in the catalog (division via
-- NOT EXISTS - relational-division pattern).
SELECT g.GameID, g.Title
FROM GAMES g
WHERE NOT EXISTS (
  SELECT 1 FROM PLATFORMS p
  WHERE NOT EXISTS (
    SELECT 1 FROM RUNS_ON ro
    WHERE ro.GameID = g.GameID AND ro.PlatformID = p.PlatformID
  )
);

-- 6.14 Distinct genres that contain fewer games than the average genre
-- (aggregation + subquery).
SELECT gn.GenreName,
       COUNT(c.GameID) AS GameCount
FROM GENRES gn
LEFT JOIN CATEGORIZED c ON c.GenreID = gn.GenreID
GROUP BY gn.GenreID, gn.GenreName
HAVING COUNT(c.GameID) < (
  SELECT AVG(cnt) FROM (
    SELECT COUNT(*) cnt FROM CATEGORIZED GROUP BY GenreID
  ) t
)
ORDER BY GameCount;

-- 6.15 Gross revenue per game with its publisher (joins three tables with
-- ORDER BY, used by the internal finance dashboard).
SELECT g.Title,
       p.CompanyName AS Publisher,
       COUNT(t.OrderID) AS UnitsSold,
       ROUND(SUM(t.SalePrice * (1 - t.DiscountApplied/100)), 2) AS GrossRevenue
FROM GAMES g
JOIN PUBLISHERS p  ON p.PublisherID = g.PublisherID
LEFT JOIN TRANSACTIONS t ON t.GameID = g.GameID
GROUP BY g.GameID, g.Title, p.CompanyName
ORDER BY GrossRevenue DESC;

-- 6.16 Reviews written on the same day a gamer placed an order for that
-- game (JOIN + date comparison - sanity check for purchase-based reviews).
SELECT u.Username,
       g.Title,
       r.StarRating,
       r.LastUpdated,
       o.OrderDate
FROM REVIEWS r
JOIN USERS   u ON u.UserID = r.UserID
JOIN GAMES   g ON g.GameID = r.GameID
JOIN ORDERS  o ON o.UserID = r.UserID
JOIN TRANSACTIONS t ON t.OrderID = o.OrderID AND t.GameID = r.GameID
WHERE DATE(r.LastUpdated) = DATE(o.OrderDate);

-- 6.17 Count of distinct languages supported per game (multi-valued attr).
SELECT g.Title,
       COUNT(sl.Language) AS LanguageCount
FROM GAMES g
LEFT JOIN GAME_SUPPORTED_LANG sl ON sl.GameID = g.GameID
GROUP BY g.GameID, g.Title
ORDER BY LanguageCount DESC, g.Title;

-- 6.18 Recent activity feed: latest 10 reviews + orders combined
-- (UNION ALL across two tables).
(
  SELECT 'REVIEW' AS Kind, r.LastUpdated AS Ts, u.Username, g.Title AS Target
  FROM REVIEWS r
  JOIN USERS u ON u.UserID = r.UserID
  JOIN GAMES g ON g.GameID = r.GameID
)
UNION ALL
(
  SELECT 'ORDER' AS Kind, o.OrderDate AS Ts, u.Username,
         CONCAT('Order #', o.OrderID) AS Target
  FROM ORDERS o
  JOIN USERS u ON u.UserID = o.UserID
)
ORDER BY Ts DESC
LIMIT 10;

-- 6.19 Users who have left a review for a game that was never bought in any
-- order they placed (IN / NOT IN subquery). Flags suspicious activity.
SELECT u.Username, g.Title, r.StarRating
FROM REVIEWS r
JOIN USERS u ON u.UserID = r.UserID
JOIN GAMES g ON g.GameID = r.GameID
WHERE r.GameID NOT IN (
  SELECT t.GameID
  FROM TRANSACTIONS t
  JOIN ORDERS o ON o.OrderID = t.OrderID
  WHERE o.UserID = r.UserID
);

-- 6.20 For each genre, list the best-selling game (correlated subquery +
-- aggregation). Used in the homepage carousel.
SELECT gn.GenreName,
       g.Title,
       (SELECT COUNT(*) FROM TRANSACTIONS t2 WHERE t2.GameID = g.GameID) AS UnitsSold
FROM GENRES gn
JOIN CATEGORIZED c ON c.GenreID = gn.GenreID
JOIN GAMES g       ON g.GameID  = c.GameID
WHERE (SELECT COUNT(*) FROM TRANSACTIONS t2 WHERE t2.GameID = g.GameID) = (
  SELECT MAX(units) FROM (
    SELECT c2.GenreID,
           (SELECT COUNT(*) FROM TRANSACTIONS t3 WHERE t3.GameID = c2.GameID) AS units
    FROM CATEGORIZED c2
  ) x
  WHERE x.GenreID = gn.GenreID
)
ORDER BY gn.GenreName;


-- =============================================================================
-- SECTION 7: UPDATE / DELETE EXAMPLES
-- Illustrates admin moderation actions and routine catalog maintenance.
-- =============================================================================

-- 7.1 A moderator (admin user 15) claims an unmoderated review.
UPDATE REVIEWS
SET AdminID = 15
WHERE ReviewID = 8 AND AdminID IS NULL;

-- 7.2 Seasonal sale: 20% off every Pixelforge game currently $30+.
UPDATE GAMES
SET Price = ROUND(Price * 0.80, 2)
WHERE PublisherID = (SELECT PublisherID FROM PUBLISHERS
                     WHERE CompanyName = 'Pixelforge Studios')
  AND Price >= 30.00;

-- 7.3 Suspend a flagged account.
UPDATE USERS SET AccountStatus = 'SUSPENDED' WHERE UserID = 7;

-- 7.4 Delete a withdrawn DLC (cascade-safe via PK).
DELETE FROM DLCS WHERE GameID = 1 AND DLC_Num = 2;

-- 7.5 Recompute TotalPlaytime (example of batch update from aggregated data;
-- here we just add 5 hours across all active gamers as a reward).
UPDATE GAMERS ga
JOIN USERS u ON u.UserID = ga.UserID
SET ga.TotalPlaytime = ga.TotalPlaytime + 5
WHERE u.AccountStatus = 'ACTIVE';

-- Reverts optional: rerun the full script to restore pristine sample data.
-- =============================================================================
-- END OF FILE
-- =============================================================================
