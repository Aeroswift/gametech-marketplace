"""
Populate the GameTech Marketplace database with realistic sample data.

Running this command gives a freshly migrated database the same data set
that appears in `sql/gametech_marketplace.sql`. Safe to run more than
once: it wipes the marketplace tables before inserting.

    python manage.py seed_data
"""
from datetime import date, datetime
from decimal import Decimal

from django.core.management.base import BaseCommand
from django.db import transaction

from marketplace import models as m


class Command(BaseCommand):
    help = "Seed the GameTech Marketplace database with sample data."

    @transaction.atomic
    def handle(self, *args, **options):
        self.stdout.write(self.style.NOTICE("Wiping existing data..."))
        # Order matters: children before parents.
        for model in [
            m.Transaction, m.Order, m.Unlock, m.Achievement, m.Review,
            m.RunsOn, m.Categorized, m.DevelopedBy,
            m.GameSupportedLanguage, m.DLC, m.Game,
            m.Administrator, m.Developer, m.Gamer,
            m.Platform, m.Genre, m.Publisher, m.User,
        ]:
            model.objects.all().delete()

        self.stdout.write(self.style.NOTICE("Inserting publishers..."))
        pubs = [
            m.Publisher.objects.create(company_name=c, headquarters=h, founding_year=y)
            for c, h, y in [
                ("Pixelforge Studios",      "Austin, TX",       2008),
                ("Cascade Interactive",     "Seattle, WA",      2012),
                ("Nova Games",              "Montreal, Canada", 2005),
                ("Kurogane Entertainment",  "Kyoto, Japan",     1998),
            ]
        ]

        self.stdout.write(self.style.NOTICE("Inserting users..."))
        user_rows = [
            ("jaredc",    "jared.carson@example.com",   "pbkdf2_hash_01", date(2024, 1, 12), "ACTIVE"),
            ("lilyw",     "lily.wu@example.com",        "pbkdf2_hash_02", date(2024, 2, 3),  "ACTIVE"),
            ("mariot",    "mario.torres@example.com",   "pbkdf2_hash_03", date(2024, 3, 19), "ACTIVE"),
            ("theoa",     "theo.armstrong@example.com", "pbkdf2_hash_04", date(2024, 4, 22), "ACTIVE"),
            ("suniw",     "suni.washington@example.com","pbkdf2_hash_05", date(2024, 5, 30), "SUSPENDED"),
            ("kaivega",   "kai.vega@example.com",       "pbkdf2_hash_06", date(2024, 6, 11), "ACTIVE"),
            ("ivyparker", "ivy.parker@example.com",     "pbkdf2_hash_07", date(2024, 7, 4),  "ACTIVE"),
            ("oliverk",   "oliver.knox@example.com",    "pbkdf2_hash_08", date(2024, 8, 15), "ACTIVE"),
            ("bendev",    "ben.rivera@pixelforge.com",  "pbkdf2_hash_09", date(2023, 2, 2),  "ACTIVE"),
            ("karadev",   "kara.lin@cascade.com",       "pbkdf2_hash_10", date(2023, 3, 3),  "ACTIVE"),
            ("luisdev",   "luis.munoz@novagames.com",   "pbkdf2_hash_11", date(2022, 11, 14),"ACTIVE"),
            ("zoedev",    "zoe.nakamura@kurogane.jp",   "pbkdf2_hash_12", date(2022, 12, 21),"ACTIVE"),
            ("maidev",    "mai.chen@pixelforge.com",    "pbkdf2_hash_13", date(2024, 1, 9),  "ACTIVE"),
            ("adminroot", "alex.stone@gametech.com",    "pbkdf2_hash_14", date(2023, 1, 1),  "ACTIVE"),
            ("modcasey",  "casey.brown@gametech.com",   "pbkdf2_hash_15", date(2023, 6, 18), "ACTIVE"),
        ]
        users = [
            m.User.objects.create(
                username=u, email=e, password=p,
                registration_date=r, account_status=s,
            ) for u, e, p, r, s in user_rows
        ]

        self.stdout.write(self.style.NOTICE("Specializing users..."))
        gamer_specs = [
            (users[0], "Competitive FPS enthusiast and part-time streamer.", 42, 1280),
            (users[1], "Cozy game collector. 100%-completion fan.",          67, 2100),
            (users[2], "Strategy and city-builder nerd.",                     31,  540),
            (users[3], "RPG storyline hunter. Loves long campaigns.",         58, 1760),
            (users[4], "Racing sim fan. Currently taking a break.",           22,  310),
            (users[5], "Indie game explorer. Writes reviews weekly.",         49, 1420),
            (users[6], "Speedrunner-in-training.",                            74, 2550),
            (users[7], "Puzzle/strategy hybrid enjoyer.",                     38,  880),
        ]
        gamers = [m.Gamer.objects.create(user=u, bio=b, level=l, total_playtime=t)
                  for u, b, l, t in gamer_specs]

        dev_specs = [
            (users[8],  "Bronze Hammer Studio", "https://bronzehammer.dev", "TAX-BH-0091", pubs[0]),
            (users[9],  "Halcyon Works",        "https://halcyonworks.io",  "TAX-HW-0132", pubs[1]),
            (users[10], "Nightlamp Labs",       "https://nightlamp.games",  "TAX-NL-0417", pubs[2]),
            (users[11], "Shiro Forge",          "https://shiroforge.jp",    "TAX-SF-0220", pubs[3]),
            (users[12], "Ember Glass",          "https://emberglass.art",   "TAX-EG-0538", pubs[0]),
        ]
        devs = [m.Developer.objects.create(
                    user=u, studio_name=s, website_url=w, dev_tax_id=t, publisher=p)
                for u, s, w, t, p in dev_specs]

        admins = [
            m.Administrator.objects.create(
                user=users[13], admin_level="SUPERADMIN",
                employee_id="EMP-0001",
                last_action_timestamp=datetime(2026, 4, 10, 14, 22)),
            m.Administrator.objects.create(
                user=users[14], admin_level="MODERATOR",
                employee_id="EMP-0014",
                last_action_timestamp=datetime(2026, 4, 18, 9, 5)),
        ]

        self.stdout.write(self.style.NOTICE("Inserting games..."))
        game_rows = [
            ("Aetherbound",         "39.99", date(2023, 5, 10), "T",   pubs[0]),
            ("Neon Drift X",        "29.99", date(2024, 2, 14), "E",   pubs[1]),
            ("Mythic Forge",        "49.99", date(2022, 9, 1),  "T",   pubs[0]),
            ("Shadow Protocol",     "59.99", date(2023, 11, 20),"M",   pubs[2]),
            ("Starlance Odyssey",   "69.99", date(2025, 3, 3),  "T",   pubs[3]),
            ("Tidebreaker",         "24.99", date(2023, 7, 18), "E10", pubs[0]),
            ("Cosmic Cartographer", "19.99", date(2024, 6, 5),  "E",   pubs[1]),
            ("Chrome Kingdom",      "44.99", date(2022, 10, 30),"T",   pubs[2]),
            ("Hollow Reign",        "54.99", date(2023, 8, 22), "M",   pubs[3]),
            ("Echo Lab 2049",       "34.99", date(2024, 4, 9),  "T",   pubs[0]),
            ("Pixel Racers GT",     "14.99", date(2023, 12, 1), "E",   pubs[1]),
            ("Stormwatcher",        "27.99", date(2022, 5, 25), "T",   pubs[2]),
            ("Forest of Verse",     "21.99", date(2024, 9, 12), "E",   pubs[3]),
            ("Orbital Wrath",       "59.99", date(2025, 1, 15), "M",   pubs[0]),
            ("Velvet Chamber",       "9.99", date(2021, 11, 4), "M",   pubs[1]),
        ]
        games = [m.Game.objects.create(
                    title=t, price=Decimal(p), release_date=r,
                    age_rating=a, publisher=pu)
                 for t, p, r, a, pu in game_rows]

        self.stdout.write(self.style.NOTICE("Inserting DLCs..."))
        for gi, n, t, price, size in [
            (0, 1, "Aetherbound: Crystal Expedition",       "9.99", 2048),
            (0, 2, "Aetherbound: Skybound Chapter",        "14.99", 3072),
            (2, 1, "Mythic Forge: Iron Age Pack",          "12.99", 4096),
            (2, 2, "Mythic Forge: Shadow Smithing",         "7.99", 1024),
            (2, 3, "Mythic Forge: Dragon Heart",           "19.99", 5120),
            (3, 1, "Shadow Protocol: Deep Cover",          "14.99", 3584),
            (4, 1, "Starlance Odyssey: Nebula Edge",       "19.99", 6144),
            (4, 2, "Starlance Odyssey: Wayfarer Fleet",    "12.99", 2560),
            (8, 1, "Hollow Reign: Season of Ash",          "11.99", 4608),
            (13,1, "Orbital Wrath: Eclipse Operations",    "16.99", 4096),
        ]:
            m.DLC.objects.create(game=games[gi], dlc_num=n, title=t,
                                 price=Decimal(price), content_size=size)

        self.stdout.write(self.style.NOTICE("Inserting language support..."))
        lang_map = {
            0: ["English","Spanish","French"],
            1: ["English","Japanese"],
            2: ["English","Spanish","German","French"],
            3: ["English","German","Russian"],
            4: ["English","Japanese","Spanish","French","Korean"],
            5: ["English","Portuguese"],
            6: ["English","French"],
            7: ["English","Russian","Polish"],
            8: ["English","Japanese","Chinese"],
            9: ["English","Spanish"],
            10:["English"],
            11:["English","Spanish"],
            12:["English","Japanese"],
            13:["English","French","Spanish"],
            14:["English"],
        }
        for gi, langs in lang_map.items():
            for l in langs:
                m.GameSupportedLanguage.objects.create(game=games[gi], language=l)

        self.stdout.write(self.style.NOTICE("Linking developers → games..."))
        developed_by_map = [
            (0,[0,4]), (1,[1]), (2,[0,4]), (3,[2]),
            (4,[3]),   (5,[0]), (6,[1]),   (7,[2]),
            (8,[3]),   (9,[4]), (10,[1]),  (11,[2]),
            (12,[3]),  (13,[0,4]), (14,[1]),
        ]
        for gi, dev_idxs in developed_by_map:
            for di in dev_idxs:
                m.DevelopedBy.objects.create(game=games[gi], developer=devs[di])

        self.stdout.write(self.style.NOTICE("Inserting genres + categorization..."))
        genre_names = ["Action","Adventure","RPG","Strategy",
                       "Racing","Simulation","Shooter","Puzzle"]
        genres = [m.Genre.objects.create(genre_name=n) for n in genre_names]
        cat_map = [
            (0,[0,2,1]), (1,[4,5]), (2,[2,1]),
            (3,[6,0]),   (4,[2,1,3]), (5,[1,7]),
            (6,[1,5]),   (7,[3,0]), (8,[2,0]),
            (9,[7,3]),   (10,[4]), (11,[3,5]),
            (12,[1,7]),  (13,[6,0,2]), (14,[1]),
        ]
        for gi, gnidxs in cat_map:
            for gni in gnidxs:
                m.Categorized.objects.create(game=games[gi], genre=genres[gni])

        self.stdout.write(self.style.NOTICE("Inserting platforms + runs_on..."))
        plat_rows = [
            ("PC (Windows)",        "Windows 11",     "Intel i5-10400 / Ryzen 5 3600", "GTX 1660 / RX 5600", 16),
            ("PlayStation 5",       "PS5 System SW",  "AMD Zen 2 (8-core)",            "AMD RDNA 2",         16),
            ("Xbox Series X",       "Xbox OS",        "AMD Zen 2 (8-core)",            "AMD RDNA 2",         16),
            ("Nintendo Switch 2",   "Switch 2 OS",    "NVIDIA Tegra T239",             "NVIDIA Ampere",       8),
            ("macOS (Apple Silicon)","macOS 14",      "Apple M1",                      "Apple M1 GPU",        8),
        ]
        plats = [m.Platform.objects.create(platform_name=n, min_os=o,
                                           min_cpu=c, min_gpu=g, min_ram=r)
                 for n, o, c, g, r in plat_rows]
        runs_map = [
            (0,[0,1,2,4]), (1,[0,1,2,3]), (2,[0,1,2,4]),
            (3,[0,1,2]),   (4,[0,1,2,4]), (5,[0,3,4]),
            (6,[0,3,4]),   (7,[0,1,2]),   (8,[0,1,2]),
            (9,[0,4]),     (10,[0,1,2,3]),(11,[0,2]),
            (12,[0,3,4]),  (13,[0,1,2]),  (14,[0,4]),
        ]
        for gi, pis in runs_map:
            for pi in pis:
                m.RunsOn.objects.create(game=games[gi], platform=plats[pi])

        self.stdout.write(self.style.NOTICE("Inserting achievements..."))
        ach_rows = [
            ("First Flight","Complete the prologue of Aetherbound",10,0),
            ("Crystal Collector","Collect 50 crystals in Aetherbound",25,0),
            ("Sky Master","Beat all sky challenges in Aetherbound",50,0),
            ("Gearhead","Win 10 races in Neon Drift X",15,1),
            ("Nitro King","Perform 100 drift combos in Neon Drift X",30,1),
            ("Blade Smith","Forge 25 weapons in Mythic Forge",20,2),
            ("Dragon Slayer","Defeat the Dragon Heart boss",75,2),
            ("Ghost Protocol","Finish Shadow Protocol on Hard difficulty",60,3),
            ("Navigator","Chart 20 star systems in Starlance Odyssey",30,4),
            ("Captain's Log","Complete the Wayfarer Fleet DLC",40,4),
            ("Tide Tamer","Win a Tidebreaker tournament",20,5),
            ("Cartographer","Map 10 planets in Cosmic Cartographer",25,6),
            ("King Maker","Build a kingdom in Chrome Kingdom",35,7),
            ("Silent Reign","Finish Hollow Reign without dying",100,8),
            ("Lab Rat","Solve 30 puzzles in Echo Lab 2049",20,9),
            ("Checkered Flag","Win all Pixel Racers GT tracks",40,10),
            ("Storm Chaser","Track 50 storms in Stormwatcher",15,11),
            ("Poet Laureate","Find all sonnets in Forest of Verse",25,12),
            ("Orbit Breaker","Clear the Orbital Wrath campaign",70,13),
            ("Final Cut","Finish Velvet Chamber",10,14),
        ]
        achs = [m.Achievement.objects.create(
                    name=n, description=d, point_value=pv, game=games[gi])
                for n, d, pv, gi in ach_rows]

        self.stdout.write(self.style.NOTICE("Inserting unlocks..."))
        unlocks = [
            (0,0,  datetime(2024,6,2,20,11)),
            (0,1,  datetime(2024,7,14,22,40)),
            (0,7,  datetime(2024,10,9,23,55)),
            (0,8,  datetime(2025,4,1,21,12)),
            (1,0,  datetime(2024,5,20,19,3)),
            (1,3,  datetime(2024,8,15,18,33)),
            (1,5,  datetime(2024,9,11,20,20)),
            (1,6,  datetime(2024,11,23,21,45)),
            (1,11, datetime(2025,1,9,22,4)),
            (1,19, datetime(2025,2,17,23,10)),
            (2,12, datetime(2024,3,18,17,20)),
            (2,16, datetime(2024,4,22,18,15)),
            (2,14, datetime(2024,10,30,20,30)),
            (3,5,  datetime(2024,7,1,21,18)),
            (3,6,  datetime(2024,8,22,22,47)),
            (3,13, datetime(2024,12,14,23,59)),
            (3,18, datetime(2025,3,10,22,2)),
            (5,3,  datetime(2024,9,3,19,40)),
            (5,15, datetime(2024,12,28,20,15)),
            (5,10, datetime(2025,2,2,18,25)),
            (5,17, datetime(2025,3,7,19,35)),
            (6,0,  datetime(2024,8,4,20,20)),
            (6,1,  datetime(2024,9,19,21,40)),
            (6,2,  datetime(2024,11,8,23,0)),
            (6,9,  datetime(2025,4,14,22,35)),
            (6,13, datetime(2025,2,22,23,44)),
            (7,5,  datetime(2024,12,1,20,5)),
            (7,14, datetime(2025,1,16,19,18)),
            (7,17, datetime(2025,2,27,21,42)),
        ]
        for ggi, ai, ts in unlocks:
            m.Unlock.objects.create(
                gamer=gamers[ggi], achievement=achs[ai], unlock_timestamp=ts)

        self.stdout.write(self.style.NOTICE("Inserting orders + transactions..."))
        # (gamer_idx, order_date, total, payment, [(game_idx, sale, disc)...])
        order_recs = [
            (0, datetime(2024,6,10,15,22),  "69.98","CARD",   [(0,"39.99",0),(5,"24.99",0)]),
            (0, datetime(2024,7,20,12,5),   "39.99","PAYPAL", [(9,"39.99",0)]),
            (0, datetime(2024,9,28,18,47),  "54.99","WALLET", [(3,"54.99","8.33")]),
            (1, datetime(2024,5,15,10,11),  "94.98","CARD",   [(2,"49.99",0),(6,"19.99",0),(1,"24.99","16.67")]),
            (1, datetime(2024,8,1,14,3),    "64.98","CARD",   [(5,"19.99","20.00"),(1,"29.99",0),(7,"14.99","66.68")]),
            (1, datetime(2024,11,2,9,33),   "29.99","WALLET", [(1,"29.99",0)]),
            (1, datetime(2025,1,12,22,8),   "49.99","CARD",   [(8,"49.99","9.09")]),
            (2, datetime(2024,3,17,13,27),  "44.99","PAYPAL", [(7,"44.99",0)]),
            (2, datetime(2024,12,14,19,50), "14.99","CARD",   [(10,"14.99",0)]),
            (3, datetime(2024,7,2,20,15),  "124.97","CARD",   [(4,"69.99",0),(2,"44.99","10.00"),(14,"9.99",0)]),
            (3, datetime(2024,10,19,17,33), "59.99","CRYPTO", [(3,"59.99",0)]),
            (5, datetime(2024,8,30,16,44),  "19.99","WALLET", [(6,"19.99",0)]),
            (5, datetime(2025,2,5,18,12),   "89.98","CARD",   [(13,"54.99","8.33"),(9,"34.99",0)]),
            (6, datetime(2024,9,5,14,22),   "59.98","PAYPAL", [(8,"49.99","9.09"),(12,"9.99","54.57")]),
            (6, datetime(2025,3,22,12,30), "139.97","CARD",   [(4,"69.99",0),(0,"39.99",0),(2,"29.99","40.00")]),
            (7, datetime(2024,11,28,21,4),  "79.98","CARD",   [(3,"59.99",0),(11,"19.99","28.58")]),
        ]
        for gi, dt, total, pm, lines in order_recs:
            o = m.Order.objects.create(
                order_date=dt, total_amount=Decimal(total),
                payment_method=pm, gamer=gamers[gi])
            for idx, (game_idx, sale, disc) in enumerate(lines, start=1):
                m.Transaction.objects.create(
                    order=o, transaction_num=idx,
                    sale_price=Decimal(str(sale)),
                    discount_applied=Decimal(str(disc)),
                    game=games[game_idx],
                )

        self.stdout.write(self.style.NOTICE("Inserting reviews..."))
        review_recs = [
            ("Beautiful art, tight controls. Loved it.",               5, 0, 0, admins[1]),
            ("Boss fights drag but music is incredible.",              4, 0, 9, None),
            ("Story felt rushed but combat is addictive.",             3, 0, 3, admins[1]),
            ("Cozy perfection. 200 hours in.",                         5, 1, 5, None),
            ("Neon Drift X nails arcade racing.",                      5, 1, 1, None),
            ("Mythic Forge DLC is essential.",                         4, 1, 2, admins[1]),
            ("Crashes too often on Switch.",                           2, 1, 7, admins[0]),
            ("Final Cut is a masterpiece.",                            5, 1,14, None),
            ("Chrome Kingdom is deeper than it looks.",                4, 2, 7, None),
            ("Stormwatcher is niche but great.",                       4, 2,11, None),
            ("Echo Lab 2049 puzzles made me feel smart.",              5, 2, 9, None),
            ("Mythic Forge changed how I play RPGs.",                  5, 3, 2, None),
            ("Hollow Reign difficulty spike is brutal.",               3, 3, 8, admins[1]),
            ("Orbital Wrath feels like a sequel worth waiting for.",   5, 3,13, None),
            ("Neon Drift X is fun in bursts.",                         4, 5, 1, None),
            ("Pixel Racers GT is a charming indie.",                   4, 5,10, None),
            ("Tidebreaker surprised me. Lovely chill vibes.",          5, 5, 5, None),
            ("Forest of Verse is a poem.",                             5, 5,12, None),
            ("Aetherbound nails traversal.",                           5, 6, 0, None),
            ("Echo Lab 2049 bugged out on a puzzle. Wasted my time.",  2, 6, 9, admins[1]),
            ("Starlance Odyssey is massive and gorgeous.",             5, 6, 4, None),
            ("Hollow Reign broke my controller. Worth it.",            4, 6, 8, None),
            ("Mythic Forge is still my favorite after all these years.",5,7, 2, None),
            ("Echo Lab 2049 will keep you up past 3AM.",               4, 7, 9, None),
            ("Forest of Verse is short but memorable.",                4, 7,12, None),
            ("Velvet Chamber is bleak. Not for everyone.",             3, 1,14, admins[0]),
        ]
        for text, stars, gi, gameidx, mod in review_recs:
            m.Review.objects.create(
                comment_text=text, star_rating=stars,
                gamer=gamers[gi], game=games[gameidx], moderator=mod,
            )

        self.stdout.write(self.style.SUCCESS(
            "Done. Seeded "
            f"{m.User.objects.count()} users, "
            f"{m.Game.objects.count()} games, "
            f"{m.Order.objects.count()} orders, "
            f"{m.Review.objects.count()} reviews."
        ))
