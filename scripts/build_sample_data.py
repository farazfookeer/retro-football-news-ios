#!/usr/bin/env python3
"""Builds Manager0001/Resources/SampleData.json: three leagues, six sample clubs, a part-season of
made-up matches (played and upcoming) and about 30 made-up news and gossip items.

Everything here is invented for previews, tests and the "Skip, use sample data" option. Dates are
stored as offsets from the moment the sample is loaded, so the sample always looks current.
"""
import json
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
teams = json.load(open(os.path.join(HERE, "..", "Manager0001", "Resources", "Teams.json"), encoding="utf-8"))
rng = random.Random(2001)

PLAYED_ROUNDS = 15
matches = []


def round_robin(slugs):
    n = len(slugs)
    order = slugs[:]
    rounds = []
    for r in range(n - 1):
        pairs = []
        for i in range(n // 2):
            a, b = order[i], order[n - 1 - i]
            pairs.append((a, b) if (r + i) % 2 == 0 else (b, a))
        rounds.append(pairs)
        order = [order[0]] + [order[-1]] + order[1:-1]
    return rounds + [[(b, a) for a, b in pairs] for pairs in rounds]


def score():
    return rng.choices([0, 1, 2, 3, 4], weights=[26, 34, 24, 11, 5])[0]


for league in ["ENG", "ESP", "ITA"]:
    slugs = [t["slug"] for t in teams if t["leagueCode"] == league]
    rng.shuffle(slugs)
    rounds = round_robin(slugs)
    if league == "ENG":
        # The latest played round has Liverpool at home to Chelsea.
        for i, pairs in enumerate(rounds):
            if ("liverpool", "chelsea") in pairs:
                rounds[i], rounds[PLAYED_ROUNDS - 1] = rounds[PLAYED_ROUNDS - 1], rounds[i]
                break
    for index, pairs in enumerate(rounds):
        number = index + 1
        played = number <= PLAYED_ROUNDS
        # Played rounds are weekly up to four days ago; the rest are weekly from three days ahead.
        offset = -4 - 7 * (PLAYED_ROUNDS - number) if played else 3 + 7 * (number - PLAYED_ROUNDS - 1)
        for slot, (home, away) in enumerate(pairs):
            day = offset + (1 if slot >= 7 else 0)
            time = ["12:30", "15:00", "15:00", "15:00", "17:30", "20:00", "15:00", "14:00", "16:30", "20:00"][slot % 10]
            row = {"c": "LEAGUE", "l": league, "r": "Matchday %d" % number, "s": "league", "d": day, "t": time, "h": home, "a": away}
            if played:
                hg, ag = score(), score()
                if (home, away) == ("liverpool", "chelsea"):
                    hg, ag = 0, 2
                row["hg"], row["ag"] = hg, ag
                row["ht"] = "%d-%d" % (rng.randint(0, hg), rng.randint(0, ag))
            matches.append(row)

# Champions League league phase (36 clubs in the real thing; a small sample here).
ucl = [
    ("League phase MD1", -84, "liverpool", "PSV Eindhoven", 3, 1), ("League phase MD1", -84, "Sporting CP", "real-madrid", 1, 2),
    ("League phase MD1", -83, "inter", "Celtic", 2, 0), ("League phase MD1", -83, "FC Porto", "Benfica", 1, 1),
    ("League phase MD2", -70, "Ajax", "liverpool", 0, 2), ("League phase MD2", -70, "real-madrid", "FC Porto", 2, 2),
    ("League phase MD2", -69, "Benfica", "inter", 1, 1), ("League phase MD2", -69, "Celtic", "PSV Eindhoven", 2, 1),
    ("League phase MD3", -49, "liverpool", "Benfica", 1, 0), ("League phase MD3", -49, "Ajax", "real-madrid", 1, 3),
    ("League phase MD3", -48, "inter", "Sporting CP", 3, 0), ("League phase MD3", -48, "PSV Eindhoven", "FC Porto", 0, 1),
    ("League phase MD4", -35, "Celtic", "liverpool", 1, 1), ("League phase MD4", -35, "real-madrid", "inter", 1, 1),
    ("League phase MD4", -34, "FC Porto", "Ajax", 2, 0), ("League phase MD4", -34, "Sporting CP", "Benfica", 0, 0),
    ("League phase MD5", -14, "liverpool", "Sporting CP", 2, 0), ("League phase MD5", -14, "PSV Eindhoven", "real-madrid", 1, 2),
    ("League phase MD5", -13, "inter", "Ajax", 1, 0), ("League phase MD5", -13, "Benfica", "Celtic", 3, 1),
    ("League phase MD6", 2, "FC Porto", "liverpool", None, None), ("League phase MD6", 2, "real-madrid", "Celtic", None, None),
    ("League phase MD6", 1, "Sporting CP", "inter", None, None),
]
for rnd, day, home, away, hg, ag in ucl:
    row = {"c": "UCL", "r": rnd, "s": "leaguePhase", "d": day, "t": "21:00", "h": home, "a": away}
    if hg is not None:
        row["hg"], row["ag"] = hg, ag
    matches.append(row)

# Cups: a shoot-out, a two-legged tie with extra time, and a few fixtures to come.
matches += [
    {"c": "EFL_CUP", "r": "Round of 16", "s": "knockout", "d": -43, "t": "19:45", "h": "liverpool", "a": "brighton", "hg": 1, "ag": 1, "pen": "6-5"},
    {"c": "EFL_CUP", "r": "Quarter-final", "s": "knockout", "d": 6, "t": "20:00", "h": "arsenal", "a": "liverpool"},
    {"c": "FA_CUP", "r": "Round 3", "s": "knockout", "d": 31, "t": "", "h": "liverpool", "a": "Wrexham"},
    {"c": "COPPA_ITALIA", "r": "Quarter-final", "s": "knockout", "d": -20, "t": "21:00", "h": "juventus", "a": "inter", "hg": 1, "ag": 1, "leg": 1},
    {"c": "COPPA_ITALIA", "r": "Quarter-final", "s": "knockout", "d": -6, "t": "21:00", "h": "inter", "a": "juventus", "hg": 1, "ag": 1, "et": "2-1 aet", "leg": 2, "agg": "3-2"},
    {"c": "COPA_DEL_REY", "r": "Round of 32", "s": "knockout", "d": 9, "t": "21:00", "h": "Cultural Leonesa", "a": "real-madrid"},
]

N = []


def news(title, source, hours, kind, slugs, league, lang="en", summary="", also=None):
    N.append({
        "title": title, "summary": summary, "source": source, "hoursAgo": hours, "language": lang, "kind": kind,
        "teamSlugs": slugs, "leagueCode": league, "alsoReportedBy": also or [],
        "link": "https://example.com/manager0001-sample/%02d" % (len(N) + 1),
    })


L, R, I, A, B, J = ["liverpool"], ["real-madrid"], ["inter"], ["arsenal"], ["barcelona"], ["juventus"]
news("Liverpool beaten 2-0 at home by Chelsea", "BBC Sport", 90, "news", ["liverpool", "chelsea"], "ENG", summary="Two second-half goals end Liverpool's unbeaten home run in the league.", also=["Sky Sports", "The Guardian"])
news("Manager rues 'worst half of the season' after Chelsea defeat", "Sky Sports", 88, "news", L, "ENG", summary="The Liverpool manager says his side were second best after the break.")
news("Liverpool fan view: flat, slow and second to every ball", "BBC Sport", 80, "news", L, "ENG")
news("Porto v Liverpool preview: team news and how to follow", "BBC Sport", 20, "news", L, "ENG", summary="Liverpool travel to Portugal needing a point to stay in the top eight.", also=["The Guardian"])
news("Liverpool without two defenders for trip to Porto", "The Guardian", 16, "news", L, "ENG", summary="Both players stayed on Merseyside for treatment.")
news("Frimpong linked with Juventus switch in January", "Sky Sports", 30, "gossip", ["liverpool", "juventus"], "ENG", summary="The Italian club are said to be monitoring the full-back's situation.", also=["La Gazzetta dello Sport", "Tuttosport"])
news("Juventus weigh up loan approach for Liverpool full-back", "The Guardian", 26, "gossip", ["juventus", "liverpool"], "ENG", summary="Talks have not opened and Liverpool are not looking to sell.")
news("Liverpool eye Bundesliga midfielder as summer target", "Liverpool Echo", 12, "gossip", L, "ENG", summary="Scouts have watched the 21-year-old three times this season.")
news("Liverpool set to open contract talks with academy forward", "The Athletic", 8, "gossip", L, "ENG", also=["Liverpool Echo"])
news("Thursday's gossip: Reds monitoring Serie A defender", "BBC Sport", 5, "gossip", L, "ENG", summary="A round-up of the day's transfer talk from the papers.")
news("Liverpool Women move training base to new site", "Liverpool Echo", 40, "news", L, "ENG")
news("Arsenal go top after late winner at Fulham", "BBC Sport", 92, "news", ["arsenal", "fulham"], "ENG", also=["Sky Sports"])
news("Arsenal target Spanish winger in January bid", "Sky Sports", 22, "gossip", A, "ENG", summary="A bid is being prepared, according to reports in Spain.")
news("Arsenal captain signs new long-term deal", "The Guardian", 50, "news", A, "ENG")
news("El Real Madrid vence con apuros y sigue líder", "Marca", 70, "news", R, "ESP", lang="es", summary="Un gol en el descuento mantiene al equipo en lo más alto de la tabla.", also=["AS"])
news("El Madrid negocia la renovación de su centrocampista", "AS", 28, "gossip", R, "ESP", lang="es", summary="Las negociaciones están avanzadas y el acuerdo podría cerrarse antes de Navidad.", also=["Marca", "Mundo Deportivo"])
news("Real Madrid linked with Premier League centre-back", "The Guardian", 18, "gossip", R, "ESP", summary="The Spanish champions want a defender before the summer.")
news("Real Madrid coach: 'We must be better away from home'", "Marca", 10, "news", R, "ESP")
news("El Barcelona recupera a dos titulares para el fin de semana", "Mundo Deportivo", 14, "news", B, "ESP", lang="es")
news("Barcelona eye free agent goalkeeper", "Marca", 9, "gossip", B, "ESP", summary="The club are interested but must first reduce the wage bill.")
news("Inter, vittoria di misura: decide un gol nel finale", "La Gazzetta dello Sport", 68, "news", I, "ITA", lang="it", summary="I nerazzurri restano in scia alla capolista con il quinto successo di fila.", also=["Corriere dello Sport"])
news("Calciomercato Inter: offerta pronta per l'esterno", "La Gazzetta dello Sport", 24, "gossip", I, "ITA", lang="it", summary="La trattativa potrebbe sbloccarsi nei prossimi giorni.", also=["Tuttosport"])
news("Inter through after extra time in Coppa Italia thriller", "Football Italia", 140, "news", ["inter", "juventus"], "ITA", summary="A goal in the 112th minute settles the quarter-final 3-2 on aggregate.")
news("Inter monitoring Ligue 1 striker, reports say", "The Guardian", 6, "gossip", I, "ITA")
news("Juventus coach under pressure after cup exit", "Football Italia", 130, "news", J, "ITA")
news("Juventus interest in Frimpong 'concrete', says agent source", "Tuttosport", 4, "gossip", ["juventus", "liverpool"], "ITA", summary="The player is open to a move if he is not playing regularly.")
news("Premier League confirms festive fixture changes for television", "BBC Sport", 36, "league", [], "ENG", summary="Six matches move for live broadcast over the holiday period.")
news("Premier League clubs to vote on new spending rules", "The Guardian", 60, "league", [], "ENG")
news("La Liga sets date for winter registration window", "Marca", 44, "league", [], "ESP")
news("Serie A referees' chief explains handball guidance", "La Gazzetta dello Sport", 52, "league", [], "ITA", lang="it")
news("Serie A to trial semi-automated offside from January", "Football Italia", 32, "league", [], "ITA")

out = {
    "note": "Invented sample data for previews, tests and the sample mode. Not real results or real stories.",
    "leagues": ["ENG", "ESP", "ITA"],
    "teams": ["liverpool", "arsenal", "real-madrid", "barcelona", "inter", "juventus"],
    "favourites": ["liverpool", "real-madrid", "inter"],
    "matches": matches,
    "news": N,
}
path = os.path.join(HERE, "..", "Manager0001", "Resources", "SampleData.json")
with open(path, "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    f.write("\n")
print("wrote", len(matches), "matches and", len(N), "news items,", os.path.getsize(path), "bytes")
