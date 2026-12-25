---
title: Setja upp og stilla staðbundinn ODBC-miðlara
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: is-is
---

# Setja upp og stilla staðbundinn ODBC-miðlara

Windows- og gagnagrunnsstjórar setja miðlarann upp nálægt ODBC-uppsprettunni. Fylgdu viðhaldinni [uppsetningarleiðbeiningu miðlarans](../../../agent/docs/install.is-IS.md) um þjónustuskipanir, varðar umhverfisstillingar, takmarkanir gagnagrunns, rekstur og hreinsun. Sú leiðbeining er heimildin fyrir uppsetningarferlinu.

## Fyrir uppsetningu

1. Undirbúðu [Azure Relay og valkvæða Blob-geymslu](azure-setup.md) og [uppsprettuna í BC](setup.md).
2. Fáðu samþykktan undirritaðan Windows x64-pakka og sannreyndu útgefanda og gátsummu. Kóðageymslan inniheldur frumkóða og byggingarskriftur; það staðfestir ekki eitt og sér að undirritaður útgáfupakki sé tiltækur. Ef hann vantar skaltu stöðva uppsetningu og fá samþykktan pakka frá útgáfuábyrgðaraðila.
3. Settu upp samsvarandi 64 bita ODBC-rekil. Ef DSN er notað verður það að vera 64 bita **System DSN** sem þjónustunotandinn hefur aðgang að. Notaðu gagnagrunnsnotanda með heimild eingöngu til að lesa ætlaðar töflur og lýsigögn.
4. Útbúðu varðar stillingar sérstaklega fyrir þjónustuna, skráðu hana síðan og ræstu samkvæmt uppsetningarleiðbeiningunni. Ekki setja leyndarmál í skipanir, almennar umhverfisbreytur, greiningargögn eða skjámyndir.

## Samræma BC og þjónustuna

Lágmarksútgáfa miðlara er Local SQL Agent 1.0.53. Eldri miðlarar eru ekki lengur studdir.

| Stilling í BC | Stilling þjónustu |
| --- | --- |
| Hýsilheiti relay og hybrid-tenging | `BIFROST_ODBC_RELAY_CONNECTION`: varin Listen-tengiuppsetning fyrir sömu leið. BC notar aðskilda Send-stefnu og lykil. |
| Setja tengistreng | Verður að samsvara samþykktri tengiuppsetningu nákvæmlega. Fyrir eingöngu lestur er `BIFROST_ODBC_READ_CONNECTION` notað. |
| Setja dulkóðunarlykil miðlara | `Encryption:Key` miðlarans: 16, 24 eða 32 stafir. Hver beiðni er innsigluð með honum. |
| Blob-gámur | Valkvæðar stillingar `BIFROST_ODBC_BLOB_CONNECTION` og `BIFROST_ODBC_BLOB_CONTAINER` fyrir sama geymsluáfangastað. |

Ekki stilla `BIFROST_ODBC_WRITE_CONNECTION` þegar uppsetningin er eingöngu til lestrar. Hún er nauðsynleg fyrir AL Execute-forritaskilin og fyrir skrif um útgefnar skrifvarpanir; `ODBC.Query.Run` notar hana aldrei. Ekki er hægt að skipta inn annarri gagnagrunnstengingu eingöngu vegna þess að hægt sé að afkóða gögnin.

## Sannreyna og viðhalda

Sannreyndu uppsetningu í BC og prófaðu síðan tengingu og lítinn lestur með stikum í heimiluðu prófunarumhverfi. Sannreyndu línuhámark og lesheimildir gagnagrunns. Stöðvaðu þjónustuna áður en stillingum er skipt út; uppfærðu báðar hliðar saman og endurræstu. Fjarlægðu prófunarfærslur og tímabundnar skrár. Sjá uppsetningarleiðbeininguna fyrir alla röðina við rekstur og Blob-hreinsun.

Næst: skoðaðu uppsettar [lesaðgerðir](message-types.md) eða notaðu [Úrræðaleit](troubleshooting.md) ef tengingin mistekst.
