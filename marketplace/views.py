"""HTTP views for the GameTech Marketplace demo app.

These views deliberately lean on Django's ORM and raw-ish aggregation
helpers to mirror the SQL shown in `sql/gametech_marketplace.sql`.
Complex reports are listed on /reports and mirror the rubric-aligned
queries in Section 6 of the SQL file.
"""
from decimal import Decimal
from django.contrib import messages
from django.db import transaction as db_transaction
from django.db.models import (
    Avg, Count, Max, Q, Sum, F, ExpressionWrapper, DecimalField,
)
from django.http import HttpResponseForbidden
from django.shortcuts import get_object_or_404, redirect, render
from django.urls import reverse
from django.utils import timezone

from . import models
from .forms import CheckoutForm, GameSearchForm, ReviewForm


# ---------------------------------------------------------------------------
# Simulated "login" for course demo
# ---------------------------------------------------------------------------
def switch_user(request):
    """Pick which GameTech user the session will act as."""
    if request.method == "POST":
        uid = request.POST.get("user_id")
        if uid:
            request.session["active_user_id"] = int(uid)
            messages.success(request, "Switched active user.")
            return redirect("marketplace:home")
    # Sort by role then username so {% regroup %} can bucket them in the
    # template. `role` is a Python property (not a DB column) so we sort
    # in Python rather than at the ORM level.
    role_order = {"ADMIN": 0, "DEVELOPER": 1, "GAMER": 2}
    users = sorted(
        models.User.objects.all(),
        key=lambda u: (role_order.get(u.role, 99), u.username),
    )
    return render(request, "switch_user.html", {"users": users})


def _require_role(request, role):
    user = None
    uid = request.session.get("active_user_id")
    if uid:
        user = models.User.objects.filter(pk=uid).first()
    if not user or user.role != role:
        return None
    return user


# ---------------------------------------------------------------------------
# HOME + BROWSE
# ---------------------------------------------------------------------------
def home(request):
    top_games = (
        models.Game.objects.annotate(
            avg_rating=Avg("reviews__star_rating"),
            review_count=Count("reviews", distinct=True),
        )
        .filter(review_count__gte=2)
        .order_by("-avg_rating", "-review_count")[:6]
    )
    new_releases = (
        models.Game.objects.order_by("-release_date")[:6]
    )
    stats = {
        "games":      models.Game.objects.count(),
        "publishers": models.Publisher.objects.count(),
        "gamers":     models.Gamer.objects.count(),
        "orders":     models.Order.objects.count(),
    }
    return render(request, "home.html", {
        "top_games": top_games,
        "new_releases": new_releases,
        "stats": stats,
    })


def game_list(request):
    genres = models.Genre.objects.all()
    platforms = models.Platform.objects.all()
    form = GameSearchForm(request.GET or None, genres=genres, platforms=platforms)

    qs = models.Game.objects.select_related("publisher").annotate(
        avg_rating=Avg("reviews__star_rating"),
        review_count=Count("reviews", distinct=True),
        dlc_count=Count("dlcs", distinct=True),
    )

    if form.is_valid():
        q = form.cleaned_data.get("q")
        if q:
            qs = qs.filter(title__icontains=q)
        g = form.cleaned_data.get("genre")
        if g:
            qs = qs.filter(genres__pk=g)
        p = form.cleaned_data.get("platform")
        if p:
            qs = qs.filter(platforms__pk=p)
        mp = form.cleaned_data.get("max_price")
        if mp is not None:
            qs = qs.filter(price__lte=mp)

    qs = qs.distinct().order_by("title")
    return render(request, "games/list.html", {"games": qs, "form": form})


def game_detail(request, pk):
    game = get_object_or_404(
        models.Game.objects.select_related("publisher"),
        pk=pk,
    )
    reviews = game.reviews.select_related("gamer__user", "moderator__user")
    developers = models.Developer.objects.filter(
        developedby__game=game,
    ).select_related("user", "publisher").distinct()
    dlcs = game.dlcs.all()
    languages = game.supported_languages()
    platforms = game.platforms.all()
    achievements = game.achievements.all()
    agg = reviews.aggregate(avg=Avg("star_rating"), c=Count("review_id"))

    return render(request, "games/detail.html", {
        "game": game,
        "reviews": reviews,
        "developers": developers,
        "dlcs": dlcs,
        "languages": languages,
        "platforms": platforms,
        "achievements": achievements,
        "avg_rating": round(agg["avg"], 2) if agg["avg"] is not None else None,
        "review_count": agg["c"],
    })


