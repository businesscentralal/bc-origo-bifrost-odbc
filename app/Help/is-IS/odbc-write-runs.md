# ODBC-skrifkeyrslur

Skrifkeyrsla er ein notkun á [skrifvörpun](odbc-write-mapping.md): færslurnar sem voru valdar, bunkarnir sem þær voru sendar í og hvað er vitað um hvern bunka. Opnaðu síðuna **Bifröst**, veldu **Uppsetning Bifröst ODBC** og síðan **Skrifkeyrslur** á [ODBC-uppsprettum](odbc-sources.md). Þú þarft heimildasamstæðuna `BIFROST ODBCWrt ori` eða `BIFROST ODBCAdm ori`.

Listinn er skrifvarinn. Hann sýnir hver gerði keyrsluna og hvenær, ytri töfluna, stöðuna og hve margar línur eru staðfestar. Hann geymir hvorki reitagildi né SQL. Opnaðu línu til að sjá [keyrsluna og bunka hennar](odbc-write-run.md).

`ODBC.Write.Preview` bætir við línu með stöðunni Forskoðuð. `ODBC.Write.Run` sendir línur hennar.

## Eyða gömlum keyrslum

Keyrslur eru geymdar þar til kerfisstjóri setur upp varðveislureglu. Opnaðu **Varðveislureglur** með Alt+Q, stofnaðu reglu fyrir töfluna **ODBC-skrifkeyrsla** og virkjaðu hana. Reglan fær tvær línur sem þú getur breytt:

| Keyrslur | Tímabil | Talið frá |
| --- | --- | --- |
| Forskoðanir sem voru aldrei keyrðar | 1 mánuður | **Forskoðuð þann** |
| Keyrslur sem er lokið eða mistókust | 1 mánuður | Síðustu breytingu á keyrslunni |

Bunkum keyrslu og vistuðum færslukennum er eytt með henni. Skrifvarpanir og ytri taflan eru óbreyttar. Ef sömu færslur eru sendar aftur síðar uppfærast línurnar með sama lykil en bætast ekki við aftur.

Þessum keyrslum er aldrei eytt, sama hve gamlar þær eru og hvað reglan segir:

- Keyrslu með bunka sem er Sent eða Óþekkt. Notaðu **Athuga útkomu** á [spjaldi hennar](odbc-write-run.md).
- Keyrslu sem var ræst og á enn eftir að senda línur (Í bið eða Ekki skrifað). Hún er geymd jafnvel þótt vörpuninni hafi verið breytt síðan og því sé aldrei hægt að halda henni áfram.

Sá sem beitir reglunni, eða notandi verkraðarfærslu hennar, þarf heimildasamstæðuna `Retention Pol. Admin` og þarf að geta lesið keyrslurnar, til dæmis með `BIFROST ODBCAdm ori`. Engin ODBC-heimildasamstæða veitir rétt til að eyða keyrslu handvirkt.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
