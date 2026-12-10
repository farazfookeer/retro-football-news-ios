# Manager 00/01: iOS App Starter Brief  
  
A starter spec for Claude Code. Build a native iOS app that turns the "LFC Manager 00/01" web artifact into a multi-club **football news, gossip, fixtures, results and league tables** app, styled like a late-90s / 2000-era PC football management game.  
  
The user follows any number of teams and leagues from Europe's top five leagues. The app collects news and transfer gossip from public news feeds, and this season's fixtures, results and league tables from free, open public-domain match files, and shows it all in game-style screens. AI-written gossip digests run on **Apple's on-device model** when the iPhone supports it (free, private, no key), or on the user's own cloud AI key (BYOK).  
  
**Scope:**  
- News and transfer gossip.  
- Fixtures for the **current season only**, past and upcoming, in **all competitions**: the domestic league, the UEFA Champions League and domestic cups (FA Cup, EFL Cup, Copa del Rey, Coppa Italia, DFB-Pokal, Coupe de France).  
- Results for the **current season only**, in the same competitions.  
- League tables for the **current season only**, always showing today's positions, plus the Champions League league-phase table.  
  
**Out of scope:** previous seasons, Europa League and Conference League (easy to add later in the same way), live scores, player stats, predictions or betting. **No match data API service and no API keys:** match data comes from open, static JSON files (section 6b).  
  
**This is a single build phase.** Read the whole file, then build every feature in section 11 in one pass, in the order given there. Stop once, at the end, with the summary described in section 12.  
  
---  
  
## 1. Product summary  
  
**Leagues covered:** Premier League (England), La Liga (Spain), Serie A (Italy), Bundesliga (Germany), Ligue 1 (France).  
  
**Screens:**  
  
1. **Onboarding / Club Picker ("Select Clubs to Monitor")**: step 1, choose a league (Premier League, La Liga, Serie A, Bundesliga, Ligue 1); step 2, tick clubs in that league with bevel checkboxes, each row showing the club's colour square and today's league position. Switch leagues and keep ticking. **Favourites are capped at 5 clubs** across all leagues; ticking a sixth shows a game-style message box ("You can monitor up to 5 clubs. Untick one before adding another."). The first favourite is the "primary club" (default header colours and widget); the user can reorder favourites.  
2. **News Inbox**: news for followed teams as game-style "messages", newest first, filterable by team, league or "All clubs". Unread messages are bold. Every item shows its source and links to the original article.  
3. **Transfer Gossip**: rumours for followed teams, clearly labelled as rumours, with the **AI Scout Report** at the top (section 7).  
4. **League News**: general news for each followed league (managers, rulings, wider stories), one tab per league.  
5. **Fixtures**: every fixture this season for followed teams in all competitions (league, Champions League, domestic cups), with a competition tag on each row and a competition filter, past and upcoming, in one list with a "Today" divider that the list opens on. Past fixtures show the score; upcoming ones show date and time (UK or device local time). A "Next match" panel per club at the top. Filter by club or "All clubs".  
6. **Results**: this season's completed matches for followed teams in all competitions, newest first, with the competition tag, extra-time and penalty notes ("won 6-5 on pens"), with a W/D/L chip and a last-five form strip per club.  
7. **League Tables**: this season's table for each followed league, plus the Champions League league-phase table when a followed club is in it (top 8 / 9 to 24 / out markers), each computed from the season's results (section 6b), with followed clubs highlighted in their colours and Champions League, Europa / Conference League and relegation zone markers. Tap a club for its season form and goal difference.  
8. **Sources**: the feeds behind each team and league, showing whether each one is on or off, when it last loaded and how many items it returned. The user can add their own RSS feeds.  
9. **Settings**: manage teams and leagues, team colours, AI provider and key, refresh times, notifications and a scanline overlay toggle.  
  
**Classic names:** by default every club is shown under its 2001/02 game-era name ("Man Utd", "Nott'm Forest", "Bayern München", "Paris SG"), mapped in Appendix A. A Settings toggle, "Classic 2001/02 names", switches to modern names. Clubs that weren't in the 2001/02 game database show their modern name with a small "NEW" tag. Only the **names** are classic: every club always sits in the league it plays in today, grouped and labelled by today's league everywhere.  
  
**Favourites switcher:** a bevel-button dropdown in the top bar ("Club: Liverpool ▾") lists the favourites ("Favourites 3 of 5"), "All favourites", and "Select league and club...", which reopens the picker. Choosing a club sets the header colours, badge, default filters and the league shown on the Tables screen. "All favourites" shows everything merged. The Tables screen also has league tabs (ENG, ESP, ITA, GER, FRA) so any of the five tables can be viewed, with favourites marked by a colour square.  
  
**Refresh:** twice daily (default 06:45 and 18:45 local time, both editable) via background refresh, plus pull-to-refresh. Each refresh is an "edition" ("Morning edition", "Evening edition") shown in the section bars.  
  
---  
  
## 2. Legal, brand and safety guardrails (read first)  
  
- **No club crests or league logos** anywhere. Each club gets a generated badge: a shield in the club's two primary colours with its short code and founding year. Colours are fine; crests and wordmarks aren't.  
- **Don't use "Championship Manager" or "Football Manager"** names, logos or fonts. Working title: **"Manager 00/01"** (a placeholder; choose an original name before release).  
- **News content:** store and show only the headline, the feed's own short description (trimmed), the source name, the date and the link. Never scrape, store or show article bodies. Open articles in `SFSafariViewController`. Respect each feed's terms (section 6).  
- **AI content:** always labelled with the AIBadge, built only from fetched items, and linked back to the sources. Never presented as confirmed news.  
- **Secrets:** the user's AI key lives in the Keychain only, is never logged, and is only ever sent to the chosen AI provider.  
  
---  
  
## 3. Tech stack  
  
