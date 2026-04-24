from django.contrib import admin
from . import models

# Lightweight Django-admin registration so graders can poke at the data
# through Django's built-in admin if they want to.
for model in [
    models.User, models.Gamer, models.Developer, models.Administrator,
    models.Publisher, models.Game, models.DLC, models.GameSupportedLanguage,
    models.DevelopedBy, models.Genre, models.Categorized, models.Platform,
    models.RunsOn, models.Achievement, models.Unlock, models.Review,
    models.Order, models.Transaction,
]:
    try:
        admin.site.register(model)
    except admin.sites.AlreadyRegistered:
        pass
