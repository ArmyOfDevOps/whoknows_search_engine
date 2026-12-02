# Mandatory I, ArmyOfDevOps

Gruppe: ArmyOfDevOps (Omegz, SimonGotfred, XanderKjoller)
Repo: https://github.com/ArmyOfDevOps/whoknows_search_engine

## 1. Dependency graph

Vi har lavet grafen i Graphviz. Den ligger i docs/dependency_graph.svg i repoet.

![Dependency graph](dependency_graph.svg)

Det man ser er at app.py gør det hele. Den har alle routes, snakker direkte med databasen og hasher passwords. Alt hænger også på meget gamle pakker (Flask 0.5, Werkzeug 0.6.1 og Jinja2 2.4). I rewritet vil vi dele det op.

## 2. Problemer med kodebasen

Sorteret efter hvor slemt det er, det værste først.

Sikkerhed:

1. SQL injection i alle queries, fordi input bliver sat direkte ind i SQL strengen. En søgning på "don't" giver fx 500 fejl.
2. SECRET_KEY er "development key" og står i koden. Med den kan man selv lave en session cookie og logge ind som hvem som helst.
3. Passwords bliver hashet med MD5 uden salt.
4. schema.sql laver en admin bruger med passwordet "password".
5. Python 2.7, Flask 0.5, Werkzeug 0.6.1 og Jinja2 2.4 er gamle og får ingen sikkerhedsopdateringer.
6. Testene kører på den rigtige database. app_tests.py sætter app.DATABASE, men appen bruger DATABASE_PATH, og init_db() dropper users tabellen. Så hvis man kører testene, bliver alle brugere slettet.
7. Ingen HTTPS. Appen kører på http port 8080.
8. Ingen CSRF beskyttelse på login og register, og logout er en GET.
9. Login siger om det er brugernavnet eller passwordet der er forkert, så man kan finde ud af hvilke brugere der findes.
10. Ingen krav til passwords, og email bliver kun tjekket for "@".

Fejl:

11. De danske sider kan ikke findes fra søgesiden, fordi den aldrig sender language med.
12. Søgeresultaterne viser result.description, men den kolonne findes ikke, så beskrivelsen er altid tom.
13. Hvis databasen mangler, kalder appen sys.exit(1) inde i en request.
14. DATABASE_PATH er relativ ("../whoknows.db"), så appen virker kun hvis man starter den fra den rigtige mappe.
15. Testene fejler på Python 3, fordi tearDown kalder self.db.unlink.
16. API'et følger ikke OpenAPI specifikationen (se del 3).

Kode og drift:

17. run_forever.sh bruger python2, skriver altid exit code 0 fordi $? kommer fra if testen, og genstarter for evigt. Der er også en ubrugt TMP variabel.
18. Søgningen er LIKE '%q%' på hele teksten uden index eller ranking, så den bliver langsom med mange sider.
19. PER_PAGE = 30 bliver aldrig brugt, så der er ingen pagination.
20. Den samme søge query står to steder, i search() og api_search().
21. Al config står i koden i stedet for i environment variabler, og der er ingen logging, kun print.

Styling:

22. layout.html mangler html, head og body tags, charset og viewport, så siden ikke virker godt på mobil.
23. Alle sider har samme titel, fordi layout.html ikke bruger title blokken.
24. Footeren ligger ikke i bunden af siden, og der står © 2009.
25. Søgeknappen er 10% bred og menuen bruger float og nowrap, så det går i stykker på små skærme. input width 85% rammer også submit knapperne.
26. Søgefeltet har ingen label, billedet på about siden har inline style, og CSS'en bruger gamle -moz og -webkit prefixes.

## 3. OpenAPI specifikation

Vi har ikke skrevet vores egen server endnu, så vi har genereret specifikationen fra den Flask kode der ligger i repoet. Vi bruger apispec, som læser routes fra Flask og en lille YAML beskrivelse i docstringen på hver route. Scriptet ligger i docs/openapi/generate_openapi.py og laver docs/openapi/openapi.json.

Når vi sammenligner med den udleverede openapi.json, er der en del forskelle:

- /api/search svarer med search_results i stedet for data, og q er ikke påkrævet.
- /api/login, /api/register og /api/logout giver HTML eller redirects, ikke JSON med statusCode og message.
- Et manglende felt giver 400 i stedet for 422.
- Vi har /about som ikke er i spec'en, og /weather og /api/weather mangler (det må de gerne indtil videre).

Det skal rettes i rewritet, og der skal spec'en genereres fra den nye kode.

## 4. Branching strategi

Vi bruger GitHub Flow. main skal altid kunne køre, og alt andet laves i en kort branch per issue, som kommer ind via en pull request. Det håndhæver vi med et ruleset på main, der kræver en PR med 1 approval, signed commits og at CodeQL går igennem, og man kan ikke force pushe.

Vi valgte det fordi vi er 3 personer med én server. Git Flow med develop og release branches er for meget til det, og vi laver ikke releases med versionsnumre. Trunk-based, hvor alle committer direkte til main, kræver gode tests og CI, og det har vi ikke endnu.

Det har ikke kørt helt rent. De første 4 commits gik direkte til main, fordi admin kontoen har bypass, og så hjælper rulesettet ikke. Fordelen er at en PR gør at de andre ser ændringerne før de kommer på main. Ulempen er at man skal vente på en review før man kan merge, og kravet om signed commits blokerede mine første PRs, fordi jeg ikke havde sat signing op på GitHub.
