# ODBC-uppspretta

Tengistrengir mega vera allt að **1000 stafir**, þar á meðal stafir utan ASCII. Við styttri uppfærslu eða eyðingu eru allir eldri dulkóðaðir hlutar fjarlægðir.

Kerfisstjórar stilla tengingu og lesmörk uppsprettu hér. Opnaðu síðuna **Bifröst** og veldu **Uppsetning Bifröst ODBC**. Veldu síðan **Nýtt** eða opnaðu færslu.

| Reitur eða hópur | Notkun |
| --- | --- |
| Kóði og Lýsing | Innri auðkenning og lýsing án leyndarmála, til dæmis `DEMO-ODBC`. |
| Tilgangur | Lestur (sjálfgefið) eða Skrif. Valinn þegar uppsprettan er stofnuð og ekki er hægt að breyta því síðar. Skrifuppspretta birtist ekki í `ODBC.Source.List` og öll lestrarskilaboð hafna henni. |
| Flutningsleið | Veldu Relay fyrir staðbundna miðlarann. |
| Relay-tenging | Veldu fyrirliggjandi [relay-tengingu](odbc-relay-connection.md). |
| Blob-gámur | Valkvæður [Azure-gámur](odbc-blob-container.md) fyrir stór gögn í flutningi; stilltu sama gám í þjónustunni. |
| Heiti rekils / gagnagrunnskerfis | Skrifvarið auðkenni úr síðustu tengiprófun. |
| Greining gagnagrunns | Skrifvarin tegund gagnagrunns, röðun, stafasett, útgáfa kerfis, hlutverk, fyrirtæki og greiningartími. Breytt tenging ógildir vistuð gildi; endurnýjaðu með tengiprófun. |
| Eingöngu lestur | Virkt sjálfgefið. Hafnar AL-skrifum. Á uppsprettu með tilganginn lestur leyfir það ekki skrif gervigreindar þótt hakið sé tekið af; skrif fara aðeins um útgefna vörpun á skrifuppsprettu. |
| Skrif virk | Sjálfgefið óvirkt. Aðeins fyrir skrifuppsprettu: aðeins notandi með `BIFROST ODBCAdm ori` getur virkjað það, í vefbiðlaranum. Skrifuppsprettan þarf gagnagrunnsalias og getur ekki notað tengistreng sem er geymdur í Business Central. Breyting á gagnagrunnsalias, relay-tengingu eða flutningsleið slekkur á því. Aðstoðarmenn skrifa þá aðeins í uppsprettuna um útgefna skrifvörpun. |
| Bið eftir útkomu (mín.) | Jákvætt gildi, sjálfgefið 15. Aðeins fyrir skrifuppsprettu. Eftir bunka sem fékk ekkert svar eru engar aðrar línur sendar í sömu ytri töflu í þessar mínútur og aldrei skemur en tímamörkin að viðbættri einni mínútu. Þetta er varúðarráðstöfun en sannar ekki að fyrri tilrauninni sé lokið: styttri bið, eða hærra gildi á `MaxRequestAgeMinutes` á miðlaranum, getur orðið til þess að eldra gildi skrifist yfir nýrra. Hækkaðu gildið ef `MaxRequestAgeMinutes` er hækkað. |
| Læst | Hindrar notkun uppsprettunnar. |
| Hámark lína | Jákvætt gildi, sjálfgefið 10.000. Meðfylgjandi miðlari skilar einnig mest 10.000 línum. |
| Tímamörk (sek.) | Jákvætt gildi, sjálfgefið 60. Meðfylgjandi miðlari fer ekki yfir 60 sekúndur. |
| Hámark beinnar niðurstöðu (KB) | 1–15.360, sjálfgefið 1.024. Stærri svör eru vistuð í Blob Staging í Foundation og skila tilvísun. |
| Tengistrengur til | Sýnir hvort tengistrengur er vistaður, ekki gildið eða hvort það sé rétt. |
| Gagnagrunnsalias | Alias sem er stillt á Local SQL Agent 1.0.53 eða nýrri. Þegar það er stillt nefnir innsiglaði v2-farmurinn aliasið og tengistrengurinn er ekki notaður. Þegar það er autt fer vistaði tengistrengurinn sem `connectionString` inni í sama innsiglaða farmi. Báðar gerðir þurfa dulkóðunarlykil miðlara (aðgerðin **Setja dulkóðunarlykil miðlara**): `Encryption:Key` frá miðlaranum (16, 24 eða 32 stafir, notað sem UTF-8 bæti). Sannreyning gefur skýra villu ef lykilinn vantar eða lengd hans er röng. |

