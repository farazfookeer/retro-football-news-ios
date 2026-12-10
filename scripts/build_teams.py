#!/usr/bin/env python3
"""Builds Manager0001/Resources/Teams.json from the compact table below.

League membership is the 2026/27 season, checked against the openfootball match files on
2026-12-10. `file` is the club's exact name in those files. Classic names come from Appendix A of
the build brief and still need confirming against an original 2001/02 data file; `unsure` marks the
ones the brief flags. Colours and founding years are best-effort and editable in Settings.

Columns: slug, name, short, code, founded, primary, secondary, aliases, local names, nicknames,
classic short, classic long, flags, match file name, news query, bbc slug, guardian slug, calendar.
Flags: "" = in the classic database, "unsure" = needs checking, "new" = not in the 2001/02 database.
"""
import json
import os

T = []


def add(league, slug, name, short, code, founded, primary, secondary, aliases, local, nick,
        classic, classic_long, flag, file, query=None, bbc=None, guardian=None, calendar=None):
    T.append({
        "slug": slug, "name": name, "shortName": short, "code": code, "founded": founded,
        "leagueCode": league, "primaryHex": primary, "secondaryHex": secondary,
        "aliases": aliases, "localNames": local, "nicknames": nick,
        "classicName": None if flag == "new" else classic,
        "classicLongName": None if flag == "new" else classic_long,
        "classicUnsure": flag == "unsure",
        "matchFileName": file, "inClassicDatabase": flag != "new",
        "newsQuery": query or '"%s"' % short,
        "bbcSlug": bbc, "guardianSlug": guardian, "calendarURL": calendar,
    })


