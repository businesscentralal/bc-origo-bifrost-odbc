# Setja inn leyndarmál

Faldi reiturinn tekur við allt að **1000 stöfum**, þar á meðal stöfum utan ASCII. Tengistrengir eru geymdir í dulkóðuðum hlutum þegar dulkóðun er virk.

Kerfisstjórar nota þennan glugga til að vista eitt leyndarmál án þess að birta eldra gildi. Hann opnast úr **Setja SAS-lykil**, **Setja leyndarmál**, **Setja tengistreng** eða **Setja dulkóðunarlykil miðlara** á ODBC-spjaldi.

Sláðu inn gildið í falda reitinn **Leyndarmál** og staðfestu með **Í lagi**. Aðgerðin sem opnaði gluggann vistar gildið í einangraðri geymslu fyrirtækisins; gamla gildið er ekki lesið inn í reitinn. **Hætta við** skilur vistaða gildið óbreytt. **Ef auður reitur er staðfestur er vistaða leyndarmálið fjarlægt**; það þýðir ekki „halda eldra gildi“.

Dæmi í hjálp nota aðeins staðgengla eins og `<relay-send-key>`, `<blob-sas-token>`, `<odbc-connection>` og `<agent-encryption-key>`. Ekki setja raunveruleg gildi í lýsingar, þjónustubeiðnir eða skjámyndir.

Næst: farðu aftur á spjaldið og athugaðu hvort vísirinn um tilvist leyndarmáls sé virkur. Hann staðfestir aðeins geymslu, ekki gildi tengingar. Sannreyndu síðan uppsetningu á [spjaldi uppsprettu](odbc-source.md).

[Uppsetningarleiðbeining](../../docs/is-is/setup.md).
