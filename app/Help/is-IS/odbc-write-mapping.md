# ODBC-skrifvörpun

Spjaldið varpar einni Business Central-töflu í eina SQL Server-töflu.

1. Veldu upprunatöflu og stilltu töfluafmörkun ef aðeins má senda sumar færslur.
2. Veldu skrifuppsprettu: [ODBC-uppsprettu](odbc-source.md) með tilganginn Skrif og gagnagrunnsalias. Veldu síðan ytri töfluna.
3. Veldu dálk keyrslukennis (uniqueidentifier) og dálk bunkanúmers (int). Ytri taflan verður að hafa báða. Kerfið fyllir þá út og notar þá síðar til að sjá hvort bunki skilaði sér.
4. Bættu við línu fyrir hvern reit, veldu ytri dálk hans og merktu lykilinn.
5. Veldu **Athuga vörpun**.

| Reitur | Notkun |
| --- | --- |
| Staða | Drög eða Útgefin. Allar breytingar setja vörpunina aftur í drög. Það gerir líka nýtt gagnagrunnsalias, ný relay-tenging eða ný flutningsleið á uppsprettunni. |
| Töfluafmörkun | Hvaða færslur má senda. Autt þýðir allar. Veldu **Stilla töfluafmörkun** til að breyta henni. |
| Hámark lína | Mesti fjöldi lína í einni keyrslu: 1 til 1.000. |
| Línur í bunka | Hve margar línur fara í einn bunka. Sjálfgefið er 100. |
| Lykill | Lykildálkarnir verða að vera nákvæmlega dálkar eins einkvæms vísis og enginn þeirra má leyfa NULL. |
| Má afmarka | Kallandi má þrengja valið með afmörkun á þessum reit. |
| Ytri gagnagerð | Gerðin sem **Athuga vörpun** las síðast. |

## Athuga vörpun

Athugunin les kerfisskrá ytri gagnagrunnsins og telur upp í einu allt sem þarf að laga. Hún skrifar ekkert þar. Hún segir til dæmis frá:

- dálki keyrslukennis eða bunkanúmers sem vantar eða er af rangri gerð
- nauðsynlegum dálki sem er ekki varpað og hefur ekkert sjálfgildi
- reit sem passar ekki í dálkinn sinn eða dálki sem SQL Server fyllir sjálfur út
- reiknuðum reitum, BLOB- og miðlareitum, og töflum og reitum sem Bifröst leyfir skeytum ekki að lesa

Ekki þarf að laga athugasemd um stafasett: sumir stafir geta glatast í char- eða varchar-dálki.

Ef textinn segir að ekki hafi verið hægt að athuga ytri töfluna var kerfisskráin ekki lesin. Athugaðu þá [uppsprettuna](odbc-source.md) fyrst með **Sannreyna uppsetningu**. Ljúktu uppsetningarham Bifröst áður en þú keyrir athugunina.

## SQL-forskoðun

Þegar **Athuga vörpun** hefur lesið gagnagerðir allra reita sýnir spjaldið setninguna fyrir eina línu. Hvert `?` stendur fyrir eitt gildi; gildin sjálf eru aldrei sýnd.

## Hvernig gildi eru skrifuð

- Dagsetning með tíma er alltaf skrifuð í UTC, líka í datetime2-dálk.
- Tóm dagsetning eða tómur tími verður NULL. Tómur texti helst tómur texti.
- Gildi sem dálkurinn myndi námunda eða stytta er hafnað og sömuleiðis lokunardagsetningu. Engu er breytt á leiðinni.

Veldu **Gefa út** þegar Athuga vörpun finnur ekkert sem þarf að laga. Aðeins ODBC-kerfisstjóri getur gefið út, í vefbiðlaranum. Notendur með `BIFROST ODBCWrt ori` keyra þá vörpunina með `ODBC.Write.Preview` og `ODBC.Write.Run`.
