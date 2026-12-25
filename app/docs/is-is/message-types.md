---
title: ODBC-lesaðgerðir
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: is-is
---

# ODBC-lesaðgerðir

Samþættingaraðilar nota þessar aðgerðir til að finna uppsettar uppsprettur og lesa gögn þeirra. Þetta yfirlit er aðeins í kóðageymslu forritsins og er ekki efni fyrir opinbera vefinn. Lestu gildandi skilgreiningu í **Bifrost Message Types**, með uppgötvunartólum MCP eða með `Help.MessageTypes.Get` og `Help.Implementation.Get`. Uppsetta forritið er heimildin fyrir stikum, dæmum og villum; þessi síða útskýrir hvenær nota á hverja aðgerð.

| Skilaboðategund | Tilgangur og notkun |
| --- | --- |
| `ODBC.Source.List` | Sýnir kóða og lýsingar uppsettra uppspretta, hvort þær séu læstar eða eingöngu til lestrar og vistuð opinber auðkenni rekils og gagnagrunns. Notaðu hana til að velja uppsprettu. Læstar uppsprettur sjást en ekki er hægt að kalla á þær. Tengistrengir, DSN, upplýsingar um relay/blob og lyklar eru ekki birt. |
| `ODBC.Source.Test` | Tengist í gegnum staðbundna miðlarann, skilar auðkenni rekils og gagnagrunnskerfis ásamt mældum tíma og endurnýjar vistaða gagnagrunnsgreiningu. Notaðu hana eftir uppsetningu eða breytingu á tengingu. Þetta er raunveruleg tengiprófun, ólíkt staðbundnu aðgerðinni Sannreyna uppsetningu á spjaldi uppsprettu. |
| `ODBC.Schema.Get` | Les töflur og sýnir ásamt dálkum, þar á meðal heiti, tegundir og hvort null sé leyft, með upplýsingum um SQL-mállýsku gagnagrunns. Notaðu hana áður en SQL er samið; valkvæð afmörkun takmarkar lýsigagnabeiðnina. |
| `ODBC.Query.Run` | Keyrir eina SELECT-fyrirspurn með stikum í röð og takmörkuðum línufjölda. Skilar dálkum og gildum með gagnategundum eða tilvísun í Blob Staging í Foundation. Notaðu hana til lestrar eftir að uppspretta og lýsigögn hafa verið skoðuð. Hún getur skilað NAV/BC-auðkenni og afkóðað studda BLOB-reiti. |

## Lýsigögn flutnings

`ODBC.Query.Run` og `ODBC.Schema.Get` skila `responseTransport` (`inline` eða `blob`) og `blobCleanup` (`none`, `deleted` eða `failed`). Þessi föstu gildi lýsa svarsleið miðlarans og hreinsun tímabundinna blob-gagna í flutningi, án skráarauðkenna, blob-heita, vefslóða eða reikninga. Þau nota sömu lýsigögn kalls og fjarmælingar og `OnCallCompleted`. Misheppnuð eyðing skilar áfram skilgreindri villu með `blobCleanup=failed`. Fyrirspurnarsvör innihalda báða reiti þótt niðurstaðan sé vistuð: `responseTransport` lýsir mótteknu svari en `staged` lýsir afhendingu niðurstöðunnar úr BC. Þegar lestur mistekst áður en niðurstaða skilar sér bæta sömu svör við `failureStage`: `relaySend`, `relayStatus`, `replyUnreadable`, `agentError`, `agentVersion`, `invalidResponse` eða `bcProcessing`. `relayStatus` skilar einnig `failureHttpStatus`, aðeins HTTP-stöðutölunni. `error` og `nextStep` haldast óbreytt. Engum texta frá miðlara, relay-svari, SQL, vefslóð, skráarauðkenni eða leyndarmáli er bætt við.

## Lesa með öruggum hætti

