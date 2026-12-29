# ODBC blob-gámur

Kerfisstjórar tengja hér BC við fyrirliggjandi Azure-gám fyrir tímabundin flutningsgögn. Opnaðu síðuna **Bifröst** og veldu **ODBC blob-gámar**. Veldu síðan **Nýtt** eða opnaðu færslu.

| Reitur | Hvað á að færa inn |
| --- | --- |
| Kóði | Innri auðkenning, til dæmis `DEMO-BLOB`. |
| Lýsing | Lýsing án leyndarmála. |
| Geymslureikningur | `<storage-account>`, án vefslóðar. |
| Gámur | `<temporary-container>`, sem verður þegar að vera til í Azure. |
| Auðkenningartegund | SAS-tóki eða Aðgangslykill reiknings, eftir því hvaða leyndarmál er vistað. |
| Lykill til | Hvort leyndarmál sé vistað; staðfestir ekki heimildir eða gildistíma. |

Fylltu fyrst út **Geymslureikningur**, **Gámur** og **Auðkenningartegund** og veldu svo **Setja leyndarmál** til að opna [leynireitinn](odbc-secret-entry.md). Límdu inn eitt af þessu:

| Auðkenningartegund | Hvað má líma inn |
| --- | --- |
| SAS-tóki | Tókann einan (`sv=...&sig=...`), tókann með `?` fremst, slóðina `https://<storage-account>.blob.core.windows.net/<temporary-container>?<token>` (með eða án gáms og skráarslóðar) eða tengistreng með `SharedAccessSignature=<token>`. |
| Reikningslykill | Lykilinn einan eða tengistreng með `AccountKey=<key>`. |

Aðeins tókinn eða lykillinn er geymdur. Leyndarmálinu er hafnað, og geymdi lykillinn helst óbreyttur, þegar slóðin er ekki `https://<storage-account>.blob.core.windows.net` (límdu tókann inn einan), þegar hún vísar á annan geymslureikning eða gám en spjaldið (skilaboðin nefna reitinn), þegar enginn tóki með nákvæmlega einu `sig` finnst, þegar stilling kemur oftar en einu sinni fyrir í tengistreng eða hann hefur bæði `AccountKey` og `SharedAccessSignature`, eða þegar SAS-tóki er límdur inn fyrir Reikningslykil eða reikningslykill fyrir SAS-tóka. Gildið sem var límt inn er aldrei sýnt í skilaboðum.

Eftir að SAS-tóki er vistaður sýna ein skilaboð allar viðvaranir sem eiga við: tókinn er útrunninn (`se`), ekki tókst að athuga gildistímann, eða hann vantar les- (`r`) eða eyðingarheimild (`d`) í `sp`. Tóki með vistaðri aðgangsstefnu (`si`) geymir heimildirnar í Azure og fær því enga heimildaviðvörun; viðvörun um gildistíma á samt við. Ef auður reitur er staðfestur er geymdi lykillinn fjarlægður.

Lykill sem var geymdur fyrir þessa athugun (til dæmis heill tengistrengur) breytist ekki sjálfkrafa. Ef lestur úr blob-gámnum mistekst með höfnun aðgangs skaltu velja **Setja leyndarmál** og líma hann inn aftur.

Næst: veldu gám á [spjaldi uppsprettu](odbc-source.md) og stilltu sama gám í staðbundnu þjónustunni. Sjá [Azure-leiðbeininguna](../../docs/is-is/azure-setup.md) um heimildir og hreinsun. Þessi Azure-gámur er aðskilinn frá Blob Staging í Foundation.

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