E = "ENG"
add(E, "arsenal", "Arsenal FC", "Arsenal", "ARS", 1886, "EF0107", "FFFFFF", ["Arsenal"], [], ["Gunners"], "Arsenal", "Arsenal", "", "Arsenal FC", '"Arsenal FC"', "arsenal", "arsenal")
add(E, "manchester-city", "Manchester City FC", "Manchester City", "MCI", 1880, "6CABDD", "1C2C5B", ["Manchester City", "Man City", "MCFC"], [], ["City", "Cityzens"], "Man City", "Manchester City", "", "Manchester City FC", None, "manchester-city", "manchestercity")
add(E, "liverpool", "Liverpool FC", "Liverpool", "LIV", 1892, "C8102E", "F6EB61", ["Liverpool FC", "LFC", "Liverpool"], [], ["Reds"], "Liverpool", "Liverpool", "", "Liverpool FC", '"Liverpool FC"', "liverpool", "liverpool")
add(E, "brighton", "Brighton & Hove Albion FC", "Brighton & Hove Albion", "BHA", 1901, "0057B8", "FFFFFF", ["Brighton & Hove Albion", "Brighton and Hove Albion", "Brighton"], [], ["Seagulls"], "Brighton", "Brighton & Hove Albion", "", "Brighton & Hove Albion FC", '"Brighton" football', "brighton-and-hove-albion", None)
add(E, "leeds-united", "Leeds United FC", "Leeds United", "LEE", 1919, "FFFFFF", "1D428A", ["Leeds United", "Leeds", "LUFC"], [], ["Whites"], "Leeds", "Leeds United", "", "Leeds United FC", None, "leeds-united", "leedsunited")
add(E, "brentford", "Brentford FC", "Brentford", "BRE", 1889, "E30613", "FFFFFF", ["Brentford"], [], ["Bees"], "Brentford", "Brentford", "", "Brentford FC", '"Brentford FC"', "brentford", "brentford")
add(E, "chelsea", "Chelsea FC", "Chelsea", "CHE", 1905, "034694", "FFFFFF", ["Chelsea FC", "Chelsea", "CFC"], [], ["Blues"], "Chelsea", "Chelsea", "", "Chelsea FC", '"Chelsea FC"', "chelsea", "chelsea", "https://calendar.google.com/calendar/ical/officialchelseafcfixtures%40gmail.com/public/basic.ics")
add(E, "bournemouth", "AFC Bournemouth", "Bournemouth", "BOU", 1899, "DA291C", "000000", ["AFC Bournemouth", "Bournemouth"], [], ["Cherries"], "Bournemouth", "AFC Bournemouth", "", "AFC Bournemouth", '"AFC Bournemouth"', "afc-bournemouth", "bournemouth")
add(E, "hull-city", "Hull City AFC", "Hull City", "HUL", 1904, "F5A12D", "000000", ["Hull City"], ["Hull"], ["Tigers"], "Hull", "Hull City", "", "Hull City AFC", None, "hull-city", "hullcity")
add(E, "tottenham", "Tottenham Hotspur FC", "Tottenham Hotspur", "TOT", 1882, "132257", "FFFFFF", ["Tottenham Hotspur", "Tottenham", "Spurs", "THFC"], [], ["Lilywhites"], "Tottenham", "Tottenham Hotspur", "", "Tottenham Hotspur FC", '"Tottenham"', "tottenham-hotspur", "tottenham-hotspur")
add(E, "aston-villa", "Aston Villa FC", "Aston Villa", "AVL", 1874, "670E36", "95BFE5", ["Aston Villa", "AVFC"], ["Villa"], ["Villans"], "Aston Villa", "Aston Villa", "", "Aston Villa FC", None, "aston-villa", "aston-villa")
add(E, "newcastle", "Newcastle United FC", "Newcastle United", "NEW", 1892, "241F20", "FFFFFF", ["Newcastle United", "Newcastle", "NUFC"], [], ["Magpies", "Toon"], "Newcastle", "Newcastle United", "", "Newcastle United FC", None, "newcastle-united", "newcastleunited")
add(E, "everton", "Everton FC", "Everton", "EVE", 1878, "003399", "FFFFFF", ["Everton FC", "Everton", "EFC"], [], ["Toffees"], "Everton", "Everton", "", "Everton FC", '"Everton FC"', "everton", "everton")
add(E, "coventry", "Coventry City FC", "Coventry City", "COV", 1883, "59CBE8", "FFFFFF", ["Coventry City", "Coventry", "CCFC"], [], ["Sky Blues"], "Coventry", "Coventry City", "", "Coventry City FC", None, "coventry-city", "coventry")
add(E, "nottingham-forest", "Nottingham Forest FC", "Nottingham Forest", "NFO", 1865, "DD0000", "FFFFFF", ["Nottingham Forest", "Nott'm Forest", "NFFC"], ["Forest"], ["Tricky Trees"], "Nott'm Forest", "Nottingham Forest", "", "Nottingham Forest FC", None, "nottingham-forest", "nottinghamforest")
add(E, "fulham", "Fulham FC", "Fulham", "FUL", 1879, "FFFFFF", "000000", ["Fulham FC", "Fulham", "FFC"], [], ["Cottagers"], "Fulham", "Fulham", "", "Fulham FC", '"Fulham FC"', "fulham", "fulham")
add(E, "ipswich", "Ipswich Town FC", "Ipswich Town", "IPS", 1878, "0044A9", "FFFFFF", ["Ipswich Town", "Ipswich", "ITFC"], [], ["Tractor Boys"], "Ipswich", "Ipswich Town", "", "Ipswich Town FC", None, "ipswich-town", "ipswichtown")
add(E, "sunderland", "Sunderland AFC", "Sunderland", "SUN", 1879, "EB172B", "FFFFFF", ["Sunderland AFC", "Sunderland", "SAFC"], [], ["Black Cats", "Mackems"], "Sunderland", "Sunderland", "", "Sunderland AFC", '"Sunderland AFC"', "sunderland", "sunderland")
add(E, "manchester-united", "Manchester United FC", "Manchester United", "MUN", 1878, "DA291C", "FBE122", ["Manchester United", "Man Utd", "Man United", "MUFC"], [], ["Red Devils", "United"], "Man Utd", "Manchester United", "", "Manchester United FC", None, "manchester-united", "manchester-united", "https://www.manutd.com/en/Manchester_United.ics")
add(E, "crystal-palace", "Crystal Palace FC", "Crystal Palace", "CRY", 1905, "1B458F", "C4122E", ["Crystal Palace", "CPFC"], ["Palace"], ["Eagles"], "Crystal Palace", "Crystal Palace", "", "Crystal Palace FC", None, "crystal-palace", "crystalpalace")

