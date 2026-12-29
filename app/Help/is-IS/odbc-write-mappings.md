# ODBC-skrifvarpanir

Skrifvörpun segir hvaða Business Central-töflu má skrifa í hvaða töflu í SQL Server-gagnagrunni og hvernig. Opnaðu síðuna **Bifröst**, veldu **Uppsetning Bifröst ODBC** og síðan **Skrifvarpanir** á [ODBC-uppsprettum](odbc-sources.md). Þú þarft heimildasamstæðuna `BIFROST ODBCAdm ori`.

Listinn sýnir upprunatöfluna, ytri töfluna, stöðuna og útgáfuna. Veldu **Nýtt** eða opnaðu línu til að vinna á [spjaldi vörpunarinnar](odbc-write-mapping.md).

ODBC-kerfisstjóri gefur athugaða vörpun út á spjaldi hennar í vefbiðlaranum. Útgefin vörpun er aðeins skrifuð í ytri gagnagrunninn þegar hún er keyrð með `ODBC.Write.Preview` og `ODBC.Write.Run`.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
