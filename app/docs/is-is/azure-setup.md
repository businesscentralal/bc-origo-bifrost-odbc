---
title: Undirbúa Azure Relay og Blob-geymslu
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: is-is
---

# Undirbúa Azure Relay og Blob-geymslu

Azure-kerfisstjórar nota þessa leiðbeiningu til að útvega tilföng sem flytja beiðnir milli Business Central og staðbundins ODBC-miðlara. Röð uppsetningarskrefa er endursögð úr [Azure Setup-viðhengi Gunnars í máli #7](https://github.com/businesscentralal/bc-origo-bifrost-odbc/issues/7), einkum köflunum um Azure Relay og geymslu. Skjalið lýsir prentmiðlara; stillingar ODBC-þjónustunnar byggjast á útfærslunni í þessari kóðageymslu. Engar skjámyndir eða aðgangsupplýsingar úr viðhenginu eru endurbirtar.

## Búa til relay-tengingu

1. Opnaðu **Relays** í Azure-gáttinni og búðu til nafnrými í réttri áskrift, tilfangahópi og staðsetningu. Skráðu hýsilheitið sem `<relay-namespace>.servicebus.windows.net`.
2. Opnaðu nafnrýmið, veldu **Hybrid connections** og búðu til `<hybrid-connection>`. Haltu kröfu um auðkenningu biðlara virkri. Hybrid-tenging er nafngreind leið milli sendanda í BC og hlustandi þjónustu.
3. Búðu til aðskildar aðgangsstefnur á tengingunni: `<bc-send-policy>` með **Send** og `<agent-listen-policy>` með **Listen**. Ekki dreifa stjórnunarlykli sem gildir fyrir allt nafnrýmið. Heiti stefnu og lykill eru aðskilin gildi. Sjá [auðkenningu í Azure Relay](https://learn.microsoft.com/en-us/azure/azure-relay/relay-authentication-and-authorization).
4. Láttu BC fá heiti Send-stefnunnar og lykil hennar eftir samþykktri leið fyrir leyndarmál. Windows-þjónustan fær varða tengiuppsetningu með Listen-heimild, ásamt EntityPath tengingarinnar. Ekki setja aðgangsupplýsingarnar í leiðbeiningu eða skipanalínu.

| Atriði í Azure | Áfangastaður í Business Central |
| --- | --- |
| Hýsilheiti nafnrýmis | **Azure Relay nafnrými**: `<relay-namespace>.servicebus.windows.net`, án `https://` eða slóðar á eftir. Núverandi biðlari krefst endingarinnar `.servicebus.windows.net`. |
| Heiti hybrid-tengingar | **Heiti hybrid-tengingar**: `<hybrid-connection>`. |
| Heiti Send-stefnu | **Heiti SAS-lykils**: `<bc-send-policy>`. Þetta er heiti stefnunnar en ekki myndaður aðgangstóki. |
| Lykill Send-stefnu | **Setja SAS-lykil**: `<relay-send-key>`. Sláðu hann aðeins inn í falda reitinn. |

Staðbundni miðlarinn opnar útleiðandi TLS/WebSocket-tengingu á porti 443. Leyfðu nauðsynlega útleiðandi umferð frá vélinni; ekki opna innleiðandi hlustunarport. Forritið í BC þarf heimild til að senda HTTP-beiðnir. Staðbundin sannprófun uppsetningar staðfestir hvorki aðgang í eldvegg né heimildir í Azure.

## Búa til lokaðan tímabundinn Blob-gám

1. Búðu til eða veldu réttan Azure Storage-reikning. Búðu til `<temporary-container>` undir **Containers** með nafnlausan aðgang óvirkan. Notaðu hann eingöngu fyrir tímabundnar ODBC-beiðnir og niðurstöður, aðskilinn frá viðskiptaskjölum.
2. Veldu auðkenningarleið fyrir BC. **SAS-tóki** notar afmarkaðan tóka með gildistíma; **Aðgangslykill reiknings** notar lykil geymslureiknings með víðtækari aðgangi. Útvegaðu leyndarmálið eftir samþykktri leið. Ekki setja heila vefslóð eða tengistreng í reitina fyrir geymslureikning eða gám í BC.
3. SAS-tóki gáms verður að heimila upphleðslu, niðurhal og hreinsun: lestur, stofnun/skrif og eyðingu blob-skráa í sérstaka gámnum. Notaðu HTTPS, takmarkaðan gildistíma og skipulagða endurnýjun áður en hann rennur út. Sjá [leiðbeiningar um Azure Storage SAS](https://learn.microsoft.com/en-us/azure/storage/common/storage-sas-overview).
4. Sláðu inn `<storage-account>` og `<temporary-container>` á spjaldi blob-gáms í BC, veldu rétta **Auðkenningartegund** og notaðu **Setja leyndarmál** fyrir `<blob-sas-token>` eða `<storage-account-key>`.
5. Útbúðu varðar stillingar þjónustunnar, `BIFROST_ODBC_BLOB_CONNECTION` og `BIFROST_ODBC_BLOB_CONTAINER`, fyrir sama reikning og gám. Þjónustan notar tengiuppsetningu geymslu; BC-glugginn tekur við leyndarmálinu sjálfu samkvæmt valinni auðkenningartegund. Ekki rugla þessum sniðum saman.
6. Stilltu stuttan líftíma tímabundinna blob-skráa sem varaleið ef hrun skilur skrár eftir. BC fjarlægir sínar tímabundnu skrár; miðlarinn fjarlægir einnig yfirgefnar svarskrár eftir tíu mínútur eða við eðlilega stöðvun. Auðkenning verður að heimila eyðingu jafnt sem lestur.

Azure Blob er valkvætt í flutningi. Ef gámur er valinn á uppsprettu þarf einnig að stilla hann í þjónustunni. Blob Staging í Foundation, sem geymir niðurstöður með tilvísun, er aðskilin virkni í BC og gerir Azure-gáminn ekki að varanlegu skjalasafni.

## Afhenda án þess að birta leyndarmál

Láttu BC- og Windows-kerfisstjóra fá heiti tilfanganna og upplýsingar um hvar þeir nálgast varin leyndarmál. Notaðu aðeins staðgengla í þjónustubeiðnum. Endurnýjaðu hvert leyndarmál báðum megin við skipulagða stöðvun og ræsingu þjónustunnar; breyting á heiti stefnu endurnýjar ekki lykilinn. Læstu uppsprettunni meðan á viðhaldi stendur ef koma þarf í veg fyrir köll.

Næst: ljúktu [uppsetningu Business Central](setup.md) og [settu upp staðbundna miðlarann](local-agent.md).
