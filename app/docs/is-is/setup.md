---
title: Setja upp Bifröst ODBC
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: is-is
---

# Setja upp Bifröst ODBC

Kerfisstjórar nota þessa leiðbeiningu til að tengja Business Central við ODBC-uppsprettu í gegnum staðbundinn Windows-miðlara. Business Central sendir beiðnir um Azure Relay og miðlarinn opnar gagnagrunnstenginguna. ODBC-rekill er hugbúnaður sem túlkar beiðnir fyrir viðkomandi gagnagrunn og DSN er vistuð uppsetning rekils.

Forritið er óútgefið. Hjálpin er geymd í þessari kóðageymslu og aðgangur að henni er nauðsynlegur. Engar ODBC-síður eru birtar á opinbera vefnum. Hjálpartenglarnir verða aðgengilegir á aðalgreininni þegar breytingin hefur verið sameinuð.

## Undirbúa aðgang

Settu upp Bifrost Foundation og Bifrost ODBC. Ljúktu uppsetningu Foundation og samþykktu notkunarskilmálana. Úthlutaðu viðeigandi Foundation-hlutverki og ODBC-heimildum: **BIFROST ODBCFull ori** heldur við uppsetningu en **BIFROST ODBCRead ori** les uppsetningu og keyrir lesaðgerðir. Azure-kerfisstjóri útvegar tilföngin og Windows- eða gagnagrunnsstjóri setur upp miðlarann. Gagnagrunnsnotandinn verður að hafa eingöngu lesheimildir, óháð sannprófun SQL-skipana.

## Tengja hlutana saman

1. Fylgdu [Undirbúa Azure Relay og Blob-geymslu](azure-setup.md). Skráðu hýsilheiti relay-tengingar, heiti hybrid-tengingar, heiti aðgangsstefnu, geymslureikning og gám. Sendu leyndarmál eingöngu um samþykkta örugga leið.
2. Opnaðu síðuna **Bifröst** og veldu **ODBC relay-tengingar**. Veldu **Nýtt**, sláðu inn kóða á borð við `DEMO-RELAY` og fylltu út [spjald relay-tengingar](../../Help/is-IS/odbc-relay-connection.md). Notaðu **Setja SAS-lykil** fyrir lykilinn; aldrei setja hann í Lýsingu.
3. Ef nota á Azure Blob fyrir stór gögn í flutningi skaltu velja **ODBC blob-gámar** á síðunni **Bifröst**, velja **Nýtt** og fylla út [spjald blob-gáms](../../Help/is-IS/odbc-blob-container.md). Gámurinn verður þegar að vera til í Azure.
4. Veldu **Uppsetning Bifröst ODBC** á síðunni **Bifröst** til að opna **ODBC-uppsprettur**, veldu **Nýtt** og fylltu út [spjald uppsprettu](../../Help/is-IS/odbc-source.md). Veldu relay-tengingu og valkvæðan gám. Hafðu **Eingöngu lestur** virkt. Notaðu sérstakar aðgerðir til að vista tengistreng og dulkóðunarlykil miðlara. **Sannreyna uppsetningu** athugar uppsetninguna og keyrir síðan tengiprófun sem fyllir út reitina í Greiningu gagnagrunns.
5. [Settu upp staðbundna miðlarann](local-agent.md) með sömu relay-tengingu, tengistreng, dulkóðunarlykli miðlara (`Encryption:Key`) og valkvæðum gámi. Lágmarksútgáfa miðlara er Local SQL Agent 1.0.53; eldri miðlarar eru ekki lengur studdir. Notaðu sérstaka hlustunartengingu og lykil fyrir hverja uppsprettu eða aðgangsmörk.
6. Veldu **Sannreyna uppsetningu** á spjaldi uppsprettunnar. Aðgerðin athugar nauðsynlega staðbundna uppsetningu og tengist síðan miðlaranum um Azure Relay til að prófa gagnagrunnstenginguna og uppfæra reitina í Greiningu gagnagrunns. Leiðréttu uppsetningar- eða tengivillur sem birtast og endurtaktu.
7. Í heimiluðu prófunarumhverfi skaltu nota uppsettu tengiprófunaraðgerðina til að sannreyna leiðina að miðlaranum. Skoðaðu síðan reiti fyrir rekil og greiningu gagnagrunns á spjaldi uppsprettunnar. Lestu lýsigögn áður en þú keyrir litla fyrirspurn með stikum á samþykktum sýnigögnum. Sjá [Lesaðgerðir](message-types.md).

## Stilla aðgang og takmarkanir

