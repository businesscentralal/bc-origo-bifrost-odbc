# ODBC blob-gámur

Kerfisstjórar tengja hér BC við fyrirliggjandi Azure-gám fyrir tímabundin flutningsgögn. Opnaðu **ODBC blob-gámar** með Alt+Q og veldu **Nýtt** eða opnaðu færslu.

| Reitur | Hvað á að færa inn |
| --- | --- |
| Kóði | Innri auðkenning, til dæmis `DEMO-BLOB`. |
| Lýsing | Lýsing án leyndarmála. |
| Geymslureikningur | `<storage-account>`, án vefslóðar. |
| Gámur | `<temporary-container>`, sem verður þegar að vera til í Azure. |
| Auðkenningartegund | SAS-tóki eða Aðgangslykill reiknings, eftir því hvaða leyndarmál er vistað. |
| Lykill til | Hvort leyndarmál sé vistað; staðfestir ekki heimildir eða gildistíma. |

Veldu **Setja leyndarmál** til að opna [leynireitinn](odbc-secret-entry.md). Sláðu inn `<blob-sas-token>` eða `<storage-account-key>` samkvæmt valinni tegund. Ekki setja heila tengiuppsetningu þjónustunnar í þennan reit.

Næst: veldu gám á [spjaldi uppsprettu](odbc-source.md) og stilltu sama gám í staðbundnu þjónustunni. Sjá [Azure-leiðbeininguna](../../docs/is-is/azure-setup.md) um heimildir og hreinsun. Þessi Azure-gámur er aðskilinn frá Blob Staging í Foundation.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