## Aðgerðir

- **Setja tengistreng**: vistaðu `<odbc-connection>` í [leynireitnum](odbc-secret-entry.md). Gildið verður að samsvara samþykktri tengingu þjónustunnar nákvæmlega.
  Strengur með `Driver=`, `DSN=` eða `FileDSN=` er opnaður með þeim ODBC-rekli á vél miðlarans (PostgreSQL, SQL Server og fleiri). Strengur án þeirra er lesinn sem SQL Server-tengistrengur (SqlClient).
- **Setja dulkóðunarlykil miðlara**: vistaðu `Encryption:Key` miðlarans í sama glugga. Allar uppsprettur þurfa hann.
- **Sannreyna uppsetningu**: athugar að uppspretta sé ekki læst og nauðsynlegar tengistillingar og leyndarmál séu til staðar, þar með talið leyndarmál valins blob-gáms. Þegar þessar staðbundnu athuganir standast keyrir hún tengiprófun (skilaboðagerðina `ODBC.Source.Test`) í gegnum staðbundna miðlarann og Foundation Dispatcher og fyllir út reitina í Greiningu gagnagrunns á opnu spjaldi. Ef staðbundin athugun mistekst er ekkert sent. Ef tengiprófun mistekst birtist aðeins örugg greining. Lágmarksútgáfa miðlara er Local SQL Agent 1.0.53; eldri miðlarar eru ekki studdir.

Næst: fylgdu [uppsetningarleiðbeiningunni](../../docs/is-is/setup.md) fyrir örugga tengiprófun. Sjá [Úrræðaleit](../../docs/is-is/troubleshooting.md) ef sannprófun eða lestur mistekst.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).

Allar uppsprettur, með gagnagrunnsalias eða tengistreng, þurfa Local SQL Agent 1.0.53 eða nýrri. Uppspretta með tengistreng sendir hann aðeins sem `connectionString` inni í innsiglaða v2-farminum; ekkert um tenginguna fer út fyrir innsiglið og eldri reiturinn `dbConnectionString` er aldrei sendur. Hver beiðni innsiglar aðgerðina, readOnly (true fyrir allan lestur), línuhámarkið, tímamörkin, fyrirspurnarbreytur, blobDecoding og hlutasíu skemans inni í v2-umslaginu, svo miðlarinn framfylgir sömu reglum og fyrir aðrar uppsprettur. Eldri miðlari hunsar innsigluðu reglurnar: Business Central hafnar þá svari hans og geymir engar línur. Execute er aðeins í boði fyrir AL-kóða á uppsprettu sem er ekki Read Only.

## Stafasett texta-BLOB

Fyrir NAV/BC-texta-BLOB ræður UTF-8 eða UTF-16LE/BE-bætaraðarmerki (BOM) og er fjarlægt. Annars gengur `codePage` dálks framar `codePage` fyrirspurnar. Án beggja stillinga notar hvert gildi strangt UTF-8 ef gilt, annars MS-DOS 850, sem er sjálfgefið fyrir NAV/BC-textastrauma. Stafasett röðunar uppsprettu er aðeins lýsigagn. BinaryWriter-athugasemdir nota áfram UTF-8.

Windows-texti þarf tiltekið stafasett 1252. Bætin ein geta ekki greint áreiðanlega á milli 1252 og 850: án þeirrar stillingar eru Windows-bæti sem eru ekki gilt UTF-8 afkóðuð sem 850. Þessi listed-stilling les Windows-dálk við hlið dálks sem notar sjálfgefið UTF-8/850:

```json
{"mode":"listed","columns":{"Description":{"format":"text","codePage":1252},"LegacyText":"text","Note":"binarywriter-text"}}
```

Fyrri sniðstrengur dálks er áfram gildur. Hlutir mega aðeins hafa `format` og valfrjálst `codePage` (heiltala 1–65535 sem miðlarinn styður). `encoding` sýnir stafasettið sem var notað fyrir hvern reit, t.d. `nav-compressed+codepage-850`, `utf8` eða `utf16le`. Óskráðir dálkar í listed-ham haldast óbreyttir.

Blob-villur sýna örugga ástæðu þegar aðgangi er hafnað (401/403), gámur eða svar vantar (404), tenging næst ekki eða önnur flutningsvilla verður, ásamt næsta skrefi. HTTP-staða og þekktir villukóðar geymslu birtast þegar þau eru tiltæk; auðkenni geymslu og svartextar þjónustunnar eru falin. Sjá [Úrræðaleit](../../docs/is-is/troubleshooting.md).