| Area | Choice |  
|---|---|  
| Language / UI | Swift 5.10+, SwiftUI |  
| Minimum iOS | iOS 17 |  
| On-device AI | Apple Foundation Models framework, behind `#available` checks |  
| Architecture | MVVM with `@Observable` view models, feature folders |  
| Networking | `URLSession` + `async/await` |  
| Feed parsing | `XMLParser` for RSS 2.0 and Atom (no dependency) |  
| Persistence | SwiftData for teams, follows, feeds, news items and AI digests |  
| Secrets | Keychain |  
| Background refresh | `BGAppRefreshTask` |  
| Widgets | WidgetKit: Latest Headline, Scout Report |  
| Notifications | Local: "Edition ready", "Big rumour" (optional) |  
| Links | `SFSafariViewController` |  
| Tests | Swift Testing |  
| Project | XcodeGen `project.yml` (preferred) |  
  
No third-party SDKs, analytics or ads.  
  
---  
  
## 4. Visual design system  
  
**The app must look and feel like Championship Manager 00/01** (the 2000 PC game): a Windows-era, mouse-driven management screen squeezed onto an iPhone. That aesthetic is the product. When an iOS convention clashes with the game's look, the game's look wins, as long as accessibility (section 12) still holds. It's a homage built from scratch: copy the style, never the game's assets, fonts, logos or name (section 2).  
  
### Fidelity rules  
  