| Stilling | Áhrif |
| --- | --- |
| Eingöngu lestur | Virkt sjálfgefið. AL-viðmótið hafnar skipunum sem breyta gögnum. Á skrifuppsprettu stöðvar reiturinn einnig skrif um útgefnar varpanir. Á uppsprettu með tilganginn Lestur geta aðstoðarmenn aðeins lesið, jafnvel þótt kerfisstjóri taki hakið af. |
| Tilgangur | Lestur (sjálfgefið) eða Skrif, fastur eftir að uppsprettan er stofnuð. Lestrarskilaboð hafna skrifuppsprettu og `ODBC.Source.List` sleppir henni. |
| Skrif virk | Sjálfgefið óvirkt. Notandi með `BIFROST ODBCAdm ori` getur virkjað það fyrir skrifuppsprettu í vefbiðlaranum. Breyting á gagnagrunnsalias, relay-tengingu eða flutningsleið slekkur á því. Aðstoðarmenn skrifa þá aðeins í uppsprettuna um útgefna skrifvörpun. |
| Bið eftir útkomu (mín.) | Jákvætt gildi, sjálfgefið 15. Aðeins fyrir skrifuppsprettu. Eftir bunka sem fékk ekkert svar eru engar aðrar línur sendar í sömu ytri töflu í þessar mínútur og aldrei skemur en tímamörkin að viðbættri einni mínútu. Þetta er varúðarráðstöfun en sannar ekki að fyrri tilrauninni sé lokið: styttri bið, eða hærra gildi á `MaxRequestAgeMinutes` á miðlaranum, getur orðið til þess að eldra gildi skrifist yfir nýrra. Hækkaðu gildið ef `MaxRequestAgeMinutes` er hækkað. |
| Læst | Kemur í veg fyrir notkun uppsprettunnar. Hún getur samt birst í lista yfir uppsprettur. |
| Hámark lína | Sjálfgefið 10.000 og verður að vera jákvætt. Fyrirspurn má biðja um færri línur en ekki hækka hámark uppsprettunnar. Meðfylgjandi miðlari takmarkar einnig niðurstöður við 10.000 línur. Athugaðu hvort niðurstaða hafi verið stytt áður en þú lítur á hana sem tæmandi. |
| Tímamörk (sek.) | Sjálfgefið 60 og verður að vera jákvætt. Meðfylgjandi miðlari takmarkar hverja beiðni við 60 sekúndur; hærra gildi uppsprettunnar lengir ekki þau mörk. |
| Hámark beinnar niðurstöðu (KB) | Sjálfgefið 1.024; leyfilegt bil er 1–15.360. Stærri niðurstöður eru vistaðar í Blob Staging í Foundation og svarið inniheldur tilvísun. Þetta er annað en valkvæður Azure-gámur fyrir flutning. Stærðarmörk miðlarans gilda áfram. |

Kerfisstjóri með `BIFROST ODBCAdm ori` getur undirbúið og athugað [skrifvarpanir](../../Help/is-IS/odbc-write-mappings.md) fyrir skrifuppsprettu. ODBC-kerfisstjóri gefur vörpun út á spjaldi hennar í vefbiðlaranum. Notendur með `BIFROST ODBCWrt ori` geta þá forskoðað og keyrt hana með [skrifskeytategundunum](message-types.md#skrif). Ekkert er skrifað fyrr en við keyrslu.

Farðu yfir þessi atriði með eiganda ytri töflunnar áður en þú gefur vörpun út:

- **Business Central á alla dálka sem það sendir.** Keyrsla bætir við línum og uppfærir línur með sama lykli. Hún skrifar yfir það sem annað forrit hefur skrifað í vörpuðu dálkana. Hún breytir aldrei skilgreiningu töflunnar og eyðir aldrei línu, og taflan þarf enga aukadálka.
- **Glatað svar er áfram óþekkt.** Bifrost ODBC les ekki ytri töfluna eftir skrif. Gerðu nýja forskoðun og keyrðu sömu færslurnar aftur; engin lína bætist við tvisvar.
- **Keyrsla sem lauk ekki heldur töflunni.** Engin önnur keyrsla skrifar í sömu töflu fyrr en **Bið eftir útkomu (mín.)** er liðin frá síðustu sendingu hennar og aldrei fyrr en eftir tímamörkin að viðbættri einni mínútu. Kerfið gerir ráð fyrir að fyrri tilrauninni sé þá lokið en getur ekki sannað það.
- **Ein leið í hverja töflu.** Kerfið þekkir sömu töflu á relay-tengingu, gagnagrunnsalias, skema og töfluheiti innan eins fyrirtækis. Það sér ekki ef annað fyrirtæki, önnur relay-tenging eða annað alias skrifar í sömu töflu. Notaðu aðeins eina leið í hverja töflu.

Forskoðanir og loknar keyrslur eru geymdar þar til kerfisstjóri setur upp [varðveislureglu fyrir skrifkeyrslur](../../Help/is-IS/odbc-write-runs.md#eyða-gömlum-keyrslum).

## Athuga niðurstöðuna

Tengiprófun sem tekst skilar auðkenni rekils og gagnagrunnskerfis. Greining getur einnig fundið NAV/BC, röðun, stafasett, útgáfu kerfis, hlutverk gagnagrunns og fyrirtæki. Breyting á vistuðum tengistreng ógildir þessi vistuðu gögn; keyrðu tengiprófun aftur til að endurnýja þau. Óþekkt greining ein og sér þýðir ekki að tenging hafi mistekist.

Falinn reitur eða vísirinn **Lykill til** sýnir aðeins að gildi sé vistað. Hann staðfestir ekki að lykill sé réttur eða enn í gildi. Ef sannprófun tekst en lestur mistekst skaltu fylgja [Úrræðaleit](troubleshooting.md). Fjarlægðu sýnifærslur og tímabundnar niðurstöður sem þú bjóst til við prófun. Ekki setja aðgangsupplýsingar í þjónustubeiðnir eða skjámyndir.

Bifröst ODBC skilar uppsetningarstöðu sinni (relay-tengingu og tilbúinni uppsprettu) til `Help.Apps.Get`, svo umboðsmaður geti spurt hvað vantar enn.

Næst: fylgdu [leiðbeiningum um staðbundna miðlarann](local-agent.md) fyrir uppsetningu þjónustu, endurnýjun leyndarmála og hreinsun.