S = "ESP"
add(S, "barcelona", "FC Barcelona", "Barcelona", "BAR", 1899, "A50044", "004D98", ["FC Barcelona", "Barcelona", "Barça", "Barca"], [], ["Blaugrana", "Culés"], "Barcelona", "FC Barcelona", "", "FC Barcelona", '"FC Barcelona"', None, "barcelona")
add(S, "real-madrid", "Real Madrid CF", "Real Madrid", "RMA", 1902, "FFFFFF", "FEBE10", ["Real Madrid"], ["Madrid"], ["Los Blancos", "Merengues"], "Real Madrid", "Real Madrid", "", "Real Madrid CF", None, None, "realmadrid")
add(S, "atletico-madrid", "Club Atlético de Madrid", "Atlético Madrid", "ATM", 1903, "CB3524", "272E61", ["Atlético Madrid", "Atlético de Madrid", "Atleti"], ["Atlético"], ["Colchoneros", "Rojiblancos"], "Atlético Madrid", "Club Atlético de Madrid", "", "Club Atlético de Madrid", '"Atlético de Madrid"', None, "atleticomadrid")
add(S, "real-betis", "Real Betis Balompié", "Real Betis", "BET", 1907, "0BB363", "FFFFFF", ["Real Betis", "Betis"], [], ["Verdiblancos", "Béticos"], "Betis", "Real Betis", "", "Real Betis Balompié", None, None, "realbetis")
add(S, "sevilla", "Sevilla FC", "Sevilla", "SEV", 1890, "FFFFFF", "D4001F", ["Sevilla FC"], ["Sevilla"], ["Nervionenses", "Sevillistas"], "Sevilla", "Sevilla FC", "", "Sevilla FC", '"Sevilla FC"', None, "sevilla")
add(S, "athletic-club", "Athletic Club", "Athletic Club", "ATH", 1898, "EE2523", "FFFFFF", ["Athletic Club", "Athletic Bilbao"], ["Athletic"], ["Leones"], "Athletic Bilbao", "Athletic Club de Bilbao", "", "Athletic Club", '"Athletic Club" Bilbao')
add(S, "real-sociedad", "Real Sociedad de Fútbol", "Real Sociedad", "RSO", 1909, "0067B1", "FFFFFF", ["Real Sociedad"], [], ["La Real", "Txuri-urdin"], "Real Sociedad", "Real Sociedad", "", "Real Sociedad de Fútbol")
add(S, "villarreal", "Villarreal CF", "Villarreal", "VIL", 1923, "FFE667", "005187", ["Villarreal CF", "Villarreal"], [], ["Submarino Amarillo", "Yellow Submarine"], "Villarreal", "Villarreal CF", "", "Villarreal CF", None, None, "villarreal")
add(S, "alaves", "Deportivo Alavés", "Deportivo Alavés", "ALA", 1921, "0761AF", "FFFFFF", ["Deportivo Alavés", "Alavés"], [], ["Babazorros"], "Alavés", "Deportivo Alavés", "", "Deportivo Alavés", '"Alavés"')
add(S, "racing-santander", "Real Racing Club de Santander", "Racing Santander", "RAC", 1913, "00A650", "FFFFFF", ["Racing Santander", "Racing de Santander", "Real Racing Club"], ["Racing"], ["Racinguistas"], "Racing Santander", "Real Racing Club", "", "Real Racing Club de Santander", '"Racing de Santander"')
add(S, "osasuna", "CA Osasuna", "Osasuna", "OSA", 1920, "D91A21", "0A346F", ["CA Osasuna", "Osasuna"], [], ["Rojillos"], "Osasuna", "CA Osasuna", "", "CA Osasuna")
add(S, "deportivo", "RC Deportivo La Coruña", "Deportivo La Coruña", "DEP", 1906, "0050A0", "FFFFFF", ["Deportivo La Coruña", "Deportivo de La Coruña", "RC Deportivo", "Dépor"], ["Deportivo"], ["Blanquiazules"], "Deportivo", "RC Deportivo de La Coruña", "", "RC Deportivo La Coruña", '"Deportivo de La Coruña"')
add(S, "rayo-vallecano", "Rayo Vallecano de Madrid", "Rayo Vallecano", "RAY", 1924, "FFFFFF", "E53027", ["Rayo Vallecano"], ["Rayo"], ["Franjirrojos"], "Rayo Vallecano", "Rayo Vallecano", "", "Rayo Vallecano de Madrid")
add(S, "espanyol", "RCD Espanyol de Barcelona", "Espanyol", "ESP", 1900, "007FC8", "FFFFFF", ["RCD Espanyol", "Espanyol"], [], ["Pericos"], "Espanyol", "RCD Espanyol", "", "RCD Espanyol de Barcelona", '"RCD Espanyol"')
add(S, "valencia", "Valencia CF", "Valencia", "VAL", 1919, "FFFFFF", "EE3524", ["Valencia CF"], ["Valencia"], ["Los Che"], "Valencia", "Valencia CF", "", "Valencia CF", '"Valencia CF"', None, "valencia")
add(S, "celta-vigo", "RC Celta de Vigo", "Celta Vigo", "CEL", 1923, "8AC3EE", "FFFFFF", ["Celta Vigo", "Celta de Vigo", "RC Celta"], ["Celta"], ["Celestes"], "Celta Vigo", "RC Celta de Vigo", "", "RC Celta de Vigo", '"Celta de Vigo"')
add(S, "getafe", "Getafe CF", "Getafe", "GET", 1983, "005999", "FFFFFF", ["Getafe CF", "Getafe"], [], ["Azulones"], "Getafe", "Getafe CF", "unsure", "Getafe CF", '"Getafe CF"')
add(S, "levante", "Levante UD", "Levante", "LEV", 1909, "B4053F", "005CA5", ["Levante UD"], ["Levante"], ["Granotas"], "Levante", "Levante UD", "", "Levante UD", '"Levante UD"')
add(S, "elche", "Elche CF", "Elche", "ELC", 1923, "05642C", "FFFFFF", ["Elche CF"], ["Elche"], ["Franjiverdes"], "Elche", "Elche CF", "", "Elche CF", '"Elche CF"')
add(S, "malaga", "Málaga CF", "Málaga", "MAL", 1904, "6CADDF", "FFFFFF", ["Málaga CF"], ["Málaga"], ["Boquerones"], "Málaga", "Málaga CF", "", "Málaga CF", '"Málaga CF"')

