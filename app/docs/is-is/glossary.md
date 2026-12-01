---
title: Hugtök í ODBC-uppsetningu
audience: admin, developer
keywords: ODBC, Azure Relay, setup, local agent
locale: is-is
---

# Hugtök í ODBC-uppsetningu

Notaðu þessi hugtök með leiðbeiningum um uppsetningu og úrræðaleit.

| Hugtak | Merking | Enska |
| --- | --- | --- |
| ODBC-rekill | Hugbúnaður sem túlkar gagnagrunnsköll fyrir tiltekna uppsprettu. | ODBC driver |
| DSN | Vistuð uppsetning ODBC-rekils; Windows-þjónusta þarf System DSN af samsvarandi gerð. | DSN |
| Relay-/hybrid-tenging | Nafngreind Azure-leið frá BC til hlustandi staðbundinnar þjónustu. | Relay hybrid connection |
| SAS | Sameiginleg aðgangsundirskrift; heimildir og gildistími ráðast af stefnu eða tóka. Relay-lyklar og Blob SAS-tókar eru ólík inntaksgildi. | SAS |
| Blob-gámur | Azure-geymslugámur sem hér er notaður fyrir tímabundnar flutningsskrár. | Blob container |
| Blob Staging | Aðskilin vistunarvirkni Foundation fyrir niðurstöður sem skilað er með tilvísun. | Blob Staging |
| AES-lykill / upphafsvigur | Samsvarandi dulkóðunarlykill og upphafsvigur í BC og þjónustunni. Lykillinn er leynilegur en vigurinn ekki. | AES key / vector |
| Uppspretta | Uppsetningarfærsla í BC sem tengir saman varða ODBC-tengingu, relay og takmarkanir. | Source |
| Gagnagrunnskerfi / röðun / stafasett | Kerfi gagnagrunnsins, röðunarreglur og stafakóðun fyrir túlkun lýsigagna og texta. | DBMS / collation / code page |
| Aðgerð / skilaboðategund | Verk sem Bifröst getur framkvæmt / auðkenni þess fyrir forritara. | Operation / message type |

Næst: farðu aftur í [uppsetningu](setup.md).
