"""Expose the selected "active" marketplace user to every template.

Because this project is course-focused (not production auth), we simulate
the currently-logged-in user via a session key `active_user_id`. This lets
us demonstrate role-based views (Gamer / Developer / Admin dashboards)
without the weight of Django's full auth system on top of our custom User
model.
"""
from .models import User


def active_user(request):
    user = None
    uid = request.session.get("active_user_id")
    if uid:
        try:
            user = User.objects.select_related(
                "gamer", "developer__publisher", "administrator",
            ).get(pk=uid)
        except User.DoesNotExist:
            user = None
    return {"active_user": user, "active_role": user.role if user else None}
