from django.urls import path
from . import views

app_name = "marketplace"

urlpatterns = [
    path("",                         views.home,              name="home"),
    path("games/",                   views.game_list,         name="game_list"),
    path("games/<int:pk>/",          views.game_detail,       name="game_detail"),
    path("games/<int:pk>/review/",   views.write_review,      name="write_review"),
    path("orders/",                  views.order_list,        name="order_list"),
    path("orders/<int:pk>/",         views.order_detail,      name="order_detail"),
    path("checkout/",                views.checkout,          name="checkout"),
    path("reviews/",                 views.review_list,       name="review_list"),

    # "Login as" stand-in for course demo (no real auth required):
    path("switch-user/",             views.switch_user,       name="switch_user"),

    # Role dashboards:
    path("me/gamer/",                views.gamer_dashboard,   name="gamer_dashboard"),
    path("me/developer/",            views.developer_dashboard, name="developer_dashboard"),
    path("me/admin/",                views.admin_dashboard,   name="admin_dashboard"),
    path("reviews/<int:pk>/moderate/", views.moderate_review, name="moderate_review"),

    path("reports/",                 views.reports,           name="reports"),
]