I = "ITA"
add(I, "lazio", "SS Lazio", "Lazio", "LAZ", 1900, "87D8F7", "FFFFFF", ["SS Lazio", "Lazio"], [], ["Biancocelesti"], "Lazio", "SS Lazio", "", "SS Lazio", '"Lazio" calcio', None, "lazio")
add(I, "roma", "AS Roma", "Roma", "ROM", 1927, "8E1F2F", "F0BC42", ["AS Roma"], ["Roma"], ["Giallorossi"], "Roma", "AS Roma", "", "AS Roma", '"AS Roma"', None, "roma")
add(I, "inter", "FC Internazionale Milano", "Inter", "INT", 1908, "0068A8", "000000", ["Inter Milan", "Internazionale", "FC Internazionale"], ["Inter"], ["Nerazzurri"], "Inter", "Internazionale", "", "FC Internazionale Milano", '"Inter" calcio', None, "internazionale")
add(I, "ac-milan", "AC Milan", "AC Milan", "MIL", 1899, "FB090B", "000000", ["AC Milan", "Milan"], [], ["Rossoneri"], "Milan", "AC Milan", "", "AC Milan", '"AC Milan"', None, "acmilan", "https://calendar.google.com/calendar/ical/3d5ce89bb6c142fae86481dc140d764285d4f509fada2f9769ad6948a4652f41%40group.calendar.google.com/public/basic.ics")
add(I, "como", "Como 1907", "Como", "COM", 1907, "003DA5", "FFFFFF", ["Como 1907", "Calcio Como"], ["Como"], ["Lariani"], "Como", "Calcio Como", "", "Como 1907", '"Como" calcio')
add(I, "frosinone", "Frosinone Calcio", "Frosinone", "FRO", 1906, "FFD700", "0055A4", ["Frosinone Calcio", "Frosinone"], [], ["Canarini", "Ciociari"], None, None, "new", "Frosinone Calcio", '"Frosinone" calcio')
add(I, "juventus", "Juventus FC", "Juventus", "JUV", 1897, "FFFFFF", "000000", ["Juventus", "Juve"], [], ["Bianconeri"], "Juventus", "Juventus", "", "Juventus FC", None, None, "juventus")
add(I, "bologna", "Bologna FC 1909", "Bologna", "BOL", 1909, "A21C26", "1A2F48", ["Bologna FC"], ["Bologna"], ["Rossoblù", "Felsinei"], "Bologna", "Bologna FC", "", "Bologna FC 1909", '"Bologna" calcio')
add(I, "napoli", "SSC Napoli", "Napoli", "NAP", 1926, "12A0D7", "FFFFFF", ["SSC Napoli", "Napoli"], [], ["Partenopei", "Azzurri"], "Napoli", "SSC Napoli", "", "SSC Napoli", '"Napoli" calcio', None, "napoli")
add(I, "atalanta", "Atalanta BC", "Atalanta", "ATA", 1907, "1E71B8", "000000", ["Atalanta BC", "Atalanta"], [], ["La Dea", "Orobici"], "Atalanta", "Atalanta BC", "", "Atalanta BC", None, None, "atalanta")
add(I, "genoa", "Genoa CFC", "Genoa", "GEN", 1893, "A6192E", "002B5C", ["Genoa CFC", "Genoa"], [], ["Grifone", "Rossoblù"], "Genoa", "Genoa CFC", "", "Genoa CFC", '"Genoa" calcio')
add(I, "cagliari", "Cagliari Calcio", "Cagliari", "CAG", 1920, "A2003A", "002350", ["Cagliari Calcio"], ["Cagliari"], ["Rossoblù", "Isolani"], "Cagliari", "Cagliari Calcio", "", "Cagliari Calcio", '"Cagliari" calcio')
add(I, "torino", "Torino FC", "Torino", "TOR", 1906, "8A1E03", "FFFFFF", ["Torino FC"], ["Torino"], ["Granata", "Toro"], "Torino", "Torino Calcio", "", "Torino FC", '"Torino FC"')
add(I, "monza", "AC Monza", "Monza", "MON", 1912, "E4002B", "FFFFFF", ["AC Monza"], ["Monza"], ["Biancorossi", "Brianzoli"], "Monza", "AC Monza", "unsure", "AC Monza", '"Monza" calcio')
add(I, "lecce", "US Lecce", "Lecce", "LEC", 1908, "FFED00", "DA291C", ["US Lecce"], ["Lecce"], ["Giallorossi", "Salentini"], "Lecce", "US Lecce", "", "US Lecce", '"Lecce" calcio')
add(I, "fiorentina", "ACF Fiorentina", "Fiorentina", "FIO", 1926, "482E92", "FFFFFF", ["ACF Fiorentina", "Fiorentina"], [], ["Viola"], "Fiorentina", "ACF Fiorentina", "", "ACF Fiorentina", None, None, "fiorentina")
add(I, "venezia", "Venezia FC", "Venezia", "VEN", 1907, "1B1B1B", "FA4616", ["Venezia FC"], ["Venezia"], ["Arancioneroverdi", "Lagunari"], "Venezia", "AC Venezia", "", "Venezia FC", '"Venezia" calcio')
add(I, "sassuolo", "US Sassuolo Calcio", "Sassuolo", "SAS", 1920, "00A752", "000000", ["US Sassuolo", "Sassuolo"], [], ["Neroverdi"], None, None, "new", "US Sassuolo Calcio")
add(I, "udinese", "Udinese Calcio", "Udinese", "UDI", 1896, "000000", "FFFFFF", ["Udinese Calcio", "Udinese"], [], ["Friulani", "Bianconeri"], "Udinese", "Udinese Calcio", "", "Udinese Calcio")
add(I, "parma", "Parma Calcio 1913", "Parma", "PAR", 1913, "FFD200", "1B4094", ["Parma Calcio"], ["Parma"], ["Crociati", "Ducali"], "Parma", "Parma AC", "", "Parma Calcio 1913", '"Parma" calcio')