Notaðu `?`-færibreytur fyrir gildi og skeyttu aldrei inntaki inn í SQL. `ODBC.Query.Run` skrifar aldrei, heldur ekki á uppsprettu sem leyfir AL-skrif, og gagnagrunnsheimildir eiga að tryggja lesaðgang á lesuppsprettum. Skrif nota útgefna skrifvörpun, sjá [Skrif](#skrif).

Fyrirspurnaraðgerðin hafnar mörgum skipunum, athugasemdum og skrif-, DDL- og EXEC-skipunum utan gæsalappa. Tóm niðurstaða inniheldur samt lýsigögn dálka. Athugaðu `truncated` þegar niðurstöður ná hámarki; beiðni um fleiri línur en stillt hámark mistekst í stað þess að hækka mörkin. Takmarkanir rekils, stærðarmörk og tímamörk gilda einnig.

## Meðhöndla stórar niðurstöður og NAV/BC BLOB-gögn

Local SQL Agent tekur við um 8 MiB í hverju svari, hvort sem svarið er beint eða um Blob. Þetta er svarhámark miðlarans, ekki tryggður línufjöldi. Stærri niðurstöðu er hafnað með `LimitExceeded` (HTTP 413, `failureStage` `relayStatus`, `failureHttpStatus` 413). Til að halda þig innan þess skaltu lækka `maxRows`, velja færri eða styttri dálka eða skipta lestrinum í síður; fyrir `ODBC.Schema.Get` skaltu þrengja `objectFilter`. Niðurstöðu sem er of stór til að leita í að leyndarmáli sem eldri útgáfa vistaði sem SecretText (gengislykill, Blob-auðkenni eða tengistrengur vistaður fyrir Bifrost ODBC 28.0.0) er hafnað með `LimitExceeded` á `sql`; skilaboðin nefna þá orsök og næsta skref telur upp hvert spjald þar sem vista þarf leyndarmálið aftur: ODBC Relay Connection, ODBC Blob Container, ODBC Source.

Bein niðurstaða er sjálfgefin. Þegar sérstaklega er óskað eftir vistun, eða bein niðurstaða fer yfir hámark uppsprettunnar, eru JSON-gögn vistuð í Blob Staging í Foundation og `stagingId` skilað; línurnar fylgja þá ekki einnig beint með svarinu. Notaðu uppsettar aðgerðir fyrir vistuð gögn samkvæmt lifandi hjálp til að vinna með tilvísunina. Vistun fer ekki fram hjá stærðarmörkum staðbundna miðlarans eða Foundation.

Með vistuðu úttaki getur þú valið `format`. `json` (sjálfgefið) vistar niðurstöðuna sem `{columns, rows}`. `raw` með `contentType` `json`, `xml` eða `csv` vistar eina textadálk `FOR JSON`-, `FOR XML`- eða `STRING_AGG`-fyrirspurnar bæti fyrir bæti: allar línur eru samskeyttar í röð niðurstöðunnar sem UTF-8, án viðbóta, og vistunarlínan fær samsvarandi efnistegund. `csv` skrifar línurnar sem RFC 4180 CSV með hauslínu. Sendu `failOnTruncate: true` þegar hlutaniðurstaða má aldrei vistast: ef línum var sleppt mistekst kallið með `LimitExceeded` og ekkert er vistað. Hámörk í hverju kalli eru óbreytt: um 4 MiB af línum frá miðlaranum, 25 MB vistað og línuhámark uppsprettu.

Á greindum NAV/BC-uppsprettum er sjálfvirk afkóðun valin þegar valkostum fyrir BLOB-afkóðun er sleppt. Aðrir gagnagrunnar halda hráum gildum. Slökktu sérstaklega á afkóðun til að halda hráu Base64 eða veldu þekkta dálka og rétt texta- eða tvíundarsnið. Eldri NAV-texti getur þurft tilgreint OEM/ANSI-stafasett; ekki giska út frá útliti fárra stafa. Eldri miðlarar geta tilkynnt að afkóðun sé ekki studd; skoðaðu stöðuna áður en þú gerir ráð fyrir að gildi hafi verið afkóðað.

Fyrir NAV/BC-texta-BLOB ræður UTF-8 eða UTF-16LE/BE-bætaraðarmerki (BOM) og er fjarlægt. Annars gengur `codePage` dálks framar `codePage` fyrirspurnar. Án beggja stillinga notar hvert gildi strangt UTF-8 ef gilt, annars MS-DOS 850, sem er sjálfgefið fyrir NAV/BC-textastrauma. Stafasett röðunar uppsprettu er aðeins lýsigagn. BinaryWriter-athugasemdir nota áfram UTF-8.

Windows-texti þarf tiltekið stafasett 1252. Bætin ein geta ekki greint áreiðanlega á milli 1252 og 850: án þeirrar stillingar eru Windows-bæti sem eru ekki gilt UTF-8 afkóðuð sem 850. Þessi listed-stilling les Windows-dálk við hlið dálks sem notar sjálfgefið UTF-8/850:

```json
{"mode":"listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}
```

Fyrri sniðstrengur dálks er áfram gildur. Hlutir mega aðeins hafa `format` og valfrjálst `codePage` (heiltala 1–65535 sem miðlarinn styður). `encoding` sýnir stafasettið sem var notað fyrir hvern reit, t.d. `nav-compressed+codepage-850`, `utf8` eða `utf16le`. Óskráðir dálkar í listed-ham haldast óbreyttir.

Næst: skoðaðu gildandi skilgreiningu í **Bifrost Message Types** og byrjaðu á litlum lestri á samþykktum sýnigögnum. Notaðu [Úrræðaleit](troubleshooting.md) fyrir villur í uppsetningu og takmörkunum.

## Skrif

| Skeytategund | Hvað hún gerir |
|---|---|
| `ODBC.WriteMapping.List` | Sýnir útgefnar skrifvarpanir. |
| `ODBC.Write.Preview` | Telur það sem keyrsla myndi senda og skilar `previewId` og `rowCount`. |
| `ODBC.Write.Run` | Sendir forskoðuðu línurnar. `previewId` og `expectedCount` eru nauðsynleg. |
| `ODBC.WriteRun.Get` | Skilar keyrslunni og bunkum hennar. |
| `ODBC.WriteRun.Resume` | Gerir upp óþekkta bunka og sendir línur sem vantar. `runId` og `expectedCount` (`remainingCount`) eru nauðsynleg. |

Engin tegund tekur við SQL, töflu eða dálki og engin eyðir. `status` er Success eða Error; `runStatus` er Previewed, Running, Completed, Unknown eða Failed. Aðeins ein keyrsla í einu skrifar í ytri töflu. Keyrsla tekur mest 1.000 línur. Tegundirnar þurfa heimildasafnið `BIFROST ODBCWrt ori`.
