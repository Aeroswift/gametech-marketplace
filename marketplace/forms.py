from django import forms
from .models import Review, Order, Game, Transaction


class ReviewForm(forms.ModelForm):
    class Meta:
        model = Review
        fields = ["star_rating", "comment_text"]
        widgets = {
            "star_rating": forms.NumberInput(
                attrs={"min": 1, "max": 5, "step": 1, "class": "input"},
            ),
            "comment_text": forms.Textarea(
                attrs={"rows": 4, "class": "input",
                       "placeholder": "What did you think of the game?"},
            ),
        }


class CheckoutForm(forms.Form):
    """Simple cart checkout. Pick one or more games + a payment method."""
    games = forms.ModelMultipleChoiceField(
        queryset=Game.objects.all(),
        widget=forms.CheckboxSelectMultiple,
    )
    payment_method = forms.ChoiceField(choices=Order.PAYMENT_CHOICES)

    def clean_games(self):
        games = self.cleaned_data["games"]
        if not games:
            raise forms.ValidationError("Select at least one game.")
        return games


class GameSearchForm(forms.Form):
    q = forms.CharField(
        required=False,
        widget=forms.TextInput(attrs={"class": "input",
                                      "placeholder": "Search title..."}),
    )
    genre = forms.ChoiceField(required=False, choices=[])
    platform = forms.ChoiceField(required=False, choices=[])
    max_price = forms.DecimalField(required=False, min_value=0,
                                   widget=forms.NumberInput(
                                       attrs={"class": "input",
                                              "placeholder": "Max $"}))

    def __init__(self, *args, genres=None, platforms=None, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields["genre"].choices = [("", "All genres")] + [
            (str(g.pk), g.genre_name) for g in (genres or [])
        ]
        self.fields["platform"].choices = [("", "All platforms")] + [
            (str(p.pk), p.platform_name) for p in (platforms or [])
        ]
