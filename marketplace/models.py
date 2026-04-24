"""
Relational models for GameTech Marketplace.

Each model maps 1:1 to the MySQL tables defined in `sql/gametech_marketplace.sql`.
db_table and db_column are set explicitly so the schema matches the EER/relational
design regardless of Django's naming defaults.

Specialization pattern:
    Gamer / Developer / Administrator share their PK with USERS via a
    primary-key OneToOneField (UserID). This is the standard relational
    realization of disjoint total specialization.

Weak entities (DLC, Transaction):
    Django does not support native composite primary keys, so a small
    surrogate auto-ID is added at the ORM layer while uniqueness of the
    composite key (GameID, DLC_Num) / (OrderID, Transaction_Num) is
    enforced via `unique_together`. The standalone SQL file uses the
    true composite primary key as required by the EER.
"""
from django.db import models


# ---------------------------------------------------------------------------
# USER superclass and specializations
# ---------------------------------------------------------------------------
class User(models.Model):
    STATUS_CHOICES = [
        ("ACTIVE", "Active"),
        ("SUSPENDED", "Suspended"),
        ("BANNED", "Banned"),
        ("DELETED", "Deleted"),
    ]

    user_id = models.AutoField(primary_key=True, db_column="UserID")
    username = models.CharField(max_length=50, unique=True, db_column="Username")
    email = models.EmailField(max_length=120, unique=True, db_column="Email")
    password = models.CharField(max_length=128, db_column="Password")
    registration_date = models.DateField(db_column="RegistrationDate")
    account_status = models.CharField(
        max_length=10, choices=STATUS_CHOICES, default="ACTIVE",
        db_column="AccountStatus",
    )

    class Meta:
        db_table = "USERS"
        ordering = ["username"]

    def __str__(self):
        return self.username

    @property
    def role(self):
        """Resolve which specialization this user is — used by dashboards."""
        if hasattr(self, "gamer"):
            return "GAMER"
        if hasattr(self, "developer"):
            return "DEVELOPER"
        if hasattr(self, "administrator"):
            return "ADMIN"
        return "UNKNOWN"


class Gamer(models.Model):
    user = models.OneToOneField(
        User, on_delete=models.CASCADE, primary_key=True, db_column="UserID",
        related_name="gamer",
    )
    bio = models.TextField(null=True, blank=True, db_column="Bio")
    level = models.IntegerField(default=1, db_column="Level")
    total_playtime = models.IntegerField(default=0, db_column="TotalPlaytime")

    achievements = models.ManyToManyField(
        "Achievement", through="Unlock", related_name="unlocked_by",
    )

    class Meta:
        db_table = "GAMERS"

    def __str__(self):
        return f"Gamer<{self.user.username}>"


class Publisher(models.Model):
    publisher_id = models.AutoField(primary_key=True, db_column="PublisherID")
    company_name = models.CharField(max_length=120, unique=True, db_column="CompanyName")
    headquarters = models.CharField(max_length=120, db_column="Headquarters")
    founding_year = models.SmallIntegerField(db_column="FoundingYear")

    class Meta:
        db_table = "PUBLISHERS"
        ordering = ["company_name"]

    def __str__(self):
        return self.company_name


class Developer(models.Model):
    user = models.OneToOneField(
        User, on_delete=models.CASCADE, primary_key=True, db_column="UserID",
        related_name="developer",
    )
    studio_name = models.CharField(max_length=120, db_column="StudioName")
    website_url = models.CharField(
        max_length=200, null=True, blank=True, db_column="WebsiteURL",
    )
    dev_tax_id = models.CharField(max_length=40, unique=True, db_column="DevTaxID")
    publisher = models.ForeignKey(
        Publisher, on_delete=models.RESTRICT, db_column="PublisherID",
        related_name="developers",
    )

    class Meta:
        db_table = "DEVELOPERS"

    def __str__(self):
        return f"Dev<{self.studio_name}>"


class Administrator(models.Model):
    LEVEL_CHOICES = [("MODERATOR", "Moderator"), ("SUPERADMIN", "Super Admin")]

    user = models.OneToOneField(
        User, on_delete=models.CASCADE, primary_key=True, db_column="UserID",
        related_name="administrator",
    )
    admin_level = models.CharField(
        max_length=12, choices=LEVEL_CHOICES, default="MODERATOR",
        db_column="AdminLevel",
    )
    employee_id = models.CharField(max_length=30, unique=True, db_column="EmployeeID")
    last_action_timestamp = models.DateTimeField(
        null=True, blank=True, db_column="LastActionTimestamp",
    )

    class Meta:
        db_table = "ADMINISTRATORS"

    def __str__(self):
        return f"Admin<{self.user.username}>"


