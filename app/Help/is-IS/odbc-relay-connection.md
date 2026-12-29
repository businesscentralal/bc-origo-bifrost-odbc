# ODBC relay-tenging

Kerfisstjórar skrá leiðina frá Business Central til staðbundna miðlarans hér. Opnaðu síðuna **Bifröst** og veldu **ODBC relay-tengingar**. Veldu síðan **Nýtt** eða opnaðu færslu.

| Reitur | Hvað á að færa inn |
| --- | --- |
| Kóði | Innri auðkenning, til dæmis `DEMO-RELAY`. |
| Lýsing | Lýsing án leyndarmála. |
| Azure Relay nafnrými | `<relay-namespace>.servicebus.windows.net`, án samskiptareglu eða slóðar. |
| Heiti hybrid-tengingar | Heiti tengingarinnar í Azure. |
| Heiti SAS-lykils | Heiti Send-aðgangsstefnunnar fyrir BC. |
| Lykill til | Sýnir aðeins hvort leyndarmál sé vistað; staðfestir ekki að það sé gilt. |

Veldu **Setja SAS-lykil** til að opna [leynireitinn](odbc-secret-entry.md) og vista `<relay-send-key>`. Lykillinn er geymdur í einangraðri geymslu fyrir fyrirtækið og birtist ekki aftur. Staðbundna þjónustan notar sérstaka Listen-stefnu fyrir sömu hybrid-tengingu.

Næst: veldu tenginguna á [spjaldi uppsprettu](odbc-source.md). Ef Azure-tilföng vantar skaltu fylgja [Azure-leiðbeiningunni](../../docs/is-is/azure-setup.md).

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
