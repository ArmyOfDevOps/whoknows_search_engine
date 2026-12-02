# Mandatory II, ArmyOfDevOps

Gruppe: ArmyOfDevOps (Omegz, SimonGotfred, XanderKjoller)
Repo: https://github.com/ArmyOfDevOps/whoknows_search_engine

## 1. Version control

Vi har et ruleset på main der kræver pull requests med 1 approval, signed commits og CodeQL. Men alle 4 commits er pushet direkte til main fra admin kontoen, som har bypass, og CodeQL var ikke slået til før nu. Så i praksis laver vi trunk-based uden CI, tests eller review.

Jeg synes vi skal bruge GitHub Flow. Man laver en kort branch per issue og en PR som en anden reviewer, og så merger man når CI er grøn. Git Flow er for meget til 3 personer, og ren trunk-based kræver tests og CI som vi ikke har endnu.

Fordelen indtil nu er at det var hurtigt at sætte repoet op. Ulempen er at kun én af os har commits og intet er reviewet, så resten af gruppen kender ikke ændringerne.

## 2. Hvordan er vi DevOps?

Vi har planlagt hele forløbet i GitHub Issues (tests, CI/CD, Docker, deployment, monitoring og sikkerhed), og alt ligger ét sted hvor vi alle kan se det.

Men vi er ikke rigtig DevOps endnu. Intet er automatiseret eller deployet, alle 40 issues er åbne, og arbejdet ligger hos én person. Det er nok fordi vi aldrig fik fordelt opgaverne, og andre fag har fyldt meget. Næste skridt er at fjerne bypass, lave en GitHub Actions workflow og give hvert issue en ejer.

## 3. Software quality

Vi har slået CodeQL til på repoet. Den fandt 4 ting: SQL injection 3 steder i app.py, og at passwords bliver hashet med MD5.

Vi er enige i dem alle. SQL injection har vi fixet ved at bruge ? placeholders i stedet for at sætte input direkte ind i SQL strengen. MD5 har vi ladet være indtil videre, fordi de gemte passwords så ikke virker mere, og vi alligevel skal skrive appen om. Der skal vi bruge noget bedre, fx bcrypt.

CodeQL fandt dog ikke alt. Den sagde ikke noget om at SECRET_KEY står direkte i koden, eller at vi bruger Flask 0.5. Så den kan ikke stå alene.

## 4. Monitoring realization

Appen er ikke på en server endnu, så jeg kørte den lokalt med et lille script der kalder siderne og /api/search med forskellige søgninger. Det logger statuskode, svartid og antal resultater.

Svartiderne var fine (under 40 ms), men loggen viste to ting vi ikke havde set. Søgninger med apostrof, fx "don't", gav 500 fejl, og det var den samme SQL fejl som CodeQL fandt. Og alle danske søgninger gav 0 resultater, selvom der er 5 danske sider i databasen. Søgesiden sender nemlig aldrig language med, så den søger altid kun på engelsk.

Vi har lavet en sprog dropdown på søgesiden, og nu bliver de danske sider fundet. Det kunne vi ikke se på statuskoderne alene, for siden gav jo 200 OK.