# ---------------------------------------------------------------------------
# CATALOG: Games, DLC, Genre, Platform, Achievement
# ---------------------------------------------------------------------------
class Game(models.Model):
    AGE_CHOICES = [
        ("E", "Everyone"),
        ("E10", "Everyone 10+"),
        ("T", "Teen"),
        ("M", "Mature"),
        ("AO", "Adults Only"),
    ]

    game_id = models.AutoField(primary_key=True, db_column="GameID")
    title = models.CharField(max_length=150, db_column="Title")
    price = models.DecimalField(max_digits=6, decimal_places=2, db_column="Price")
    release_date = models.DateField(db_column="ReleaseDate")
    age_rating = models.CharField(
        max_length=3, choices=AGE_CHOICES, default="E", db_column="AgeRating",
    )
    publisher = models.ForeignKey(
        Publisher, on_delete=models.RESTRICT, db_column="PublisherID",
        related_name="games",
    )

    developers = models.ManyToManyField(
        Developer, through="DevelopedBy", related_name="games",
    )
    genres = models.ManyToManyField(
        "Genre", through="Categorized", related_name="games",
    )
    platforms = models.ManyToManyField(
        "Platform", through="RunsOn", related_name="games",
    )

    class Meta:
        db_table = "GAMES"
        ordering = ["title"]

    def __str__(self):
        return self.title

    @property
    def total_dlcs(self):
        """Derived attribute from the EER (TotalDLCs)."""
        return self.dlcs.count()

    def supported_languages(self):
        return list(self.languages.values_list("language", flat=True))

    def average_rating(self):
        agg = self.reviews.aggregate(avg=models.Avg("star_rating"))
        return round(agg["avg"], 2) if agg["avg"] is not None else None


class DLC(models.Model):
    # Surrogate key at ORM level; composite uniqueness enforced below
    # (true composite PK in SQL deliverable).
    id = models.AutoField(primary_key=True)
    game = models.ForeignKey(
        Game, on_delete=models.CASCADE, db_column="GameID",
        related_name="dlcs",
    )
    dlc_num = models.IntegerField(db_column="DLC_Num")
    title = models.CharField(max_length=150, db_column="Title")
    price = models.DecimalField(max_digits=6, decimal_places=2, db_column="Price")
    content_size = models.IntegerField(db_column="ContentSize")   # MB

    class Meta:
        db_table = "DLCS"
        unique_together = [("game", "dlc_num")]
        ordering = ["game_id", "dlc_num"]

    def __str__(self):
        return f"{self.title} (DLC #{self.dlc_num})"


class GameSupportedLanguage(models.Model):
    """Relational realization of the multi-valued SupportedLanguages attribute."""
    id = models.AutoField(primary_key=True)
    game = models.ForeignKey(
        Game, on_delete=models.CASCADE, db_column="GameID",
        related_name="languages",
    )
    language = models.CharField(max_length=40, db_column="Language")

    class Meta:
        db_table = "GAME_SUPPORTED_LANG"
        unique_together = [("game", "language")]

    def __str__(self):
        return f"{self.game.title}: {self.language}"


class DevelopedBy(models.Model):
    """M:N between GAMES and DEVELOPERS."""
    id = models.AutoField(primary_key=True)
    game = models.ForeignKey(Game, on_delete=models.CASCADE, db_column="GameID")
    developer = models.ForeignKey(
        Developer, on_delete=models.CASCADE, db_column="UserID",
    )

    class Meta:
        db_table = "DEVELOPED_BY"
        unique_together = [("game", "developer")]


class Genre(models.Model):
    genre_id = models.AutoField(primary_key=True, db_column="GenreID")
    genre_name = models.CharField(max_length=40, unique=True, db_column="GenreName")

    class Meta:
        db_table = "GENRES"
        ordering = ["genre_name"]

    def __str__(self):
        return self.genre_name


class Categorized(models.Model):
    id = models.AutoField(primary_key=True)
    game = models.ForeignKey(Game, on_delete=models.CASCADE, db_column="GameID")
    genre = models.ForeignKey(Genre, on_delete=models.CASCADE, db_column="GenreID")

    class Meta:
        db_table = "CATEGORIZED"
        unique_together = [("game", "genre")]


class Platform(models.Model):
    """Composite attribute MinSystemReq flattened into four columns."""
    platform_id = models.AutoField(primary_key=True, db_column="PlatformID")
    platform_name = models.CharField(max_length=60, unique=True, db_column="PlatformName")
    min_os = models.CharField(max_length=60, null=True, blank=True, db_column="MinOS")
    min_cpu = models.CharField(max_length=80, null=True, blank=True, db_column="MinCPU")
    min_gpu = models.CharField(max_length=80, null=True, blank=True, db_column="MinGPU")
    min_ram = models.IntegerField(null=True, blank=True, db_column="MinRAM")

    class Meta:
        db_table = "PLATFORMS"
        ordering = ["platform_name"]

    def __str__(self):
        return self.platform_name