def write_review(request, pk):
    """Gamers-only form to write a review for a game."""
    user = _require_role(request, "GAMER")
    if not user:
        return HttpResponseForbidden("Sign in as a Gamer to leave a review.")
    game = get_object_or_404(models.Game, pk=pk)

    if request.method == "POST":
        form = ReviewForm(request.POST)
        if form.is_valid():
            rev = form.save(commit=False)
            rev.gamer = user.gamer
            rev.game = game
            rev.save()
            messages.success(request, "Thanks for your review!")
            return redirect("marketplace:game_detail", pk=pk)
    else:
        form = ReviewForm()
    return render(request, "reviews/write.html", {"form": form, "game": game})


# ---------------------------------------------------------------------------
# ORDERS / CHECKOUT
# ---------------------------------------------------------------------------
def order_list(request):
    qs = models.Order.objects.select_related("gamer__user").all()
    user = None
    uid = request.session.get("active_user_id")
    if uid:
        user = models.User.objects.filter(pk=uid).first()
    if user and user.role == "GAMER":
        qs = qs.filter(gamer=user.gamer)
    return render(request, "orders/list.html", {"orders": qs})


def order_detail(request, pk):
    order = get_object_or_404(
        models.Order.objects.select_related("gamer__user"), pk=pk,
    )
    txns = order.transactions.select_related("game__publisher")
    return render(request, "orders/detail.html", {"order": order, "txns": txns})


def checkout(request):
    user = _require_role(request, "GAMER")
    if not user:
        return HttpResponseForbidden("Sign in as a Gamer to check out.")

    if request.method == "POST":
        form = CheckoutForm(request.POST)
        if form.is_valid():
            games = form.cleaned_data["games"]
            pm = form.cleaned_data["payment_method"]
            with db_transaction.atomic():
                total = sum(g.price for g in games)
                order = models.Order.objects.create(
                    order_date=timezone.now(),
                    total_amount=total,
                    payment_method=pm,
                    gamer=user.gamer,
                )
                for i, g in enumerate(games, start=1):
                    models.Transaction.objects.create(
                        order=order,
                        transaction_num=i,
                        sale_price=g.price,
                        discount_applied=Decimal("0.00"),
                        game=g,
                    )
            messages.success(request, f"Order #{order.order_id} placed.")
            return redirect("marketplace:order_detail", pk=order.pk)
    else:
        # Pre-select the game if the user came from a "Buy now" link
        # (e.g. /checkout/?game=3). Falls back to an empty form otherwise.
        initial = {}
        game_id = request.GET.get("game")
        if game_id and game_id.isdigit():
            if models.Game.objects.filter(pk=int(game_id)).exists():
                initial["games"] = [int(game_id)]
        form = CheckoutForm(initial=initial)
    return render(request, "orders/checkout.html", {"form": form})


# ---------------------------------------------------------------------------
# REVIEW CENTER
# ---------------------------------------------------------------------------
def review_list(request):
    qs = (models.Review.objects
          .select_related("gamer__user", "game", "moderator__user")
          .order_by("-last_updated"))
    return render(request, "reviews/list.html", {"reviews": qs})


def moderate_review(request, pk):
    user = _require_role(request, "ADMIN")
    if not user:
        return HttpResponseForbidden("Admin only.")
    review = get_object_or_404(models.Review, pk=pk)
    review.moderator = user.administrator
    user.administrator.last_action_timestamp = timezone.now()
    user.administrator.save()
    review.save()
    messages.success(request, f"Review #{pk} claimed.")
    return redirect("marketplace:admin_dashboard")


