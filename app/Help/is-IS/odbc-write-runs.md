# ODBC-skrifkeyrslur

Skrifkeyrsla er ein notkun á [skrifvörpun](odbc-write-mapping.md): færslurnar sem voru valdar, bunkarnir sem þær voru sendar í og hvað er vitað um hvern bunka. Opnaðu síðuna **Bifröst**, veldu **Uppsetning Bifröst ODBC** og síðan **Skrifkeyrslur** á [ODBC-uppsprettum](odbc-sources.md). Þú þarft heimildasamstæðuna `BIFROST ODBCWrt ori` eða `BIFROST ODBCAdm ori`.

Listinn er skrifvarinn. Hann sýnir hver gerði keyrsluna og hvenær, ytri töfluna, stöðuna og hve margar línur eru staðfestar. Hann geymir hvorki reitagildi né SQL. Opnaðu línu til að sjá [keyrsluna og bunka hennar](odbc-write-run.md).

`ODBC.Write.Preview` bætir við línu með stöðunni Forskoðuð. `ODBC.Write.Run` sendir línur hennar.

## Eyða gömlum keyrslum

Keyrslur eru geymdar þar til kerfisstjóri setur upp varðveislureglu. Opnaðu **Varðveislureglur** með Alt+Q, stofnaðu reglu fyrir töfluna **ODBC-skrifkeyrsla** og virkjaðu hana. Reglan fær tvær línur sem þú getur breytt:

| Keyrslur | Tímabil | Talið frá |
| --- | --- | --- |
| Forskoðanir sem voru aldrei keyrðar | 1 mánuður | **Forskoðuð þann** |
| Keyrslur með stöðuna Lokið eða Óþekkt | 1 mánuður | Síðustu breytingu á keyrslunni |

Bunkum keyrslu og vistuðum færslukennum er eytt með henni. Skrifvarpanir og ytri taflan eru óbreyttar. Ef sömu færslur eru sendar aftur síðar uppfærast línurnar með sama lykil en bætast ekki við aftur.

Þessum keyrslum er aldrei eytt, sama hve gamlar þær eru og hvað reglan segir:

- Keyrslu sem var ræst og á enn bunka Í bið. Hún er geymd jafnvel þótt vörpuninni hafi verið breytt síðan og því sé aldrei hægt að halda henni áfram.
- Keyrslu með bunka sem gæti enn verið að skrifa: biðinni eftir síðustu sendingu er ekki lokið. Reglan getur eytt henni síðar.

Ef lotu keyrslu lauk getur keyrslan verið skráð Í keyrslu þótt ekkert sé eftir að senda. Sjálfgefnu línurnar velja hana ekki. Veldu **Halda áfram** á [spjaldi hennar](odbc-write-run.md) til að skrá stöðu hennar; ekkert er sent.

Sá sem beitir reglunni, eða notandi verkraðarfærslu hennar, þarf heimildasamstæðuna `Retention Pol. Admin` og þarf að geta lesið keyrslurnar, til dæmis með `BIFROST ODBCAdm ori`. Engin ODBC-heimildasamstæða veitir rétt til að eyða keyrslu handvirkt.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