class RunsOn(models.Model):
    id = models.AutoField(primary_key=True)
    game = models.ForeignKey(Game, on_delete=models.CASCADE, db_column="GameID")
    platform = models.ForeignKey(
        Platform, on_delete=models.CASCADE, db_column="PlatformID",
    )

    class Meta:
        db_table = "RUNS_ON"
        unique_together = [("game", "platform")]


class Achievement(models.Model):
    achievement_id = models.AutoField(primary_key=True, db_column="AchievementID")
    name = models.CharField(max_length=100, db_column="Name")
    description = models.CharField(
        max_length=255, null=True, blank=True, db_column="Description",
    )
    point_value = models.IntegerField(db_column="PointValue")
    game = models.ForeignKey(
        Game, on_delete=models.CASCADE, db_column="GameID",
        related_name="achievements",
    )

    class Meta:
        db_table = "ACHIEVEMENTS"
        ordering = ["game_id", "name"]

    def __str__(self):
        return self.name


class Unlock(models.Model):
    """M:N between GAMERS and ACHIEVEMENTS with UnlockTimestamp attribute."""
    id = models.AutoField(primary_key=True)
    gamer = models.ForeignKey(Gamer, on_delete=models.CASCADE, db_column="UserID")
    achievement = models.ForeignKey(
        Achievement, on_delete=models.CASCADE, db_column="AchievementID",
    )
    unlock_timestamp = models.DateTimeField(db_column="UnlockTimestamp")

    class Meta:
        db_table = "UNLOCKS"
        unique_together = [("gamer", "achievement")]
        ordering = ["-unlock_timestamp"]


# ---------------------------------------------------------------------------
# REVIEWS
# ---------------------------------------------------------------------------
class Review(models.Model):
    review_id = models.AutoField(primary_key=True, db_column="ReviewID")
    comment_text = models.TextField(null=True, blank=True, db_column="CommentText")
    star_rating = models.PositiveSmallIntegerField(db_column="StarRating")
    last_updated = models.DateTimeField(auto_now=True, db_column="LastUpdated")
    gamer = models.ForeignKey(
        Gamer, on_delete=models.CASCADE, db_column="UserID",
        related_name="reviews",
    )
    game = models.ForeignKey(
        Game, on_delete=models.CASCADE, db_column="GameID",
        related_name="reviews",
    )
    moderator = models.ForeignKey(
        Administrator, on_delete=models.SET_NULL, null=True, blank=True,
        db_column="AdminID", related_name="moderated_reviews",
    )

    class Meta:
        db_table = "REVIEWS"
        ordering = ["-last_updated"]

    def __str__(self):
        return f"Review #{self.review_id} ({self.star_rating}★)"


# ---------------------------------------------------------------------------
# ORDERS & TRANSACTIONS
# ---------------------------------------------------------------------------
class Order(models.Model):
    PAYMENT_CHOICES = [
        ("CARD", "Card"), ("PAYPAL", "PayPal"),
        ("WALLET", "Wallet"), ("CRYPTO", "Crypto"),
    ]

    order_id = models.AutoField(primary_key=True, db_column="OrderID")
    order_date = models.DateTimeField(db_column="OrderDate")
    total_amount = models.DecimalField(
        max_digits=8, decimal_places=2, db_column="TotalAmount",
    )
    payment_method = models.CharField(
        max_length=8, choices=PAYMENT_CHOICES, db_column="PaymentMethod",
    )
    gamer = models.ForeignKey(
        Gamer, on_delete=models.CASCADE, db_column="UserID",
        related_name="orders",
    )

    class Meta:
        db_table = "ORDERS"
        ordering = ["-order_date"]

    def __str__(self):
        return f"Order #{self.order_id}"


class Transaction(models.Model):
    id = models.AutoField(primary_key=True)
    order = models.ForeignKey(
        Order, on_delete=models.CASCADE, db_column="OrderID",
        related_name="transactions",
    )
    transaction_num = models.IntegerField(db_column="Transaction_Num")
    sale_price = models.DecimalField(
        max_digits=6, decimal_places=2, db_column="SalePrice",
    )
    discount_applied = models.DecimalField(
        max_digits=5, decimal_places=2, default=0, db_column="DiscountApplied",
    )
    game = models.ForeignKey(
        Game, on_delete=models.RESTRICT, db_column="GameID",
        related_name="transactions",
    )

    class Meta:
        db_table = "TRANSACTIONS"
        unique_together = [("order", "transaction_num")]
        ordering = ["order_id", "transaction_num"]

    def effective_price(self):
        return float(self.sale_price) * (1 - float(self.discount_applied) / 100.0)
