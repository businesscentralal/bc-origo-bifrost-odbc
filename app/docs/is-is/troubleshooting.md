---
title: Úrræðaleit fyrir ODBC-uppsetningu og lestur
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: is-is
---

# Úrræðaleit fyrir ODBC-uppsetningu og lestur

Kerfisstjórar nota þessar athuganir þegar sannprófun uppsetningar eða lestur mistekst. Skráðu kóða uppsprettu, aðgerð og villu án leyndarmála; aldrei hengja við lykla, tengistrengi eða hrá greiningarskilaboð rekils.

| Einkenni | Athugun og næsta skref |
| --- | --- |
| Uppsetningarsíður vantar eða ekki er hægt að breyta | ODBC-síðurnar finnast ekki í leit (Alt+Q). Opnaðu þær af síðunni **Bifröst**: **Uppsetning Bifröst ODBC**, **ODBC relay-tengingar** eða **ODBC blob-gámar**. Aðgerð birtist aðeins þeim sem má opna síðu hennar. Ef hún sést ekki skaltu athuga uppsetningu og ODBC-/Foundation-heimildir. Listar eru skrifvarðir; opnaðu spjaldið til að breyta. |
| Sannreyna uppsetningu tilkynnir gildi sem vantar | Fylltu út tilgreindan reit eða vistaðu leyndarmálið með viðeigandi aðgerð. Valinn blob-gámur þarf einnig leyndarmál. Gakktu úr skugga um að uppsprettan sé ekki læst. |
| Lykill til er virkt en tenging mistekst | Vistað gildi er ekki endilega gilt. Athugaðu heiti stefna, gildistíma og Send-/Listen-heimildir án þess að birta lykla. Sannreyndu að þjónustan sé í gangi og útleiðandi umferð leyfð. |
| Rekill eða tenging er ekki tiltæk | Athugaðu 64 bita rekil og System DSN undir þjónustunotandanum, ekki innskráðum kerfisstjóra. Staðfestu að varin tenging samsvari BC nákvæmlega og lesnotandinn hafi aðeins ætlaðar heimildir. |
| Tenging breyttist og greining er tóm | Keyrðu tengiprófun til að endurnýja vistað auðkenni. Óþekkt NAV/BC-greining getur samt fylgt virkri almennri ODBC-uppsprettu. |
| Engar eða færri línur en vænst var | Lestu lýsigögn og athugaðu afmarkanir, gagnagrunn, heimildir og röð stika. Athugaðu styttingu og línuhámark. Tóm niðurstaða er gild og inniheldur samt lýsigögn dálka. |
| Beiðni er hafnað eða hún rennur út á tíma | Notaðu eina SELECT-skipun með samsvarandi einföldum stikum, án athugasemda eða aukaskipana. Minnkaðu umfang og stærð niðurstöðu. Meðfylgjandi miðlari takmarkar beiðnir við 60 sekúndur og 10.000 línur. |
| Svar inniheldur vistunartilvísun í stað lína | Óskað var eftir vistun eða niðurstaða fór yfir bein stærðarmörk. Lestu tilvísunina með uppsettum aðgerðum fyrir vistuð gögn; hærri mörk fara ekki fram hjá takmörkunum miðlara eða vistunar. |
| Aðgangi að Blob var hafnað (HTTP 401/403) | Athugaðu að vistaður aðgangslykill eða SAS-tóki samsvari auðkenningartegundinni, hafi les- og eyðingarheimildir og sé ekki útrunninn. Leiðréttu gildið með **Stilla leyndarmál** á spjaldi gámsins. |
| Blob-gámur eða svarskrá fannst ekki (HTTP 404) | Athugaðu að Business Central og miðlarinn noti sama geymslureikning og gám og að tímabundna svarskráin hafi ekki þegar verið fjarlægð. |
| Engin tenging við Blob-þjónustuna | Athugaðu útleiðandi aðgang, DNS og TLS. Reyndu aftur þegar tenging er komin á. |
| Ekki var hægt að kalla á Blob-þjónustuna úr Business Central | Kveiktu á Leyfa HttpClient-beiðnir fyrir ODBC-forritið (Viðbótastjórnun > ODBC-forritið > Setja upp), síðan fyrir System Application sem les blob-ið. Athugaðu svo reglur umhverfisins um útleiðandi umferð. Forritið breytir aldrei stillingunni. |
| Ekki tókst að greina orsök Blob-villunnar | Opnaðu Viðbótastjórnun, veldu System Application, síðan Setja upp og kveiktu á Leyfa HttpClient-beiðnir; kveiktu svo á því fyrir ODBC-forritið. Athugaðu síðan útleiðandi aðgang, DNS og TLS fyrir Blob-þjónustuna og reyndu aftur. Forritið breytir aldrei stillingunni. |
| Önnur villa í Blob-flutningi | Athugaðu uppsetningu gámsins og aðgengi þjónustunnar. HTTP-staða og þekktur villukóði geymslu fylgja þegar þau eru tiltæk. Slóðir, auðkenni geymslu, leyndarmál og svartextar eru aldrei birt. |
| Hreinsun Blob mistókst | Lestri er hafnað í stað þess að tilkynna árangur. Fjarlægðu afgangssvör í gegnum forritið þegar aðgangur er kominn aftur. Þegar bæði lestur og hreinsun mistakast er upphaflega lestrarvillan sýnd. |
| Leyndarmál hvarf eftir notkun gluggans | Staðfesting á auðum reit fjarlægir það. Sláðu varið gildi aftur inn með aðgerðinni; Hætta við hefði haldið eldra gildinu. |
| Hjálp krefst aðgangs að kóðageymslu | Hjálp óútgefna forritsins er í þessari geymslu. Notaðu heimilaðan aðgang; engar opinberar ODBC-hjálparsíður eru til enn. Ný hjálparskrá birtist á main eftir sameiningu. |

Næst: skoðaðu [orðasafnið](glossary.md) eða farðu aftur í [uppsetningu](setup.md).

### Fjarmælingar

`ODBC-0001` og `OnCallCompleted` innihalda `responseTransport` (`inline`/`blob`) og `blobCleanup` (`none`/`deleted`/`failed`). Misheppnað `ODBC.Query.Run` eða `ODBC.Schema.Get` skráir einnig `failureStage` (`relaySend`, `relayStatus`, `replyUnreadable`, `agentError`, `agentVersion`, `invalidResponse` eða `bcProcessing`) og, aðeins fyrir `relayStatus`, `failureHttpStatus` (HTTP-stöðutöluna). Þetta eru aðeins lýsigögn, án texta frá miðlara, relay-svars, skráarauðkenna, blob-heita, vefslóða, SQL eða gagna.