# ---------------------------------------------------------------------------
# ROLE DASHBOARDS
# ---------------------------------------------------------------------------
def gamer_dashboard(request):
    user = _require_role(request, "GAMER")
    if not user:
        return HttpResponseForbidden("Sign in as a Gamer.")
    orders = user.gamer.orders.all()[:10]
    reviews = user.gamer.reviews.select_related("game")[:10]
    unlocks = (models.Unlock.objects
               .filter(gamer=user.gamer)
               .select_related("achievement__game"))
    lifetime_spend = user.gamer.orders.aggregate(s=Sum("total_amount"))["s"] or 0
    return render(request, "users/gamer_profile.html", {
        "profile": user.gamer,
        "orders": orders,
        "reviews": reviews,
        "unlocks": unlocks,
        "lifetime_spend": lifetime_spend,
    })


def developer_dashboard(request):
    user = _require_role(request, "DEVELOPER")
    if not user:
        return HttpResponseForbidden("Sign in as a Developer.")
    dev = user.developer
    games = (models.Game.objects
             .filter(developers=dev)
             .annotate(
                 avg_rating=Avg("reviews__star_rating"),
                 review_count=Count("reviews", distinct=True),
                 dlc_count=Count("dlcs", distinct=True),
             ).distinct())
    # Gross revenue per game for this developer's catalog
    revenue_expr = ExpressionWrapper(
        F("sale_price") * (Decimal("1") - F("discount_applied") / Decimal("100")),
        output_field=DecimalField(max_digits=10, decimal_places=2),
    )
    revenue = (models.Transaction.objects
               .filter(game__developers=dev)
               .values("game__title")
               .annotate(gross=Sum(revenue_expr))
               .order_by("-gross"))
    return render(request, "users/developer_profile.html", {
        "dev": dev, "games": games, "revenue": revenue,
    })


def admin_dashboard(request):
    user = _require_role(request, "ADMIN")
    if not user:
        return HttpResponseForbidden("Admin only.")
    unmoderated = (models.Review.objects
                   .filter(moderator__isnull=True)
                   .select_related("gamer__user", "game"))
    user_activity = (models.User.objects
                     .annotate(
                         order_count=Count("gamer__orders", distinct=True),
                         review_count=Count("gamer__reviews", distinct=True),
                     ).order_by("username"))
    return render(request, "admin_pages/dashboard.html", {
        "unmoderated": unmoderated,
        "user_activity": user_activity,
    })


# ---------------------------------------------------------------------------
# REPORTS (mirrors the complex-DML section of the SQL file)
# ---------------------------------------------------------------------------
def reports(request):
    top_rated = (models.Game.objects
                 .annotate(
                     avg_rating=Avg("reviews__star_rating"),
                     review_count=Count("reviews", distinct=True),
                 ).filter(review_count__gte=2)
                 .order_by("-avg_rating", "-review_count")[:5])

    # Revenue has to be computed by traversing Publisher -> Game -> Transaction,
    # so F() paths must reach the Transaction fields through `games__transactions`.
    publisher_revenue_expr = ExpressionWrapper(
        F("games__transactions__sale_price")
        * (Decimal("1") - F("games__transactions__discount_applied") / Decimal("100")),
        output_field=DecimalField(max_digits=12, decimal_places=2),
    )
    revenue_by_publisher = (models.Publisher.objects
        .annotate(
            title_count=Count("games", distinct=True),
            units_sold=Count("games__transactions"),
            gross_revenue=Sum(publisher_revenue_expr),
        ).order_by(F("gross_revenue").desc(nulls_last=True)))

    top_spenders = (models.User.objects
        .filter(gamer__isnull=False)
        .annotate(
            order_count=Count("gamer__orders", distinct=True),
            lifetime_spend=Sum("gamer__orders__total_amount"),
        ).exclude(lifetime_spend=None)
        .order_by("-lifetime_spend")[:10])

    unreviewed = models.Game.objects.filter(reviews__isnull=True)

    top_achievements = (models.Achievement.objects
        .annotate(times_unlocked=Count("unlocked_by"))
        .order_by("-times_unlocked", "name")[:5])

    return render(request, "reports.html", {
        "top_rated": top_rated,
        "revenue_by_publisher": revenue_by_publisher,
        "top_spenders": top_spenders,
        "unreviewed": unreviewed,
        "top_achievements": top_achievements,
    })
