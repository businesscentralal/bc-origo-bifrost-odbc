# ODBC-skrifkeyrsla

Spjaldið sýnir eina [skrifkeyrslu](odbc-write-runs.md) og bunka hennar. Allir reitir eru skrifvarðir.

Hver bunki er skráður sem Sent áður en hann fer úr Business Central. Ef svarið tapast er ekki hægt að sjá í Business Central einu hvort línurnar bárust. Þá er ytri taflan eina sönnunin.

| Staða bunka | Merking |
| --- | --- |
| Í bið | Ekki sendur enn. |
| Sent | Á leiðinni, eða lotunni lauk áður en svar barst. Meðhöndlað sem Óþekkt. |
| Staðfest | Línurnar eru í ytri töflunni. |
| Óþekkt | Ekkert svar, eða svar sem sannar ekkert. |
| Ekki skrifað | Ekkert var skrifað. Halda áfram sendir bunkann aftur. |
| Mistókst | Þrjár tilraunir án árangurs. Finndu orsökina og gerðu nýja keyrslu. |
| Árekstur | Fjöldi lína með merki þessa bunka er ekki sá fjöldi sem var sendur. Annað forrit hefur líklega breytt þeim. Berðu línurnar saman handvirkt. |

## Aðgerðir

Þú þarft `BIFROST ODBCWrt ori` fyrir báðar aðgerðirnar.

- **Athuga útkomu** telur línur allra bunka án þekktrar útkomu í ytri töflunni. Ekkert er sent. Þegar engar línur finnast er bunkinn áfram Óþekkt þar til **Bið eftir útkomu (mín.)** á [ODBC-uppsprettunni](odbc-source.md) er liðin frá sendingu, því miðlarinn getur enn verið að vinna að honum.
- **Halda áfram** athugar útkomuna fyrst. Ef bunki getur enn borist er ekkert sent. Halda áfram bíður líka þegar ekki náðist samband við Relay. Annars er spurt og síðan eru bunkar sem eru Í bið eða Ekki skrifað sendir í röð og stöðvast við þann fyrsta sem er ekki staðfestur. Bunki heldur númeri sínu og færslum og ber núverandi gildi. Línur sem höfðu þegar borist eru uppfærðar en ekki bætt við aftur.

Halda áfram er hafnað þegar vörpunin er komin með nýja útgáfu. Ef færslu hefur verið eytt eftir að keyrslan var gerð er bunkinn ekki sendur og **Ekki sent vegna** nefnir færsluna.

Keyrsla er ekki allt eða ekkert: staðfestir bunkar standa þó að síðari bunki mistakist.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).

**Halda áfram** sendir ekkert meðan uppsetningarhamur Bifröst er virkur, fyrir notanda sem má ekki lesa varpaðan eða afmarkaðan reit, eða meðan önnur keyrsla á sömu ytri töflu er í sendingu eða á bunka án þekktrar útkomu.