G = "GER"
add(G, "dortmund", "Borussia Dortmund", "Borussia Dortmund", "BVB", 1909, "FDE100", "000000", ["Borussia Dortmund", "Dortmund", "BVB"], [], ["Schwarzgelben"], "Dortmund", "Borussia Dortmund", "", "Borussia Dortmund", None, None, "borussiadortmund")
add(G, "bayern", "FC Bayern München", "Bayern Munich", "FCB", 1900, "DC052D", "FFFFFF", ["Bayern Munich", "Bayern München", "FC Bayern", "Bayern"], [], ["Rekordmeister", "Die Roten"], "Bayern München", "FC Bayern München", "", "FC Bayern München", '"Bayern München"', None, "bayernmunich")
add(G, "leverkusen", "Bayer 04 Leverkusen", "Bayer Leverkusen", "B04", 1904, "E32221", "000000", ["Bayer Leverkusen", "Bayer 04", "Leverkusen"], [], ["Werkself"], "Leverkusen", "Bayer 04 Leverkusen", "", "Bayer 04 Leverkusen", None, None, "bayerleverkusen")
add(G, "freiburg", "SC Freiburg", "SC Freiburg", "SCF", 1904, "E2001A", "000000", ["SC Freiburg"], ["Freiburg"], ["Breisgau-Brasilianer"], "Freiburg", "SC Freiburg", "", "SC Freiburg")
add(G, "leipzig", "RB Leipzig", "RB Leipzig", "RBL", 2009, "DD0741", "001F47", ["RB Leipzig", "RasenBallsport Leipzig"], ["Leipzig"], ["Die Roten Bullen"], None, None, "new", "RB Leipzig")
add(G, "werder", "SV Werder Bremen", "Werder Bremen", "SVW", 1899, "1D9053", "FFFFFF", ["Werder Bremen", "Werder"], ["Bremen"], ["Grün-Weißen"], "Werder Bremen", "SV Werder Bremen", "", "SV Werder Bremen")
add(G, "frankfurt", "Eintracht Frankfurt", "Eintracht Frankfurt", "SGE", 1899, "E1000F", "000000", ["Eintracht Frankfurt"], ["Frankfurt", "Eintracht"], ["Adler", "SGE"], "Eintracht Frankfurt", "Eintracht Frankfurt", "", "Eintracht Frankfurt", None, None, "eintrachtfrankfurt")
add(G, "augsburg", "FC Augsburg", "FC Augsburg", "FCA", 1907, "BA3733", "46714D", ["FC Augsburg"], ["Augsburg"], ["Fuggerstädter"], "Augsburg", "FC Augsburg", "unsure", "FC Augsburg")
add(G, "mainz", "1. FSV Mainz 05", "Mainz 05", "M05", 1905, "C3141E", "FFFFFF", ["Mainz 05", "FSV Mainz"], ["Mainz"], ["Nullfünfer"], "Mainz", "1. FSV Mainz 05", "", "1. FSV Mainz 05")
add(G, "elversberg", "SV 07 Elversberg", "SV Elversberg", "ELV", 1907, "000000", "FFFFFF", ["SV Elversberg", "SV 07 Elversberg", "Elversberg"], [], ["Elv"], None, None, "new", "SV 07 Elversberg")
add(G, "hamburg", "Hamburger SV", "Hamburger SV", "HSV", 1887, "0A3F86", "FFFFFF", ["Hamburger SV", "HSV"], ["Hamburg"], ["Rothosen"], "Hamburg", "Hamburger SV", "", "Hamburger SV", None, None, "hamburg")
add(G, "stuttgart", "VfB Stuttgart", "VfB Stuttgart", "VFB", 1893, "E32219", "FFFFFF", ["VfB Stuttgart"], ["Stuttgart"], ["Schwaben"], "Stuttgart", "VfB Stuttgart", "", "VfB Stuttgart", None, None, "stuttgart")
add(G, "koln", "1. FC Köln", "1. FC Köln", "KOE", 1948, "ED1C24", "FFFFFF", ["1. FC Köln", "FC Köln", "FC Cologne"], ["Köln", "Cologne"], ["Geißböcke", "Effzeh"], "Köln", "1. FC Köln", "", "1. FC Köln")
add(G, "paderborn", "SC Paderborn 07", "SC Paderborn 07", "SCP", 1907, "005CA9", "000000", ["SC Paderborn", "Paderborn"], [], ["SCP"], "Paderborn", "SC Paderborn 07", "unsure", "SC Paderborn 07")
add(G, "hoffenheim", "TSG 1899 Hoffenheim", "TSG Hoffenheim", "TSG", 1899, "1961B5", "FFFFFF", ["TSG Hoffenheim", "TSG 1899 Hoffenheim", "Hoffenheim"], [], ["Kraichgauer"], None, None, "new", "TSG 1899 Hoffenheim")
add(G, "schalke", "FC Schalke 04", "Schalke 04", "S04", 1904, "004D9D", "FFFFFF", ["Schalke 04", "FC Schalke", "Schalke"], [], ["Königsblauen", "Knappen"], "Schalke", "FC Schalke 04", "", "FC Schalke 04", None, None, "schalke")
add(G, "union-berlin", "1. FC Union Berlin", "Union Berlin", "FCU", 1966, "EB1923", "FFD700", ["Union Berlin", "1. FC Union"], [], ["Eisernen", "Union"], "Union Berlin", "1. FC Union Berlin", "", "1. FC Union Berlin")
add(G, "gladbach", "Borussia Mönchengladbach", "Borussia Mönchengladbach", "BMG", 1900, "000000", "2DB34A", ["Borussia Mönchengladbach", "Mönchengladbach", "Gladbach", "M'gladbach"], [], ["Fohlen"], "M'gladbach", "Borussia Mönchengladbach", "", "Borussia Mönchengladbach")

