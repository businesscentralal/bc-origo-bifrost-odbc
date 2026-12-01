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
| Uppsetningarsíður vantar eða ekki er hægt að breyta | Notaðu Alt+Q með nákvæmu síðuheiti. Athugaðu uppsetningu og ODBC-/Foundation-heimildir. Listar eru skrifvarðir; opnaðu spjaldið til að breyta. |
| Sannreyna uppsetningu tilkynnir gildi sem vantar | Fylltu út tilgreindan reit eða vistaðu leyndarmálið með viðeigandi aðgerð. Valinn blob-gámur þarf einnig leyndarmál. Gakktu úr skugga um að uppsprettan sé ekki læst. |
| Lykill til er virkt en tenging mistekst | Vistað gildi er ekki endilega gilt. Athugaðu heiti stefna, gildistíma og Send-/Listen-heimildir án þess að birta lykla. Sannreyndu að þjónustan sé í gangi og útleiðandi umferð leyfð. |
| Rekill eða tenging er ekki tiltæk | Athugaðu 64 bita rekil og System DSN undir þjónustunotandanum, ekki innskráðum kerfisstjóra. Staðfestu að varin tenging samsvari BC nákvæmlega og lesnotandinn hafi aðeins ætlaðar heimildir. |
| Tenging breyttist og greining er tóm | Keyrðu tengiprófun til að endurnýja vistað auðkenni. Óþekkt NAV/BC-greining getur samt fylgt virkri almennri ODBC-uppsprettu. |
| Engar eða færri línur en vænst var | Lestu lýsigögn og athugaðu afmarkanir, gagnagrunn, heimildir og röð stika. Athugaðu styttingu og línuhámark. Tóm niðurstaða er gild og inniheldur samt lýsigögn dálka. |
| Beiðni er hafnað eða hún rennur út á tíma | Notaðu eina SELECT-skipun með samsvarandi einföldum stikum, án athugasemda eða aukaskipana. Minnkaðu umfang og stærð niðurstöðu. Meðfylgjandi miðlari takmarkar beiðnir við 60 sekúndur og 10.000 línur. |
| Svar inniheldur vistunartilvísun í stað lína | Óskað var eftir vistun eða niðurstaða fór yfir bein stærðarmörk. Lestu tilvísunina með uppsettum aðgerðum fyrir vistuð gögn; hærri mörk fara ekki fram hjá takmörkunum miðlara eða vistunar. |
| Upphleðsla, niðurhal eða hreinsun Blob mistekst | Athugaðu að reikningur og gámur séu þau sömu báðum megin og heimildir leyfi lestur, stofnun, skrif og eyðingu. Athugaðu gildistíma og varahreinsun með líftímareglu. Ekki líta á misheppnaða hreinsun sem árangur. |
| Leyndarmál hvarf eftir notkun gluggans | Staðfesting á auðum reit fjarlægir það. Sláðu varið gildi aftur inn með aðgerðinni; Hætta við hefði haldið eldra gildinu. |
| Hjálp krefst aðgangs að kóðageymslu | Hjálp óútgefna forritsins er í þessari geymslu. Notaðu heimilaðan aðgang; engar opinberar ODBC-hjálparsíður eru til enn. Ný hjálparskrá birtist á main eftir sameiningu. |

Næst: skoðaðu [orðasafnið](glossary.md) eða farðu aftur í [uppsetningu](setup.md).