1. **Window chrome, not iOS chrome.** Every screen sits inside a game "window": a thin title strip at the top, a row of bevel menu buttons under it, the content panel, and a status bar at the bottom with the in-game date and the green **Continue** button. Hide the system navigation bar and tab bar everywhere; build the equivalents from bevel buttons.  
2. **Back / Forward like the game.** Navigation uses bevel "Back" and "Forward" buttons in the menu row (with history), not iOS back chevrons or swipe-titles. Keep the system edge-swipe back gesture working underneath for accessibility.  
3. **Square everything.** Corner radius 0 on every element. No blur, materials, vibrancy, cards with soft shadows, or gradients other than the flat game ones (button bevels, title-strip gradients). The only "depth" is 2 pt bevels: raised for buttons, sunken for text fields and list frames.  
4. **Club colours paint the screens.** As in the game, the active club's colours fill the screen title bars and the club header, and tint panel backgrounds on club screens (Club, Fixtures, Results). Neutral screens (Inbox, Tables, Sources) use the game's navy panels.  
5. **Dense, tabular screens.** Data lives in tight, alternating-shade rows with column headers, not airy iOS lists. No list insets, no section cards, no chevrons. Row height is a 44 pt tap target, but text stays compact (13 to 15 pt) and columns line up like a spreadsheet. Column headers are bevel buttons that sort, with a small ▲▼ marker.  
6. **Selection is yellow.** The selected row is a solid yellow bar with black text, as in the game's lists.  
7. **Colour-coded numbers.** Green for good, red for bad, white for neutral (W/D/L, goal difference, form). Dates and meta text in pale blue-grey.  
8. **Popup menus, not iOS menus.** Bevel buttons with ▾ open a custom grey drop-down panel (square, bevelled, black text, yellow hover/selection), used for the club switcher, filters and sort options. Don't use `Menu`, `Picker` or `contextMenu` styling.  
9. **Message boxes.** Confirmations and errors appear as grey, square, centred game-style dialogs with a title strip and bevel "OK" / "Cancel" buttons. Don't use `alert` or `confirmationDialog` styling.  
10. **Custom controls only.** Bevel checkboxes (a sunken white square with a black tick) instead of iOS toggles; sunken white text fields with black Verdana text; chunky block progress bars; no segmented controls, no SF Symbols in the main UI (use small hand-drawn shapes like ▾ ▲ ▼ ✓ and text labels).  
11. **Instant screen changes.** Screens swap instantly or with at most a 100 ms cross-fade, like a PC app. No spring animations, sliding sheets or parallax. Bevel buttons depress visibly on touch.  
12. **"Processing..." on refresh.** A refresh shows a game-style "Processing..." box with a chunky block progress bar and step names ("Loading fixtures", "Reading the papers", "Scout writing report"), the way the game showed its day processing. Long-pressing Continue runs a refresh.  
13. **News as inbox messages.** News, gossip and AI reports read like the game's inbox: a dated subject line in the list, and a message view with a "From:" line (the source), a subject, the body text and a link button, with the game's matter-of-fact tone in any app-written text ("Liverpool have 3 new messages.").  
14. **Dark game screen always.** Ignore system light mode for the main UI; respect only accessibility settings (Increase Contrast, Reduce Motion, Bold Text, Dynamic Type up to a cap that keeps tables usable).  
15. **Widgets match too.** Square, bevelled, club-coloured title strips, Verdana text.  
16. **Optional touches** (Settings, off by default): CRT scanline overlay; mouse-click sound on buttons (generate a short original click; don't sample the game).  
  
**Reference images:** the user may put their own screenshots of the original game in a `Reference/` folder in the repo for side-by-side comparison. They're for design reference only: never add them to the app bundle or ship them.  
  
The look comes from a 2000-era Windows game UI: chunky, high-contrast, bevelled, slightly clunky on purpose. Always dark.  
  
### Base palette  
  
```swift  
enum CM {  
 static let bgTop = Color(hex: 0x1A2A6C)  
 static let bgBottom = Color(hex: 0x0B1440)  
 static let panel = Color(hex: 0x1D2F78)  
 static let row = Color(hex: 0x243A8C)  
 static let rowAlt = Color(hex: 0x1F3380)  
 static let deep = Color(hex: 0x0B1440)  
 static let ink = Color.white  
 static let dim = Color(hex: 0xB8C4F0)  
 static let select = Color(hex: 0xF6E05E)  
 static let btnTop = Color(hex: 0xE4E4E4)  
 static let btnBottom = Color(hex: 0xB4B4B4)  
 static let bevelLight = Color.white  
 static let bevelDark = Color(hex: 0x555555)  
 static let go = Color(hex: 0x238B23)  
 static let ai = Color(hex: 0x7FDBFF) // AI-generated content accent  
 static let strong = Color(hex: 0x4ADE80) // confidence chips  
 static let mixed = Color(hex: 0xF6E05E)  
 static let thin = Color(hex: 0xF87171)  
}  
```  
  
### Club theming  
  
- Each team has `primaryHex` and `secondaryHex`. The ClubHeader is a gradient from primary to a 30% darker primary, with white or black text, whichever passes 4.5:1 contrast.  
- Seed `Resources/Teams.json` with the classic-name fields from Appendix A.  
- Seed colours for all top-five-league clubs in `Resources/Teams.json` (current season's members; Claude Code to check the current line-ups of each league). Users can edit any team's colours in Settings.  
  
### Typography  
  
Verdana (built into iOS). Club name 28 to 34 pt bold with a 2 pt black drop shadow; section bars 15 pt bold; body 15 pt; meta 13 pt. Support Dynamic Type with caps.  
  
### Components  
  
1. **BevelButton**: grey gradient, 2 pt bevel border (light top-left, dark bottom-right), inverted when pressed or selected, minimum 44 pt.  
2. **ClubHeader**: team-coloured band, generated badge, club name, "Manager: <user name> | <today's position> in <today's league> | Next: <opponent>", e.g. "3rd in Premier League". Position always comes from the current-season table.  
3. **ClubBadge**: SwiftUI `Shape` shield in the club's colours with the short code and "EST. <year>".  
4. **TopBar**: dark strip with the club switcher, quick buttons and the in-game date in yellow.  
5. **SectionBar**: blue gradient bar with a title and right-aligned meta ("Evening edition, updated 18:52").  
6. **MessageRow**: date, bold subject (bold only while unread), "Category | Team | Source"; selected row turns yellow with black text.  
7. **Panel**: navy box with a bevel edge.  
8. **AIBadge**: small cyan tag, "AI · on-device" or "AI · <provider>".  
9. **ConfidenceChip**: Strong / Mixed / Thin.  
10. **ResultChip**: W/D/L square (green / yellow / red).  
11. **FixtureRow**: date, time, home v away (classic names if on), score or kick-off time, "H"/"A" tag.  
12. **TableRow**: position, club, P, W, D, L, GF, GA, GD, Pts; fixed-width right-aligned numbers.  
13. **ContinueButton**: green bevel button cycling through the main screens.  
14. **ScanlineOverlay**: optional CRT effect, off by default.  
15. **GameWindow**: the screen container (title strip, menu row, content panel, status bar).  
16. **StatusBar**: in-game date, edition label and the Continue button.  
17. **PopupMenu**: square bevelled drop-down panel anchored to a ▾ button.  
18. **MessageBox**: game-style modal dialog with title strip and bevel buttons.  
19. **SunkenField** and **BevelCheckbox**: text input and checkbox replacements.  
20. **BlockProgressBar** and **ProcessingBox**: the refresh progress display.  
21. **SortableHeader**: bevel column headers with sort markers.  
  
### Layout  
  
- iPhone: custom bottom strip of bevel buttons (horizontally scrollable) for Inbox, Gossip, League News, Fixtures, Results, Tables and Sources; Settings and the Team Picker are reached from the top bar.  
- iPad: `NavigationSplitView` with the message list on the left and the reader on the right, matching the web version.  
- Must fit iPhone SE without clipping.  
  
---  
  
## 5. Data model (SwiftData)  
  
```swift  
@Model final class League {  
 @Attribute(.unique) var code: String // "ENG", "ESP", "ITA", "GER", "FRA"  
 var name: String // "Premier League"  
 var isFollowed: Bool  
}  
  
@Model final class Team {  
 @Attribute(.unique) var slug: String // "liverpool"  
 var name: String // "Liverpool FC"  
 var shortName: String // modern short name, "Liverpool"  
 var code: String // "LIV"  
 var founded: Int?  
 var leagueCode: String  
 var primaryHex: String  
 var secondaryHex: String  
 var aliases: [String] // ["Liverpool FC", "LFC"]; nicknames like "Reds" only count inside that club's own feeds  
 var classicName: String? // 2001/02 game-era display name, e.g. "Nott'm Forest" (Appendix A)  
 var classicLongName: String? // e.g. "Nottingham Forest"  
 var matchFileName: String // the club's exact name in the open match files, e.g. "Liverpool FC" (section 6b)  
 var inClassicDatabase: Bool // false = no 2001/02 name; show the modern name with a "NEW" tag  
 // The club's league is ALWAYS leagueCode (today's league). Never store or show 2001/02 divisions or positions.  
 var isFollowed: Bool  
 var isPrimary: Bool  
}  
  
@Model final class Feed {  
 @Attribute(.unique) var url: String  
 var name: String // "BBC Sport: Liverpool"  
 var scope: String // "team", "league", "gossip"  
 var teamSlug: String?  
 var leagueCode: String?  
 var language: String // "en", "es", "it", "de", "fr"  
 var isEnabled: Bool  
 var isUserAdded: Bool  
 var lastFetched: Date?  
 var lastItemCount: Int  
 var lastError: String?  
 var etag: String?; var lastModified: String?  
}  
  
@Model final class NewsItem {  
 @Attribute(.unique) var link: String  
 var title: String  
 var summary: String // the feed's own description, HTML stripped, max 280 chars  
 var source: String  
 var published: Date  
 var language: String  
 var kind: String // "news", "gossip", "league"  
 var teamSlugs: [String]  
 var leagueCode: String?  
 var isRead: Bool  
}  
  
@Model final class Match {  
 @Attribute(.unique) var key: String // "<leagueCode>|<season>|<date>|<home>|<away>"  
 var competition: String // "LEAGUE", "UCL", "FA_CUP", "EFL_CUP", "COPA_DEL_REY", "COPPA_ITALIA", "DFB_POKAL", "COUPE_DE_FRANCE"  
 var leagueCode: String? // set for league matches  
 var season: String // "2026-27"; only the current season is stored  
 var round: String // "Matchday 15", "League phase MD6", "Quarter-final"  
 var date: Date // kick-off, stored UTC; date-only if no time is published  
 var hasTime: Bool  
 var homeSlug: String // non-followed or non-top-five clubs (e.g. Porto) get a slug from their name  
 var awaySlug: String  
 var homeName: String; var awayName: String // display fallback for clubs not in Teams.json  
 var homeGoals: Int? // nil until played  
 var awayGoals: Int?  
 var halfTime: String? // "1-0"  
 var extraTime: String? // "1-1 aet"  
 var penalties: String? // "6-5"  
 var source: String // "openfootball" or "club calendar"  
}  
  
struct TableRow: Identifiable { // computed, not stored  
 var id: String { teamSlug }  
 var position: Int; var teamSlug: String  
 var played: Int; var won: Int; var drawn: Int; var lost: Int  
 var goalsFor: Int; var goalsAgainst: Int; var points: Int  
 var adjustment: Int // from PointsAdjustments.json, usually 0  
 var form: [String] // last five, newest first  
}  
  
@Model final class AIDigest {  
 var id: UUID  
 var teamSlug: String? // nil = "All clubs"  
 var created: Date  
 var provider: String; var model: String  
 var itemsJSON: String // [{headline, blurb, confidence, sourceLinks:[String]}]  
}  
```  
  
Keep a `SampleData.json` for previews and tests: three leagues, six teams (including Liverpool), a part-season of matches (played and upcoming), and 30 or so news and gossip items, using the Liverpool stories from the web artifact (the Chelsea defeat, the Porto preview, the Frimpong / Juventus rumour, etc.) as realistic samples.  
  
---  
  
## 6. News sources  
  
All news comes from **public RSS / Atom feeds**, listed in `Resources/Feeds.json` so they can be changed without code changes. Users can switch feeds on or off and add their own on the Sources screen.  
  
**Claude Code: verify every feed before shipping it.** Check that it exists, returns valid RSS/Atom and allows use in an app (read each publisher's terms for its feeds). Drop any feed that fails, and note it in the final report. The URLs below are starting candidates, not confirmed endpoints.  
  
### Per-team feeds (generated for every followed team)  
  
| Source | Pattern (verify) | Notes |  
|---|---|---|  
| Google News search | `https://news.google.com/rss/search?q="<Team name>"+when:2d&hl=<lang>&gl=<country>&ceid=<country>:<lang>` | Works for every club in every league. Use the team's local language and country. Check Google's terms for use in an app. |  
| BBC Sport team feed | `https://feeds.bbci.co.uk/sport/football/teams/<team-slug>/rss.xml` | English clubs. |  
| The Guardian club tag | `https://www.theguardian.com/football/<team-slug>/rss` | English clubs, plus some major European clubs. |  
  
### Per-league feeds  
  
| League | Candidate sources (verify) |  
|---|---|  
| Premier League | BBC Sport Football (`https://feeds.bbci.co.uk/sport/football/rss.xml`), The Guardian Premier League (`https://www.theguardian.com/football/premierleague/rss`), Sky Sports Football RSS |  
| La Liga | The Guardian La Liga (`https://www.theguardian.com/football/laligafootball/rss`), Marca, AS (English editions where available) |  
| Serie A | The Guardian Serie A (`https://www.theguardian.com/football/serieafootball/rss`), Football Italia, La Gazzetta dello Sport |  
| Bundesliga | The Guardian Bundesliga (`https://www.theguardian.com/football/bundesligafootball/rss`), Kicker, Bundesliga.com news |  
| Ligue 1 | The Guardian Ligue 1 (`https://www.theguardian.com/football/ligue1football/rss`), L'Équipe football, Get French Football News |  
  
### Gossip feeds  
  
| Source | Candidate (verify) |  
|---|---|  
| BBC Sport gossip column | The daily "gossip" article inside the BBC Football feed (pick it out by title) |  
| The Guardian transfer window / rumour mill | `https://www.theguardian.com/football/transfer-window/rss` |  
| Sky Sports transfer news | Sky Sports transfer centre / transfer news RSS |  
| Google News gossip search per team | `q="<Team name>" (transfer OR linked OR bid OR target)` |  
  
### Fetching rules  
  
- Use conditional requests (`ETag` / `If-Modified-Since`) and a polite user agent naming the app. Fetch at most once per feed per refresh, with a 10-second timeout.  
- Only keep items from the last 7 days; delete items older than 30 days.  
- **Classify** (pure, unit-tested `GossipClassifier`): items from gossip feeds, or whose title or summary contains rumour terms (linked, eye, target, bid, talks, interest, swoop, monitoring, set to, could sign, approach), are `gossip`; items from league feeds that match no followed team are `league`; everything else is `news`. Add the equivalent rumour terms in Spanish, Italian, German and French.  
- **Match to teams** (`TeamMatcher`): use the team's modern name and aliases (news uses modern names, never the classic ones); nicknames only count inside that team's own feeds.  
- **De-duplicate** (`Deduper`): by link, then by normalised title similarity (token overlap > 0.8). Keep the earliest item and record the other sources as "also reported by" (this feeds the confidence rating).  
- Non-English items show a small language tag. On-device or cloud AI can translate the headline on demand (a "Translate" bevel button in the reader).  
  
---  
  
## 6b. Fixtures, results and tables (current season only)  
  
**Source: openfootball `football.json`.** Free, open, public-domain match data published as static JSON files on GitHub. No API key, no sign-up, no API service: the app downloads one file per followed league per refresh.  
  
- League file pattern: `https://raw.githubusercontent.com/openfootball/football.json/master/<season>/<code>.json`, with codes `en.1` (Premier League), `es.1` (La Liga), `it.1` (Serie A), `de.1` (Bundesliga), `fr.1` (Ligue 1). Each file lists the season's matches with round, date, time (where published), the two clubs and the score once played.  
- **Claude Code: verify before coding** that the current-season files exist for all five leagues, check how often they're updated, and confirm the exact JSON shape (`matches[]` with `round`, `date`, `time`, `team1`, `team2`, `score.ft`, `score.ht`). If a league's current-season file is missing, fall back to the per-country openfootball repos (for example `openfootball.github.io/england/<season>/1-premierleague.json`) and note it in the final report.  
- **Current season only:** work out the season string from today's date (July to June: in December 2026 it's `2026-27`). Never download or show earlier seasons. Delete any `Match` rows from other seasons on each refresh.  
- **Name matching:** map file team names to `Team.matchFileName`. Any unmatched name is logged and shown on the Sources screen as "Unmatched club name: <name>" so it can be fixed in `Teams.json`.  
- **Champions League and domestic cups:** openfootball also publishes datasets beyond the leagues (Champions League and some domestic cups in its country repos, in the same Football.TXT / JSON format). Claude Code: **find and verify** the current-season files for the Champions League, FA Cup, EFL Cup, Copa del Rey, Coppa Italia, DFB-Pokal and Coupe de France, and record which exist and how up to date they are. Parse knockout rounds, two-legged ties (aggregate shown on the second leg), extra time and penalties.  
- **Fallback for any competition without an open file: official club fixture calendars.** Many clubs publish a free subscribable calendar (`.ics`) of all their fixtures. Let the user paste a calendar URL per followed club in Settings, or seed known URLs in `Teams.json` after verifying them. Parse `VEVENT`s with a small hand-written iCalendar parser: date and time, opponent, home or away and competition from the summary or location. Calendars give fixtures reliably; scores only if the club adds them to the event title after full time, so treat calendar-only competitions as "fixtures yes, results where available".  
- **Merging:** when the same match appears in more than one source, prefer openfootball for scores and the club calendar for kick-off times (calendars update faster for TV-driven changes). Match on date (±1 day) plus both clubs.  
- If a competition has no source at all, show a small note in the Fixtures bar: "Copa del Rey: no open data found".  
- **Freshness:** community-maintained files can lag behind real results by hours or days. Show "Match data as of <file's last update>" in the Fixtures, Results and Tables section bars. Use conditional requests (`ETag`).  
  
**League tables are computed in the app** from this season's results (pure, unit-tested `TableCalculator`):  
- 3 points for a win, 1 for a draw.  
- Tie-breakers differ by league. Implement each league's current rules (Claude Code: check them): Premier League and Ligue 1 use goal difference then goals scored; La Liga and Serie A use head-to-head results before goal difference; the Bundesliga uses goal difference, then goals scored, then head-to-head.  
- **Points adjustments:** a small `Resources/PointsAdjustments.json` (`[{league, season, teamSlug, points, reason}]`) for official deductions, editable in Settings. Show an asterisk and the reason under the table when one applies.  
- **Champions League league-phase table:** computed the same way from the league-phase matches (UEFA tie-breakers: check the current rules), shown only when a followed club is in the competition.  
- **Today's position always:** a club's position in the header, filters and widgets always comes from the latest computed table for its current league.  
  
## 7. AI: on-device first, BYOK second, and the AI Scout Report  
  
### Provider layer  
  
```swift  
enum AIProviderKind: String, CaseIterable { case appleOnDevice, anthropic, openai, gemini, openAICompatible }  
  
protocol AIProvider {  
 func complete(system: String, user: String, maxTokens: Int, json: Bool) async throws -> String  
}  
```  
  
- **Cloud (BYOK):** Anthropic (Messages API), OpenAI, Google Gemini, and a generic OpenAI-compatible endpoint (custom base URL). Settings → AI has a provider picker, a model field with a sensible default (Claude Code: look up current model names in each provider's docs at build time), a secure key field stored in the Keychain and shown masked (`sk-...abcd`), "Test connection" and "Remove key". There's a usage counter (requests and approximate tokens this month) and a daily cap of 60 cloud calls by default, which the user can change. Errors are shown in plain words ("Your key was rejected by OpenAI").  
  
### Apple on-device AI (preferred when present)  
  
- Implement `AppleOnDeviceProvider` with Apple's Foundation Models framework (`SystemLanguageModel`, `LanguageModelSession`). Claude Code: **check Apple's current documentation** for the minimum OS version, API names and context window before coding; wrap it in `#available` / `#if canImport(FoundationModels)` so the app still builds and runs on iOS 17.  
- **Availability** (checked at launch and on returning to the foreground), shown in plain words in Settings:  
 - Available → "On-device AI ready".  
 - Device not eligible → "This iPhone doesn't support Apple Intelligence".  
 - Apple Intelligence off → "Turn on Apple Intelligence in Settings to use on-device AI".  
 - Model not ready → "Apple's model is still downloading. Try again later."  
- **Routing (`AIRouter`):** "Auto" (the default) uses on-device when available, otherwise the BYOK key, otherwise the empty state. The user can also pick "On-device only" or a cloud provider.  
- **Structured output:** use guided generation (`@Generable` structs with `@Guide` descriptions) on-device; JSON mode on cloud. Both feed the same validation step.  
- **Small context window:** for on-device runs, send at most 12 items per digest (title, source, link, summary cut to 160 characters), and build one digest per club, then merge for "All clubs".  
- **Fallback:** in Auto mode, if an on-device run fails validation twice or is refused by the model's guardrails, and a key is set, retry once in the cloud.  
- **Battery:** background AI runs only when charging or above 30% battery; otherwise on next app open. On-device runs don't count towards the cloud cap.  
- **Privacy note:** "On-device AI runs entirely on your iPhone. Cloud AI sends headlines and summaries to the provider you choose, using your own key."  
- With no on-device model and no key, AI areas show: "Turn on Apple Intelligence or add your own AI key in Settings to unlock the AI scout." Everything else works normally.  
  
### AI Scout Report (the AI-driven gossip)  
  
- Built after each refresh, per followed club and for "All clubs", and on demand via an "Ask the scout" bevel button.  
- **Input:** only gossip and news items from the last 72 hours for that club: title, summary, source, link, date and the "also reported by" sources.  
- **Instructions:** write 3 to 6 short game-style gossip items; refer to clubs by the display name the user has chosen (classic or modern), which the app passes in as a mapping; use only facts in the supplied items; every item cites at least one supplied link; confidence is "Strong" (3+ independent sources), "Mixed" (2) or "Thin" (1); no invented quotes, fees, players or clubs; British English; no em-dashes; structured output only.  
- **Validation (unit-tested):** drop any item whose links aren't in the input set, any item with no links, and any whose confidence doesn't match the source count. If nothing valid remains, show "The scout found nothing solid today".  
- **UI:** "AI Scout Report" panel at the top of Transfer Gossip, with the AIBadge, each item's headline, blurb, confidence chip and source links. Footer: "AI-written from the sources listed. Rumours, not confirmed news."  
- **Morning briefing (optional, Settings toggle):** a five-line "Assistant Manager's briefing" at the top of the Inbox, summarising the top stories since the last edition for the active club, with the same grounding and validation rules.  
  
---  
  
## 8. Refresh, background work and notifications  
  
- **Pipeline (one async function, testable with mocks):** download the current-season match files for each followed league, the Champions League and the relevant domestic cups, plus any club calendars → parse → match club names → save matches → compute tables → fetch enabled feeds for followed teams and leagues → parse → classify → match teams → de-duplicate → save → AI Scout Reports (if AI is available) → widget reload → "edition ready" notification.  
- Pull-to-refresh runs the same pipeline; the AI step runs only if the last digest is more than 3 hours old or the user taps "Ask the scout".  
- `BGAppRefreshTask` scheduled for the user's two refresh times (iOS decides the real time; treat them as "no earlier than").  
- Offline: show cached items with a yellow "Offline: showing last edition" bar.  
- Notifications (each toggleable): edition ready ("Evening edition: 14 new stories for your clubs"); matchday (3 hours before a followed club's kick-off); result in ("Liverpool 2-1 Leeds", when the match file updates); big rumour (a Scout Report item rated "Strong" about the primary club).  
  
---  
  
## 9. Widgets  
  
- **Next Match** (small): the primary club's next fixture with date, time and today's league position.  
- **Latest Headline** (small and medium): the newest story for the primary club, in the game style, themed to the club's colours.  
- **Scout Report** (medium): the top two AI Scout items with confidence chips, or the top two gossip headlines if AI isn't available.  
  
---  
  
## 10. Project structure  
  
```  
Manager0001/  
 App/ Manager0001App.swift, AppState.swift, ShellView.swift  
 Design/ CMColors.swift, BevelButton.swift, Panel.swift, SectionBar.swift,  
 ClubHeader.swift, ClubBadge.swift, AIBadge.swift, ConfidenceChip.swift,  
 ScanlineOverlay.swift, Contrast.swift  
 Models/ League.swift, Team.swift, Feed.swift, NewsItem.swift, Match.swift, TableRow.swift, AIDigest.swift  
 Data/ MatchFileSource.swift, MatchFileParser.swift, ClubCalendarSource.swift, ICSParser.swift, MatchMerger.swift, SeasonResolver.swift, TableCalculator.swift,  
 FeedFetcher.swift, FeedParser.swift, FeedCatalogue.swift,  
 GossipClassifier.swift, TeamMatcher.swift, Deduper.swift,  
 RefreshPipeline.swift, RefreshScheduler.swift, Keychain.swift  
 AI/ AIProvider.swift, AIRouter.swift, AIAvailability.swift,  
 AppleOnDeviceProvider.swift, AnthropicProvider.swift, OpenAIProvider.swift,  
 GeminiProvider.swift, OpenAICompatibleProvider.swift,  
 AIUsageMeter.swift, ScoutReportService.swift, BriefingService.swift,  
 TranslateService.swift, Prompts.swift  
 Features/  
 Onboarding/ LeaguePickerView.swift, TeamPickerView.swift  
 Inbox/ InboxView.swift, MessageDetailView.swift, BriefingPanel.swift  
 Gossip/ GossipView.swift, ScoutReportPanel.swift  
 LeagueNews/ LeagueNewsView.swift  
 Fixtures/ FixturesView.swift, NextMatchPanel.swift  
 Results/ ResultsView.swift, FormStrip.swift  
 Tables/ LeagueTablesView.swift, ClubSeasonSheet.swift  
 Sources/ SourcesView.swift, AddFeedView.swift  
 Settings/ SettingsView.swift, AISettingsView.swift, TeamColoursView.swift  
 Widget/ NextMatchWidget.swift, HeadlineWidget.swift, ScoutReportWidget.swift  
 Resources/ Teams.json, Feeds.json, PointsAdjustments.json, SampleData.json  
Tests/  
 MatchFileParserTests.swift (league, group/league phase, two-legged ties, extra time, penalties), ICSParserTests.swift, MatchMergerTests.swift, SeasonResolverTests.swift, TableCalculatorTests.swift (incl. each league's tie-breakers and adjustments),  
 FeedParserTests.swift (RSS 2.0 and Atom fixtures), GossipClassifierTests.swift,  
 TeamMatcherTests.swift, DeduperTests.swift, ScoutReportValidationTests.swift,  
 AIRouterTests.swift (mocked availability states), ContrastTests.swift,  
 RefreshPipelineTests.swift (mocked feeds and AI)  
```  
  
---  
  
## 11. The build (single phase, all features)  
  
Build everything below in one pass, in this order:  
  
1. **Project setup:** XcodeGen `project.yml`, app + widget targets, iOS 17, git-ignored `Config.xcconfig`.  
2. **Design system:** every component in section 4, each with a SwiftUI preview, plus a `DesignGallery` debug screen showing them all together for side-by-side comparison with the reference screenshots.  
3. **Models and resources:** SwiftData models, `Teams.json` (all current top-five-league clubs with colours, aliases and the Appendix A classic names), `Feeds.json` (after verifying each candidate in section 6), `SampleData.json`.  
4. **Data layer:** match file source and parser for league, Champions League and cup files, club calendar (ICS) source and merger, season resolver, table calculator with each league's tie-breakers and points adjustments; news feed fetcher with conditional requests, RSS/Atom parser, classifier, team matcher, de-duper.  
5. **Onboarding:** league picker → team picker (multi-select, search, grouped by league) → primary club → optional AI setup, with "Skip, use sample data".  
6. **Shell:** top bar with club switcher, club header, bottom strip, Continue button, offline bar.  
7. **Screens:** Inbox (with reader and Translate), Transfer Gossip, League News, Fixtures, Results, League Tables, Sources (status, toggles, add feed), all with filters and empty states.  
8. **AI layer:** on-device provider and availability handling, four cloud providers, AIRouter, AI settings, usage meter and cap.  
9. **AI features:** Scout Report, optional morning briefing, on-demand translation.  
10. **Refresh pipeline and background:** full pipeline, `BGAppRefreshTask`, notifications.  
11. **Widgets:** Next Match, Latest Headline and Scout Report.  
12. **Settings:** teams and leagues, team colours, refresh times, notification toggles, AI settings, scanline toggle, reset app data.  
13. **Tests:** everything listed in section 10 passing.  
14. **App icon:** generic navy bevel tile with a white "00/01" and a small football, no crests.  
  
### Acceptance checklist  
  
- [ ] Builds and runs on the iOS 17 simulator (iPhone 15, iPhone SE) and iPad without clipping.  
- [ ] Looks like Championship Manager 00/01 at a glance: game window chrome, bevel buttons, square corners, club-coloured title bars, dense tables, yellow selection, Continue button and status bar on every screen.  
- [ ] No stock iOS chrome is visible in the main UI: no system navigation or tab bars, inset lists, toggles, segmented controls, system alerts, menus or SF Symbols.  
- [ ] Match data comes only from the open static files: no API keys and no match data API services.  
- [ ] Only the current season's fixtures, results and tables appear; no earlier seasons are downloaded or shown.  
- [ ] Fixtures and results include Champions League and domestic cup matches with competition tags; two-legged ties show aggregates and shoot-outs show penalty scores.  
- [ ] Any competition with no open data shows the "no open data found" note instead of silently missing.  
- [ ] Fixtures open at "Today" with past scores above and upcoming kick-offs below; Results show form strips; Tables match each league's tie-breakers (tested) and show today's positions.  
- [ ] Any club name in the match files that can't be matched shows on the Sources screen.  
- [ ] A user following Liverpool, Real Madrid and Inter sees news from English, Spanish and Italian feeds, correctly tagged to each club.  
- [ ] The picker goes league first, then clubs; favourites are capped at 5 with the message box; switching club changes the header colours, badge, filters and default table.  
- [ ] Every club is grouped and labelled by today's league; no 2001/02 divisions or positions appear anywhere.  
- [ ] Classic names show by default across headers, filters, widgets and AI output; the toggle switches everything to modern names; clubs not in the classic database show "NEW".  
- [ ] Every news and gossip item shows its source and opens the original link; no article bodies are stored.  
- [ ] The Sources screen shows each feed's status, and a user-added feed works.  
- [ ] On an Apple Intelligence device with no key, the Scout Report runs on-device and is labelled "AI · on-device".  
- [ ] On iOS 17 or an ineligible device, the app runs and Settings shows the right status message.  
- [ ] With a valid cloud key, AI features work; with an invalid key, a clear error appears.  
- [ ] Scout Report items with links not in the input are discarded (tested).  
- [ ] Keys are only in the Keychain (nothing in UserDefaults, logs or SwiftData).  
- [ ] Background refresh is registered; pull-to-refresh updates the edition time.  
  
---  
  
## 12. Instructions for Claude Code  
  
- Verify current docs and terms (Apple Foundation Models, Anthropic, OpenAI, Gemini, the openfootball files in section 6b, and every feed in section 6) before coding against them. Don't rely on memory for endpoints, model names or feed URLs.  
- Keep views small and previewable; put logic in services with unit tests and mocks.  
- Accessibility: VoiceOver labels for chips and badges, messages read as "Unread. Liverpool. Iraola rues worst half. From Sky Sports, 2 hours ago.", 44 pt tap targets, Dynamic Type.  
- When the build is done, stop once and report: what's complete, what's stubbed, which feeds were verified or dropped and why, which current-season league, Champions League and cup files were found (and how fresh they are), which clubs need a calendar URL, and the decisions needed from me.  
  
## 13. Open decisions for me  
  
1. Final app name before any public release.  
2. Personal use (TestFlight) or App Store? App Store use needs a stricter check of each feed's terms.  
3. Default AI provider and model to suggest when on-device AI isn't available.  
4. Which non-English sources to switch on by default for La Liga, Serie A, Bundesliga and Ligue 1 clubs.  
5. Confirm the classic names in Appendix A, ideally against an original 2001/02 data file.  
  
---  
  
## Appendix A: Classic 2001/02 team names  
  
The 2001/02 game used real, licensed club names, so most clubs map one-to-one. The differences are the game's short forms and spellings. **Only the names are taken from 2001/02.** Clubs are grouped by the league they play in today (2026/27 members, from current standings, December 2026), and the app always uses today's league for every club.  
  
**Accuracy note:** these are best recollections of the game's naming, not checked against the original data files. Claude Code: put them in `Teams.json` as listed, and flag in the final report that they need confirming. The user can edit any classic name in Settings.  
  
Classic name key: a name in the table is used as listed. **(unsure)** means the club may not have been in the 2001/02 database; use the name shown but flag it for checking. **NEW** means the club wasn't in the 2001/02 database (`inClassicDatabase = false`), so show the modern name with the "NEW" tag.  
  
### Premier League  
  
| Modern name | Classic name (short) | Classic long name |  
|---|---|---|---|  
| Arsenal | Arsenal | Arsenal |  
| Manchester City | Man City | Manchester City |  
| Liverpool | Liverpool | Liverpool |  
| Brighton & Hove Albion | Brighton | Brighton & Hove Albion |  
| Leeds United | Leeds | Leeds United |  
| Brentford | Brentford | Brentford |  
| Chelsea | Chelsea | Chelsea |  
| AFC Bournemouth | Bournemouth | AFC Bournemouth |  
| Hull City | Hull | Hull City |  
| Tottenham Hotspur | Tottenham | Tottenham Hotspur |  
| Aston Villa | Aston Villa | Aston Villa |  
| Newcastle United | Newcastle | Newcastle United |  
| Everton | Everton | Everton |  
| Coventry City | Coventry | Coventry City |  
| Nottingham Forest | Nott'm Forest | Nottingham Forest |  
| Fulham | Fulham | Fulham |  
| Ipswich Town | Ipswich | Ipswich Town |  
| Sunderland | Sunderland | Sunderland |  
| Manchester United | Man Utd | Manchester United |  
| Crystal Palace | Crystal Palace | Crystal Palace |  
  
### La Liga  
  
| Modern name | Classic name (short) | Classic long name |  
|---|---|---|---|  
| FC Barcelona | Barcelona | FC Barcelona |  
| Real Madrid | Real Madrid | Real Madrid |  
| Atlético Madrid | Atlético Madrid | Club Atlético de Madrid |  
| Real Betis | Betis | Real Betis |  
| Sevilla | Sevilla | Sevilla FC |  
| Athletic Club | Athletic Bilbao | Athletic Club de Bilbao |  
| Real Sociedad | Real Sociedad | Real Sociedad |  
| Villarreal | Villarreal | Villarreal CF |  
| Deportivo Alavés | Alavés | Deportivo Alavés |  
| Racing Santander | Racing Santander | Real Racing Club |  
| Osasuna | Osasuna | CA Osasuna |  
| Deportivo La Coruña | Deportivo | RC Deportivo de La Coruña |  
| Rayo Vallecano | Rayo Vallecano | Rayo Vallecano |  
| Espanyol | Espanyol | RCD Espanyol |  
| Valencia | Valencia | Valencia CF |  
| Celta Vigo | Celta Vigo | RC Celta de Vigo |  
| Getafe | Getafe (unsure) | Getafe CF |  
| Levante | Levante | Levante UD |  
| Elche | Elche | Elche CF |  
| Málaga | Málaga | Málaga CF |  
  
### Serie A  
  
| Modern name | Classic name (short) | Classic long name |  
|---|---|---|---|  
| Lazio | Lazio | SS Lazio |  
| Roma | Roma | AS Roma |  
| Inter | Inter | Internazionale |  
| AC Milan | Milan | AC Milan |  
| Como | Como | Calcio Como |  
| Frosinone | NEW | NEW |  
| Juventus | Juventus | Juventus |  
| Bologna | Bologna | Bologna FC |  
| Napoli | Napoli | SSC Napoli |  
| Atalanta | Atalanta | Atalanta BC |  
| Genoa | Genoa | Genoa CFC |  
| Cagliari | Cagliari | Cagliari Calcio |  
| Torino | Torino | Torino Calcio |  
| Monza | Monza (unsure) | AC Monza |  
| Lecce | Lecce | US Lecce |  
| Fiorentina | Fiorentina | ACF Fiorentina |  
| Venezia | Venezia | AC Venezia |  
| Sassuolo | NEW | NEW |  
| Udinese | Udinese | Udinese Calcio |  
| Parma | Parma | Parma AC |  
  
### Bundesliga  
  
| Modern name | Classic name (short) | Classic long name |  
|---|---|---|---|  
| Borussia Dortmund | Dortmund | Borussia Dortmund |  
| Bayern Munich | Bayern München | FC Bayern München |  
| Bayer Leverkusen | Leverkusen | Bayer 04 Leverkusen |  
| SC Freiburg | Freiburg | SC Freiburg |  
| RB Leipzig | NEW | NEW |  
| Werder Bremen | Werder Bremen | SV Werder Bremen |  
| Eintracht Frankfurt | Eintracht Frankfurt | Eintracht Frankfurt |  
| FC Augsburg | Augsburg (unsure) | FC Augsburg |  
| Mainz 05 | Mainz | 1. FSV Mainz 05 |  
| SV Elversberg | NEW | NEW |  
| Hamburger SV | Hamburg | Hamburger SV |  
| VfB Stuttgart | Stuttgart | VfB Stuttgart |  
| 1. FC Köln | Köln | 1. FC Köln |  
| SC Paderborn 07 | Paderborn (unsure) | SC Paderborn 07 |  
| TSG Hoffenheim | NEW | NEW |  
| Schalke 04 | Schalke | FC Schalke 04 |  
| Union Berlin | Union Berlin | 1. FC Union Berlin |  
| Borussia Mönchengladbach | M'gladbach | Borussia Mönchengladbach |  
  
### Ligue 1  
  
| Modern name | Classic name (short) | Classic long name |  
|---|---|---|---|  
| Paris Saint-Germain | Paris SG | Paris Saint-Germain |  
| Marseille | Marseille | Olympique de Marseille |  
| Paris FC | NEW | NEW |  
| Lyon | Lyon | Olympique Lyonnais |  
| Monaco | Monaco | AS Monaco |  
| Lille | Lille | Lille OSC |  
| Brest | NEW | NEW |  
| Nice | Nice | OGC Nice |  
| Rennes | Rennes | Stade Rennais |  
| Lorient | Lorient | FC Lorient |  
| Lens | Lens | RC Lens |  
| Toulouse | Toulouse (unsure) | Toulouse FC |  
| Le Mans | Le Mans | Le Mans UC 72 |  
| Strasbourg | Strasbourg | RC Strasbourg |  
| Auxerre | Auxerre | AJ Auxerre |  
| Troyes | Troyes | ESTAC Troyes |  
| Angers | Angers (unsure) | Angers SCO |  
| Le Havre | Le Havre | Le Havre AC |  
  
When clubs are promoted or relegated, update each club's `leagueCode` to its current league and add new arrivals to `Teams.json` with their classic names (or "NEW"). Keep relegated clubs in the file so news still works for users who follow them. League membership always follows today's season, never 2001/02.  