F = "FRA"
add(F, "psg", "Paris Saint-Germain FC", "Paris Saint-Germain", "PSG", 1970, "004170", "DA291C", ["Paris Saint-Germain", "Paris St-Germain", "Paris SG", "PSG"], [], ["Parisiens", "Rouge et Bleu"], "Paris SG", "Paris Saint-Germain", "", "Paris Saint-Germain FC", None, None, "parisstgermain")
add(F, "marseille", "Olympique de Marseille", "Marseille", "OM", 1899, "2FAEE0", "FFFFFF", ["Olympique de Marseille", "Marseille"], ["OM"], ["Phocéens", "Olympiens"], "Marseille", "Olympique de Marseille", "", "Olympique de Marseille", '"Olympique de Marseille"', None, "marseille")
add(F, "paris-fc", "Paris FC", "Paris FC", "PFC", 1969, "14213D", "FFFFFF", ["Paris FC"], ["PFC"], ["Pépins"], None, None, "new", "Paris FC")
add(F, "lyon", "Olympique Lyonnais", "Lyon", "OL", 1950, "FFFFFF", "DA001A", ["Olympique Lyonnais"], ["Lyon", "OL"], ["Gones"], "Lyon", "Olympique Lyonnais", "", "Olympique Lyonnais", '"Olympique Lyonnais"', None, "lyon")
add(F, "monaco", "AS Monaco FC", "Monaco", "ASM", 1924, "E51B22", "FFFFFF", ["AS Monaco"], ["Monaco"], ["Monégasques"], "Monaco", "AS Monaco", "", "AS Monaco FC", '"AS Monaco"', None, "monaco")
add(F, "lille", "Lille OSC", "Lille", "LIL", 1944, "E01E13", "20325F", ["Lille OSC", "LOSC"], ["Lille"], ["Dogues"], "Lille", "Lille OSC", "", "Lille OSC", '"LOSC" Lille', None, "lille")
add(F, "brest", "Stade Brestois 29", "Brest", "SB29", 1950, "E30613", "FFFFFF", ["Stade Brestois"], ["Brest"], ["Pirates", "Ty-Zefs"], None, None, "new", "Stade Brestois 29", '"Stade Brestois"')
add(F, "nice", "OGC Nice", "Nice", "NIC", 1904, "000000", "E2001A", ["OGC Nice"], ["Nice"], ["Aiglons", "Gym"], "Nice", "OGC Nice", "", "OGC Nice", '"OGC Nice"')
add(F, "rennes", "Stade Rennais FC 1901", "Rennes", "REN", 1901, "E13327", "000000", ["Stade Rennais", "Rennes"], [], ["Rouge et Noir"], "Rennes", "Stade Rennais", "", "Stade Rennais FC 1901", '"Stade Rennais"')
add(F, "lorient", "FC Lorient", "Lorient", "LOR", 1926, "F58113", "000000", ["FC Lorient", "Lorient"], [], ["Merlus"], "Lorient", "FC Lorient", "", "FC Lorient", '"FC Lorient"')
add(F, "lens", "Racing Club de Lens", "Lens", "RCL", 1906, "EC1C24", "FFF200", ["RC Lens", "Racing Club de Lens"], ["Lens"], ["Sang et Or", "Lensois"], "Lens", "RC Lens", "", "Racing Club de Lens", '"RC Lens"')
add(F, "toulouse", "Toulouse FC", "Toulouse", "TFC", 1970, "5A2D82", "FFFFFF", ["Toulouse FC"], ["Toulouse", "TFC"], ["Violets", "Téfécé"], "Toulouse", "Toulouse FC", "unsure", "Toulouse FC", '"Toulouse FC"')
add(F, "le-mans", "Le Mans FC", "Le Mans", "LMF", 1985, "D2232A", "F6C900", ["Le Mans FC"], ["Le Mans"], ["Sang et Or", "Manceaux"], "Le Mans", "Le Mans UC 72", "", "Le Mans FC", '"Le Mans FC"')
add(F, "strasbourg", "RC Strasbourg Alsace", "Strasbourg", "RCS", 1906, "009FE3", "FFFFFF", ["RC Strasbourg", "Racing Strasbourg"], ["Strasbourg"], ["Racing", "RCSA"], "Strasbourg", "RC Strasbourg", "", "RC Strasbourg Alsace", '"RC Strasbourg"')
add(F, "auxerre", "AJ Auxerre", "Auxerre", "AJA", 1905, "0055A4", "FFFFFF", ["AJ Auxerre", "Auxerre"], [], ["AJA", "Icaunais"], "Auxerre", "AJ Auxerre", "", "AJ Auxerre", '"AJ Auxerre"')
add(F, "troyes", "ES Troyes AC", "Troyes", "TRO", 1986, "005BAC", "FFFFFF", ["ES Troyes", "ESTAC"], ["Troyes"], ["Aubois"], "Troyes", "ESTAC Troyes", "", "ES Troyes AC", '"ESTAC" Troyes')
add(F, "angers", "Angers SCO", "Angers", "SCO", 1919, "000000", "FFFFFF", ["Angers SCO", "SCO Angers"], ["Angers"], ["Scoïstes"], "Angers", "Angers SCO", "unsure", "Angers SCO", '"Angers SCO"')
add(F, "le-havre", "Le Havre AC", "Le Havre", "HAC", 1872, "6EC1E4", "1B3A6B", ["Le Havre AC", "Le Havre"], [], ["HAC", "Ciel et Marine"], "Le Havre", "Le Havre AC", "", "Le Havre AC", '"Le Havre AC"')

counts = {}
for t in T:
    counts[t["leagueCode"]] = counts.get(t["leagueCode"], 0) + 1
assert counts == {"ENG": 20, "ESP": 20, "ITA": 20, "GER": 18, "FRA": 18}, counts
assert len({t["slug"] for t in T}) == len(T)
for t in T:
    # The matcher only uses name, aliases, local names and nicknames, so the everyday short name
    # has to be listed in one of the first three.
    assert t["shortName"] in t["aliases"] + t["localNames"] + [t["name"]], t["slug"]

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Manager0001", "Resources", "Teams.json")
with open(out, "w", encoding="utf-8") as f:
    json.dump(T, f, ensure_ascii=False, indent=1)
    f.write("\n")
print("wrote", len(T), "teams", counts)
