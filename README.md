# NEMO home

Nativní iOS aplikace (iOS 18+, SwiftUI) pro osobní návyky, připomínky a správu domácnosti.
Ikona: rybička před domečkem.

Specifikace (Fáze 1): https://claude.ai/artifact/2LFPG92SXbqTHpT8897Rfz

## Stav

| Fáze | Obsah | Stav |
| --- | --- | --- |
| 1 | Architektura, datové modely, návrh obrazovek | hotovo |
| 2 | UI prototyp se všemi hlavními obrazovkami a ukázkovými daty | hotovo, čeká na první sestavení v Xcode |
| 3 | Core Data, plná perzistence, napojení na CloudKit model | hotovo (0.7.0) |
| 4 | iCloud synchronizace a sdílení domácnosti (CKShare) | hotovo (0.8.0), čeká na test na dvou iPhonech |
| 5 | Notifikace a ranní souhrn | hotovo (0.10.0) |
| 6 | Testy na zařízeních | další |

Už ve Fázi 2 funguje skutečná logika: opakování, odkládání, přeskakování, historie, streaky,
statistiky, koš, export CSV. Data se ukládají do JSON souboru v telefonu (ve Fázi 3 je nahradí Core Data).

### Verze 0.37.0 – Perlové moře a Lotosová laguna

- Dvě nová prostředí v Nastavení › Prostředí, každé ráno, ve dne, při západu slunce i v noci a s vlastní krajinou do stran pro otevřené Duo.
- Perlové moře: svítící lastury s perlou, které se otevírají a zavírají, paprsky světla, stolové korály, medúzy a hejna. Vlevo sloupy chrámu a mořský koník, vpravo obří perla a želva.
- Lotosová laguna shora: hluboká a mělká voda s odlesky, lekníny, hortenzie, kapři a kachna s káčaty. Vlevo molo s kloboukem, vpravo papírové lodičky a želva. Večer na vodě svítí lucerny.
- Pozdrav a hodiny leží vždy na hluboké vodě, text je bílý.

### Verze 0.36.4 – „Zpět“ hned po výběru data

- Úkol se přesune, až se kalendář zavře, takže hláška se „Zpět“ není pod zavírajícím se oknem a klepnutí vždy platí.

### Verze 0.36.3 – Spolehlivější „Zpět“

- Hláška se „Zpět“ zůstává 8 s (dřív 4 s), tlačítko je větší a po vrácení se ukáže „Vráceno zpět“. Stejný přesun dvakrát za sebou už nepřepíše stav, ke kterému se „Zpět“ vrací.
- `UndoTests` zkouší „Zpět“ přes celou aplikaci i databázi: připomínky bez data a s datem, s hodinou i bez, odložení, zítra, odškrtnutí, přeskočení a předání řady.

### Verze 0.36.2 – Sakury bez opakování, odložení jen dopředu

- Sakury pod Fudži mají po stranách vlastní věci (kapří praporce, ostrůvek s borovicí, plachetnice, slunečník s lavicí), pagoda, brána torii i čajovna jsou jen jednou. Nemo skáče níž, aby nepřelétl kartu s datem.
- „Odložit na datum“ a přetažení v kalendáři nabízí jen dnešek a pozdější dny. Přesun na stejný den nic nehlásí.
- Scéna se po spuštění načítá hned při startu aplikace a díly se čtou najednou. Časy jsou v logu (kategorie `scene`).
- Domov › Členové: u všech stejné „Volno“.

### Verze 0.36.1 – Hodiny nad otevřenou stránkou

- Na otevřeném Duu zůstávaly hodiny a Wi-Fi bílé i nad světlou stránkou otevřenou přes celý displej. Teď se barva řídí tím, co je pod nimi: každá stránka s `SeaBackground` to ohlásí a věrnostní karta má barvu podle sebe (`clockOverPage`).

### Verze 0.36.0 – Sakury pod Fudži

- Páté prostředí v Nastavení › Prostředí: Fudži se sněhem, torii v jezeře, sakury, obloukový most, pagoda, čajovna, jeleni, jeřábi a loďka. Má čtyři denní doby i krajinu do stran. Nemo vyskakuje z jezera za mostem. Zdroj `tools/scenes/fuji.py`.
- V Ohlédnutí jsou v noci vidět šipky, i když není kam listovat.
- Zkušební obrázky widgetů berou barvy textů stejnou cestou jako opravdové widgety (`widgetColors`).

### Verze 0.35.3 – Další loga obchodů

- Logo má 21 obchodů, nově Albert, Billa, Decathlon, OBI, Bauhaus, Pepco, Tchibo, Sephora, Douglas, Makro, Flying Tiger a Tescoma.
- Zdroje log jsou v `tools/shops/raw`, chybějící stáhne `tools/shops/download.sh` (Wikimedia omezuje počet stažení najednou).

### Verze 0.35.2 – Čitelné popisky ve widgetech

- Šedé popisky ve widgetech měly přes den kontrast jen 2,8 : 1, protože systém z `.secondary` udělal text s poloviční sytostí. Teď mají barvu `muted` podle denní doby (`WidgetCaption`).
- Delší názvy kategorií v malém widgetu Nákup se zmenší, než se uříznou. V Režimu dovolená je vidět celé datum.

### Verze 0.35.1 – Čitelný text všude

- Šedé popisky, názvy oddílů, vysvětlivky a nápovědy v polích mají `Theme.muted` místo systémové šedé, která na barevných stránkách nestačila (3,0 : 1). Teď mají všude aspoň 4,5 : 1. Nové texty: `Theme.muted`, `NemoSection`, `Theme.hint`, ne `.secondary`.
- Text na barevné ploše (karty cílů, štítky, tlačítka) je bílý, nebo na světlých barvách tmavý: `Color.filled` a `Color.onFilled`. Tlačítka po přejetí řádku a sezónní výzva: `Color.underWhite`.
- Hodiny a baterie nahoře jsou nad tmavou scénou bílé (`clockOverScene`).
- Lupa na Dnes zůstává po odscrollování v barvě stránky.

### Verze 0.35.0 – Střídání domácích úkolů

- U úkolu pro víc lidí jde zapnout „Střídat se“. Úkol častější než týdně má celý týden (od pondělí) jeden člověk, ostatní se předávají po splnění (`ChoreRotation`).
- Pořadí se posune, jen když úkol udělal ten, kdo byl na řadě. Přeskočení, odložení ani pomoc druhého ho neposunou. Na dovolené zastupuje další v pořadí.
- Kdo je na řadě, se nikam neukládá: každý iPhone si to spočítá ze společné historie. Nastavení střídání je ve vlastním záznamu (`choreRotation`), schéma CloudKitu se nemění. Starší verze ukáže úkol jako společný.

### Verze 0.34.1 – Loga obchodů na věrnostních kartách

- Karta ukazuje logo obchodu na velké bílé ploše. Logo se pozná podle názvu karty (`LoyaltyCard.store`), takže se doplní samo u nových i starých karet a nic se neukládá. Neznámý obchod má dál první písmeno.
- Text na dlaždici i na celé obrazovce je tmavý nebo bílý podle toho, co se na barvě karty lépe čte.
- Loga jsou v `Assets.xcassets/shop-*`. Nové se přidá skriptem `tools/shops/render.js` a klíčem `logo` v `LoyaltyStores`.

### Verze 0.34.0 – Předsevzetí: rozdělení, termíny, ohlédnutí

- Roční číselný cíl se sám rozdělí na čtvrtletí, čtvrtletní na měsíce (`GoalSplit`). Nic se neukládá; co se nestihlo, se rozpočítá do zbytku, kdo je napřed, má zbytek lehčí.
- Kroky cíle můžou mít termín. Na Dnes je nejbližší krok, který jde rovnou odškrtnout. Tempo cíle s termíny se řídí jimi, ne jen uplynulým časem.
- Ohlédnutí za měsícem a rokem (`GoalLookback`): co vyšlo, co nejčastěji bránilo, co si vzít dál. Na Dnes se nabídne prvních 10 dní měsíce, za rok celý leden.
- Termíny kroků jsou ve vlastním záznamu (`goalExtras`), aby je starší verze aplikace u sdíleného cíle nesmazala. Schéma CloudKitu se nemění.

### Verze 0.33.4 – Oprava testů widgetů

- Testy, které kreslí widgety, nastavují velikost přes `pictureFamily` (`widgetFamily` je jen pro čtení). V aplikaci se nic nemění.

### Verze 0.33.3 – Prohlídky po termínu a čitelné barvy

- Prohlídka po termínu se do Připomínek vrátí vždy na začátku dalšího měsíce, dokud není zapsaná návštěva, i když byla připomínka odškrtnutá nebo smazaná.
- Připomínka prohlídky nikdy nepatří jen někomu, kdo už v domácnosti není.
- Drobné barevné písmo (štítky, stavy, procenta) má vždy dostatečný kontrast: přes den tmavší, v noci světlejší (`Color.readable`, `Contrast`).

### Verze 0.33.2 – Záhlaví bez mezistavů

- Záhlaví je buď celé, nebo jen proužek s názvem. Krátké stránky, které se posunou jen o kousek, ho nechají celé.
- Na zavřeném Duu, kde jsou tlačítka v boční liště, má proužek vlastní název.
- Domov › Členové: na šířku se zkrátí „Dnes volno“, ne jméno.
- Nové testy `NemoWidgetTests` nakreslí widgety ve dne a v noci do obrázků ve výsledcích testů.

### Verze 0.33.1 – Krajina do stran

- Na širokých displejích (otevřené Duo, telefon na šířku, iPad) pokračuje krajina dál, nezrcadlí se. Každé prostředí má vlastní levou a pravou stranu, například maják a mlýn, stan a kánoi, truhlu a vrak, žábu a želvu.
- Medúzy a rybičky v Útesu už neplavou za tlačítky v záhlaví.

### Verze 0.33.0 – Opravy z revize

- Záhlaví všech záložek kromě Dnes se při posunu stáhne do nízkého proužku s názvem (`SceneHeader`, `drivesSceneHeader()`); v Nákupu i při psaní. Přepínač stránek zůstává vidět. Na zavřeném Duu končí před boční lištou s tlačítky.
- Kalendář na Dnes je jeden řádek se sedmi dny, šipka otevře ostatní týdny a měsíc. Tlačítko + přidává na vybraný den.
- Barvy a scéna se řídí skutečným východem a západem slunce (`Daylight`, počítá se z data), dá se vypnout v Nastavení › Prostředí. Widgety mají stejné barvy a písmo (`LookPalette`, `WidgetLook`).
- Připomínka může mít hodinu a upozornění předem, večerní návyky mají vlastní čas. Vypínače notifikací, které nic nedělaly, jsou pryč.
- Ranní souhrn vychází ze stejného seznamu jako Dnes. Nikde už není červené „po termínu“.
- Oslovení, 7. pád a rod ve větách (`CzechName`), vlastní oslovení v profilu.
- Hledání prochází celou aplikaci. Dovolená může platit jen pro moje domácí práce.
- Nákup: „Sundat ze seznamu“, Zpět po odškrtnutí i smazání, čitelný text na světlých dlaždicích.
- Všechny podstránky a formuláře mají nový vzhled (`NemoList`, `NemoForm`), vybraná tlačítka jednu barvu. Období statistik je v stránce, ne nad ní.
- Pryč je „Obnovit ukázková data“.

### Verze 0.32.6 – Tlačítko + nahoře

- Tlačítko + na Dnes a v Domově je mezi tlačítky nahoře (jako v Cílech). Neplave už nad stránkou, takže na žádné velikosti displeje nic nezakrývá.

### Verze 0.32.5 – Hladká krajina a záhlaví

- Na širokých obrazovkách na sebe zrcadlené kopie krajiny navazují bez švu: terén končí u krajů vodorovně a kopie se stýkají přesně mezi pixely.
- V záhlaví ostatních záložek je Nemo níž, pod hodinami a tlačítky.
- Řádky v kartách jsou stejně vysoké se štítkem i bez něj (`Theme.rowHeight`).

### Verze 0.32.4 – Vyšší řádky

- Řádky v kartách (návyky, úkoly doma, připomínky, seznam pro uklízečku, Domov › Členové, Další) jsou vyšší a mají víc místa kolem textu i mezi názvem a štítky.

### Verze 0.32.3 – Stejné rámečky, větší mezery

- Karty mají nahoře i dole stejně zakulacené rohy a stejně světlý okraj, na všech stránkách (`Theme.corner`).
- Na Dnes jsou mezi kartami větší mezery.

### Verze 0.32.2 – Věta dne pod pozdravem

- Datum a věta dne jsou na Dnes zase hned pod pozdravem, na vlastní skleněné destičce, aby se daly přečíst nad každou scénou.

### Verze 0.32.1 – Návyky zase jako seznam

- Návyky na Dnes jsou řádky v kartě jako úkoly doma, včetně přejetí prstem („Na zítra“, „Přeskočit“, „Splněno“).

### Verze 0.32.0 – Živá záhlaví, 3D sklo, přehlednější Domov

- Domov, Nákup, Cíle i Další mají nahoře stejnou pohyblivou scénu jako Dnes, vyšší a s celým okolím. Klepnutím Nemo udělá kotoul.
- Na širokých obrazovkách (iPad, rozložený nebo otočený iPhone) krajina pokračuje do stran zrcadlenými kopiemi, takže se obloha ani Nemo neořezávají a pozdrav na Dnes leží vždy v obloze.
- Karty, tlačítka, dny v kalendáři a dlaždice mají vzhled 3D skla (`Glass.swift`); tlačítko + je na iOS 26 systémové Liquid Glass. S „Omezit průhlednost“ jsou karty plné.
- Domov › Členové: kdo dnes nic nemá, zabírá jeden řádek „Dnes volno“; u ostatních je počet úkolů. Budoucí úkoly otevírá tlačítko s kalendářem u jména.

### Verze 0.31.4 – Dlaždice při hledání v nákupu

- Při psaní do pole „Potřebuji…“ se místo malých štítků ukazují dlaždice odpovídajících položek, stejné jako v nabídce (klepnutí = na seznam, barevná už na seznamu je, podržení = nabídka).
- Množství („2 ks“, „500 g“) se po nakoupení smaže. Ostatní slova poznámky („bez laktózy“) zůstávají.

### Verze 0.31.3 – Skleněná ikona

- Ikona je celá ve 3D skle: lesklý Nemo, prosklený domeček a průhledná vlna, pod kterou je vidět. Platí pro denní, noční i tónovanou verzi.

### Verze 0.31.2 – Nová ikona

- Ikona aplikace odpovídá novému vzhledu: Nemo ze scén plave před domečkem. V tmavém režimu plochy je noční verze se svítícími okny, k tónovaným ikonám šedá předloha.

### Verze 0.31.1 – Čitelný text nad scénou

- Na Dnes leží na scéně už jen pozdrav, a to nahoře v obloze vedle tlačítek. Datum a věta dne jsou na kartě s počty.
- Naležato a na iPadu je pozdrav i datum nad obrázkem na klidném pozadí, scéna je karta pod nimi.
- Záhlaví ostatních záložek má pod názvem silnější přechod.

### Verze 0.31.0 – Nový vzhled

- Mění se jen vzhled, funkce zůstávají. Nahoře na Dnes je pohyblivá scéna s Nemem, ostatní záložky mají v záhlaví její klidný pruh.
- Čtyři prostředí (Zátoka, Útes, Jezírko, Horské jezero), výběr v Nastavení › Vzhled › Prostředí. Každé má ráno (od 5), den (od 10), západ slunce (od 18) a noc (od 21); podle hodin se mění i barvy celé aplikace (`Look.swift`).
- Režim „Podle denní doby“ je výchozí: v noci tmavý, jinak světlý. Kdo si režim dřív vybral sám, tomu zůstává.
- Návyky na Dnes jsou barevné karty: kolečko splní, klepnutí otevře úpravu, podržení nabídne „Na zítra“ a „Přeskočit“ (dřív přejetí prstem).
- Scény kreslí `tools/scenes` (viz README tam); v aplikaci je skládá a hýbe s nimi Core Animation (`SceneView.swift`). Při „Omezit pohyb“ scéna stojí.
- Nadpisy písmem Instrument Serif (licence OFL, v `Resources/Fonts`).

### Verze 0.30.1 – Pro uklízečku: sbalení a vyprázdnění

- Zkopírováním se nehotové úkoly ze seznamu smažou. Omyl vrátí „Zpět“ v oznámení dole. Část „Hotovo“ zůstává.
- Tlačítko pro kopírování je jen nenápadný řádek „Zkopírovat a vyprázdnit“.
- Klepnutím na nadpis se sekce sbalí na jeden řádek s počtem úkolů; každý iPhone si to pamatuje.

### Verze 0.30.0 – Nákup až ve slevě
- V detailu položky je přepínač „Až bude ve slevě“, dlaždice na seznamu pak má v rohu kolečko %.
- Po koupení se označení samo zruší. Vypnout jde v Nastavení › Funkce.

### Verze 0.29.0 – Pro uklízečku

- Nová sekce na Dnes hned pod úkoly doma (před Připomínkami): samostatný seznam úkolů pro uklízečku. Průběžně se do něj připisuje a „Zkopírovat seznam“ dá všechny nehotové úkoly do schránky jako odrážky.
- Odškrtnuté úkoly (po jednom nebo „Vše hotovo“) se schovají pod „Hotovo“, nekopírují se a klepnutím se vrátí na příští úklid.
- Nejsou to úkoly domácnosti: nemají místnost, datum ani osobu a nepočítají se do statistik, akvárka, počtů na Dnes, widgetů ani souhrnů.
- Seznam je sdílený s domácností (`CleanerTask`, vlastní druh záznamu). Starší verze aplikace ho ignorují.
- Vypínač Nastavení › Funkce › Pro uklízečku.

### Verze 0.28.0 – Nesplněné se přesune na dnešek

- Co se nesplní ve svůj den, je druhý den samo v Dnes: úkoly doma i návyky, se štítkem „Přesunuto · včera“ (bez červené). Na původním dni už v kalendáři nejsou. Platí hned i pro to, co zůstalo nesplněné před aktualizací.
- Návyk naplánovaný i na dnešek se ukáže jen jednou. Návyk, který dnes v plánu není, zůstane v Dnes, dokud se nesplní, nepřeskočí nebo nepřijde jeho další den. Pozdní splnění se zapíše k původnímu dni, takže série nespadne.
- Pozdě splněný úkol zůstane ten den v Dnes jako hotový a v kalendáři je v den, kdy se opravdu udělal.
- Uložená data se nepřepisují (`CarryOver.swift` jen počítá, kde se co ukáže), takže akvárko, statistiky a rozvrh opakování fungují jako dřív.
- Návyky „3× týdně“ se nepřesouvají (nemají pevný den). Připomínky na určitý den se dál mění na připomínky bez termínu.

### Verze 0.27.0 – Dny spolu

- Nová položka v Další „Dny spolu“: datum začátku vztahu a svatby (stačí jedno), počet dní, roky + měsíce + dny, nejbližší výročí a kulatý počet dní (100, 500, pak každá tisícovka). První den se počítá jako 0.
- Widget „Dny spolu“: malý, střední a na zamčenou obrazovku (obdélník, kolečko, řádek). V nastavení widgetu se vybírá, jestli počítá od začátku vztahu, nebo od svatby. O půlnoci se přepne sám.
- Data jsou sdílená s domácností (`TogetherDate`, jeden záznam pro vztah a jeden pro svatbu). Starší verze aplikace je ignorují.
- Vypínač Nastavení › Funkce › Dny spolu.

### Verze 0.26.12 – Koření a dochucovadla

- Nové oddělení v Nákupu „Koření a dochucovadla“ 🧂 hned za Trvanlivými (jako v Cookidoo). Patří sem sůl, pepř, koření a bylinky sušené, bujón, ocet, sójová omáčka, kečup, hořčice, majonéza, tatarka, pesto a další; katalog doplněn o běžná koření (majoránka, tymián, kari, kurkuma, nové koření…).
- Položky, které už domácnost má v Trvanlivých, se do nového oddělení přesunou (jen přesné názvy z katalogu).
- Starší verze aplikace nové oddělení neznají: ukládá se pro ně jako Trvanlivé, takže je nepřečtou špatně ani nesmažou.

### Verze 0.26.11 – Sloučení zdvojených profilů, emoji na Dnes

- Profily se stejným jménem (např. dva „Matěj“ po připojení k domácnosti) se při otevření aplikace sloučí do jednoho. Úkoly, přiřazení, historie splnění, cíle, karty, nákup i prohlídky přejdou na ponechaný profil. Ponechá se ten víc používaný, takže oba iPhony vyberou stejný. Nic se nemaže: druhý profil zůstane uložený jako odebraný s odkazem, kam se sloučil, a co na něj později ukáže (starší verze aplikace), se přesune znovu. Těsně předtím se uloží denní automatická záloha.
- Nadpisy na Dnes a počty nahoře mají emoji 🌿 návyky, 🏡 domov, 📝 připomínky (stejně jako widget).
- Odstraněna nepoužívaná obrazovka pořadí kategorií.

### Verze 0.26.10 – 📝 u připomínek ve widgetu

- Malý widget s počty: 🌿 návyky, 🏡 domov, 📝 připomínky.

### Verze 0.26.9 – Emoji v malém widgetu

- V malém widgetu s počty je u návyků 🌿 a u domova 🏡 (její volba); připomínky mají zatím ikonku seznamu.

### Verze 0.26.8 – Ikonky v malém widgetu

- Malý widget s počty úkolů má u návyků, domova a připomínek místo barevné tečky ikonku (list, domeček, seznam) v barvě kategorie, stejnou jako nadpisy na Dnes.

### Verze 0.26.7 – Dva sloupce na šířku, připomínka na určitý den

- Na šířku se zase ukazují dva sloupce (Dnes i ostatní karty). Šířka okna se četla uprostřed otáčení a zůstala stará; teď rozhoduje orientace iPhonu (na iPadu okno) a kontroluje se znovu po otočení.
- Připomínka může mít „Na určitý den“: ukáže se na Dnes až v ten den. Když ji neodškrtneš, nezčervená jako po termínu, jen zůstane na Dnes bez termínu. Do akvárka se připomínky nepočítají.

### Verze 0.26.6 – Automatická záloha

- Jednou denně (při otevření aplikace) se celá domácnost uloží do tohoto iPhonu, ne do iCloudu, takže ji chyba synchronizace nemůže smazat. Zálohy se drží 14 dní.
- Nastavení › Data › Automatické zálohy: seznam dní, klepnutím a potvrzením se domácnost vrátí do stavu z toho dne (nahradí data u obou členů).
- Domácnost, která se teprve stahuje z iCloudu (bez členů a úkolů), se nezálohuje.
- Vypínač v Nastavení › Funkce › Automatická záloha.

### Verze 0.26.5 – Dnes v pevném pořadí

- Dnes má vždy sekce Návyky, Domov a Připomínky v tomto pořadí (nastavení pořadí zmizelo). Nahoře nad seznamem je řazení (Podle času / Abecedně / Podle osob) a výběr osob (Všichni / Já / ostatní).
- Ukázkové úkoly z verze 0.2, které obnova v 0.26.2 vrátila z Koše, jdou zpátky do Koše (`Planner.demoHomeTasks`: úkoly doma „vytvořené“ před vznikem aplikace); obnova je už nikdy nevrátí.

### Verze 0.26.4 – komu chodí připomínky prohlídek

- U každé osoby v Preventivních prohlídkách jde vybrat, kterým uživatelům NEMO chodí její připomínky „… – objednat …“ (do Připomínek i jako upozornění). Výchozí: člen domácnosti sobě, ostatní (děti) všem. Otevřené připomínky se hned přizpůsobí (`CheckupRecipients`, sdílený záznam).

### Verze 0.26.3 – připomínka prohlídky se vrátí

- Když prohlídka říká „připomenuto“, ale samotná připomínka v Připomínkách chybí (ztratila se při synchronizaci dvou iPhonů), NEMO ji vytvoří znovu se stejným id. Smazanou ručně nechá v Koši.

### Verze 0.26.2 – úkoly doma zpátky

- Oprava ztráty dat: stará jednorázová úprava z verze 0.3 („přesunout ukázkové úkoly do Koše“) se spouštěla na každém nově nainstalovaném iPhonu a přesunula do Koše všechny úkoly domácnosti – přes iCloud oběma. Je odstraněná.
- Jednou na každém iPhonu se úkoly doma, které skončily v Koši najednou za posledních 7 dní (víc než 2 během pár sekund, místnost pořád existuje), vrátí zpátky (`Planner.massDeletedHomeTasks`, `restoreLostChores0262`).
- Koš má tlačítko „Obnovit vše“.

### Verze 0.26.1 – Dnes podle správné osoby

- Připomínka pro někoho jiného (např. „Bára – objednat gynekologie“ z prohlídek) se už neukazuje na Dnes ostatním, ani pod jejich jménem.
- Úkoly přidělené mému jmenovci (starý duplicitní profil se stejným jménem) se počítají jako moje (`AppStore.myMemberIDs`), takže je Matěj vidí u sebe.
- „Podle osob“: nic nezmizí – úkol pro profil, který není v seznamu, je ve skupině Ostatní.

### Verze 0.26.0 – bouře v akvárku

- Zatřes telefonem: přes celou obrazovku se objeví akvárko, voda se přelévá ze strany na stranu, víří písek a bubliny, Nemo se kutálí a pak se zamotaně ozve („Hej! Kdo to tu třese? 😵‍💫“). Zvuk + silná vibrace, klepnutím nebo po 4 s zmizí (`ShakeAquariumOverlay`, `UIWindow.motionEnded`).
- Vypínač Nastavení › Funkce › Zatřes akvárkem. S omezeným pohybem jen klidné akvárko s hláškou.

### Verze 0.25.3 – akvárko vpravo

- Statistika na šířku: akvárko je nahoře v pravém, širším sloupci (pod ním návyky a domov); vlevo souhrn, Týden s Nemem a mušle.
- Na výšku je akvárko první.
- Dva sloupce (na všech záložkách) jen když je celé okno na šířku – velký iPhone na výšku už nemá dva sloupce.

### Verze 0.25.2 – Další jde klikat

- Oprava: položky v záložce Další (a odkazy v Nastavení uvnitř ní) nereagovaly na klepnutí. Bubliny se teď praskají přes UIKit rozpoznávač na okně, který klepnutí nebere tlačítkům; Další používá tlačítka + `navigationDestination`.

### Verze 0.25.1 – víc rybiček

- Poslat rybičku (Domov › Členové): usměvavá 😊, zamilovaná 😍, povzbudivá 💪 a zamračená 😠. Neznámá nálada ze starší/novější verze dorazí jako usměvavá.
- Záložka Cíle se otevírá na stránce Statistika (přepínač Statistika | Předsevzetí).

### Verze 0.24.0 – nákup na zamčené obrazovce v obchodě

- Nový widget „Nákup v obchodě“ na zamčenou obrazovku (obdélník, řádek nad hodinami, kolečko). Ukazuje nákupní seznam jen ve chvíli, kdy jsi v obchodě; jinde je prázdný.
- Obchody = pobočky vybrané u věrnostních karet (max. 20). S polohou „Vždy“ je NEMO hlídá samo (`LoyaltyReminders`, region monitoring): při příchodu zapíše `ShopPresence` do App Group, obnoví widget a pošle připomínku karty; po odchodu (nejpozději za 2 hodiny) seznam zmizí. Bez „Vždy“ zůstávají původní polohová upozornění na kartu.
- Vypínač Nastavení › Funkce › Nákup na zamčené obrazovce, pod ním stav polohy a tlačítko Povolit polohu Vždy.

### Verze 0.23.0 – nová spodní lišta

- Záložky zleva: Dnes · Domov · Nákup · Cíle · Další. Statistika je stránka v Cílech (bez Cílů v Dalším).
- Nová záložka Další (`MoreView`): nahoře Nastavení, pod tím funkce – Návyky, Narozeniny a výročí, Věrnostní karty; sem budou přibývat další. Nastavení zůstává i pod ⚙️ na Dnes.
- Dnes: nové řazení „Podle osob“ – sekce já, ostatní členové a Kdokoli (společný úkol je u obou; návyky a připomínky jsou moje).

### Verze 0.22.13 – akvárko čeká týden

- Nesplněný úkol doma zakalí vodu až po týdnu ležení po svém datu (dřív 3 dny). Počítají se úkoly propadlé nejvýš 21 dní zpátky; odložené a dny dovolené ne. Návyky beze změny.

### Verze 0.22.12 – akvárko dává úkolům čas

- Nesplněný úkol doma zakalí vodu až když leží nesplněný 3 dny po svém datu (odložené úkoly mají nové datum, takže se nepočítají). Počítají se úkoly propadlé nejvýš 14 dní zpátky; dny dovolené ne.

### Verze 0.22.11 – ikonku cíle vybírá Nemo

- V editoru cíle už není mřížka ikonek. Nemo vybere Apple ikonku podle toho, co napíšeš („Uběhnout půlmaraton“ → běžec, „Ušetřit 50 000 Kč“ → bankovka, `Goals.suggestedSymbol`). Klepnutím na ikonku si můžeš vybrat jinou ručně.

### Verze 0.22.10 – víc Apple ikonek u cílů

- V editoru cíle „Další ikonky…“: asi 140 Apple ikonek (SF Symbols) po tématech (Sport, Zdraví, Peníze, Učení, Domov, Cesty, Návyky) s hledáním.

### Verze 0.22.9 – Statistika: období dole

- Statistika ukazuje výchozí Měsíc; Týden | Měsíc | Rok se přepíná v plovoucím přepínači dole (nahoře už nejsou dva přepínače pod sebou).

### Verze 0.22.8 – Nákup zase s tlačítkem Karty

- Přepínač „Nákupní seznam | Věrnostní karty“ vrácen zpět (její přání: přepínač jen u Cílů); karty se otevírají tlačítkem Karty jako dřív.

### Verze 0.22.6 – Cíle: Předsevzetí | Statistika

- Na iPhonu má záložka Cíle nahoře přepínač „Předsevzetí | Statistika“ (jako „Členové | Místnosti“ v Domově) místo tlačítka Statistiky.

### Verze 0.22.5 – import čte Claude

- S uloženým klíčem Claude (Nastavení › Funkce) přečte celý exportovaný seznam najednou: krátké názvy v 1. pádě („staršího pečiva“ → Pečivo), oddělí smetanu na vaření od šlehačky, převede jednotky, sečte stejné věci a dá oddělení i ikonku. Bez klíče (nebo když selže) zůstávají vlastní pravidla.
- Pravidla: smetana ke šlehání → Šlehačka, pečivo, houby (🍄) v katalogu.

### Verze 0.22.4 – import podle skutečného exportu z Cookidoo

- Nadpisy oddělení z Cookidoo (VELKÝMI PÍSMENY) se přeskočí.
- „400 gramů sekaných rajčat“ → Rajčata, 400 g; „1 čajová lžička soli“ → Sůl, 1 lžička; „0.5 čajové lžičky mletého černého pepře“ → Pepř, 0,5 lžička.
- Názvy, které katalog nezná, převede AI do základního tvaru.

### Verze 0.22.3 – odškrtnuté rovnou do Naposledy nakupované

- Odškrtnutá položka zmizí ze seznamu a jde rovnou do „Naposledy nakupované“; sekce „Koupeno“ už není. Omyl vrátíš klepnutím na položku v Naposledy nakupované.

### Verze 0.22.2 – anglické recepty a odhad množství

- Anglické názvy při importu Nemo přeloží (vestavěný slovník ~200 surovin, zbytek Claude/Apple Intelligence): „all-purpose flour“ → Hladká mouka, „cream cheese“ → Žervé.
- Americké jednotky přepočítá: 1 cup = 240 ml, 1 oz = 28 g, 1 lb = 454 g, stick másla = 113 g, tbsp/tsp → lžíce/lžička, zlomky „1 1/2“.
- Různé jednotky Nemo odhadne a sečte: lžíce ≈ 15 g/ml, lžička ≈ 5, hrnek ≈ 240, stroužek ≈ 5 g, hrst ≈ 30 g… výsledek s „cca“ („100 g“ + „2 lžíce“ → „cca 130 g“). Kusy a gramy se nesčítají.

### Verze 0.22.1 – import sčítá množství

- „300g malin“ → položka Maliny s poznámkou „300 g“.
- Stejná surovina víckrát v importu se sečte (200 g + 300 g = 500 g, 600 g + 0,5 kg = 1,1 kg, 2 ks + 2 ks = 4 ks). Nesčitatelné jednotky zůstanou vedle sebe („2 lžíce + 100 g“).
- Když už položka v nákupním seznamu je, množství z importu se k ní přičte.

### Verze 0.22.0 – nákupní seznam z Cookidoo

- V Cookidoo (nebo Poznámkách, Zprávách…) Nákupní seznam › Sdílet › **NEMO home**. Po otevření NEMO se ukáže, co Nemo v seznamu našel; odškrtneš, co doma máš, a „Přidat“.
- Nebo v Nákupu tlačítko ⬇︎ (vedle sdílení) › Vložit zkopírovaný text.
- Rozumí řádkům jako „300 g mrkve“, „Mouka hladká 500 g“, „2 cibule“, „česnek (2 stroužky)“, množství jde do poznámky, stejné věci z více receptů se sloučí („2 ks + 2 ks“). Nadpisy, odkazy a odškrtnuté řádky přeskočí.
- Nový cíl v projektu: rozšíření **NemoShare** (cz.nemohome.app.share, App Group group.cz.nemohome.app). Po `xcodegen` ho Xcode podepíše automaticky stejným týmem.
- Vypínač v Nastavení › Funkce › Import nákupu (Cookidoo).

### Verze 0.21.4 – odhad oddělení a ikonky u neznámých položek

- Položka, kterou katalog nezná, dostane oddělení a ikonku podle slov v názvu: „Jahodový jogurt Activia“ → Mléčné 🥛, „Granule pro kočku“ → Ostatní, „Vepřový řízek“ → Maso, „Mražené maliny“ → Mražené.
- Když ani to nepomůže a je k dispozici Apple Intelligence nebo Claude (Nastavení › Funkce), zeptá se ho Nemo na oddělení a ikonku. Posílá se jen název položky.

### Verze 0.21.3 – diktování nepřepisuje předchozí položky
- Po pauze v mluvení nebo po novém klepnutí na mikrofon se nadiktované věci přidávají za předchozí místo přepsání.

### Verze 0.21.2 – klávesnice v Nákupu
- Klepnutí do pole „Potřebuji…“ v Nákupu zase otevře klávesnici (klepnutí na pole už nepohltí gesto okolo).

### Verze 0.21.1 – víc možností v check-inu
- Check-in má 30 klikacích odpovědí ve skupinách Co se daří / Co drhne / Co dál a pole pro vlastní odpověď (u cíle se pak nabízí znovu ve skupině Moje).

### Verze 0.21.0 – cíle v akvárku, check-in z upozornění
- Ikony cílů jako Apple ikonky (bílý symbol na barevném zaobleném čtverci), i ve výběru ikon.
- Check-in z upozornění: podržením vybereš 🤩/🙂/😐/😕 a uloží se rovnou, klepnutí otevře celý check-in. Jedno upozornění na každý cíl.
- „Jak se daří?“: klikací odpovědi (Daří se, Nemám čas, Chybí motivace, Potřebuju pomoc…) k poznámce; v detailu cíle přehled „Jak se dařilo“.
- Akvárko: check-iny čistí vodu a oživují ho; splněné cíle přidají rostliny a poklad (měsíční 🎖️, čtvrtletní 🥇, roční 🏆 nejvíc), napůl splněné polovinu.
- iPhone na šířku: už žádná záložka „Více“ (rozhoduje typ zařízení, ne šířka).
- Domov: Narozeniny a výročí a Pozvat do domácnosti jdou zase otevřít.

### Verze 0.20.7 – diktování celé věty bez pauz
- Věta řečená jedním dechem („chci koupit tuňáka rýži dvě mléka“) se rozdělí na jednotlivé věci i bez „a“ a čárek: Tuňák, Rýže, Mléko (2 ks).
- Číslo patří k věci za ním, „bez laktózy“ jde do poznámky, přídavná jména zůstanou u věci („dobrý čaj“). Neznámé fráze zůstanou pohromadě.

### Verze 0.20.6 – bez záložky Více, bez dvojích profilů
- iPhone: když je zapnutý Nákup (nebo Karty) i Cíle, Statistiky se přesunou na tlačítko vlevo nahoře v Cílech, aby nevznikla nefunkční záložka „Více“.
- Dvojí profily (stejné jméno z doby před propojením domácnosti), které nikdo nepoužil, se nikde neukazují: členové, filtr na Dnes, nastavení, výběr ve widgetu (`NemoState.usedMembers`).

### Verze 0.20.5 – sezónní výzvy znovu
- Jednorázově na každém iPhonu: zapomenou se odpovědi na sezónní výzvy („Teď ne“ i přijaté), takže se aktuální výzva znovu nabídne na Dnes (nebo nabídne přidat se, když ji už někdo vede).

### Verze 0.20.4 – místnost vedle dlaždic na šířku
- Domov na šířku: klepnutí na místnost posune dlaždice doleva (2 sloupce) a místnost se otevře vpravo. Otevřená dlaždice je zvýrazněná, křížek nebo nové klepnutí ji zavře.

### Verze 0.20.3 – jen místnosti s úkoly
- Domov › Místnosti ukazuje jen místnosti, kde jsou úkoly. Prázdné jsou schované pod dlaždicí „Prázdné místnosti (N)“.

### Verze 0.20.2 – statistika jen s používanými profily
- Statistiky › Domácnost ukazují jen profily, které něco udělaly (staré prázdné profily zmizí).

### Verze 0.20.1 – diktování nákupu přes Claude
- Na iPhonu bez Apple Intelligence může nadiktovaný nákup upravit Claude v cloudu: správné tvary, opravené přeslechy, rozdělené věci, množství do poznámky.
- API klíč se vkládá v Nastavení › Funkce › Claude (AI v cloudu); je jen v Klíčence iPhonu. Tlačítko Vyzkoušet ověří, že funguje.
- Posílá se jen nadiktovaná věta a obvyklé názvy věcí. Bez klíče, bez internetu nebo při chybě se použijí vlastní pravidla.
- Vypínač „Diktování přes Claude“ v Nastavení › Funkce.

### Verze 0.20.0 – Cíle a předsevzetí
- Nová záložka **Cíle**: roční, čtvrtletní a měsíční cíle. Nic se neodškrtává denně, jen check-in jednou týdně nebo měsíčně.
- Tři druhy měření: číslo (12 knih, 50 000 Kč), kroky (seznam dílčích kroků) a pocit (1–5).
- Barevné dlaždice s kroužkem pokroku a proužkem „pokrok vs. čas“ (značka ukazuje, kde bys měla být dnes). Stav: Napřed / Na dobré cestě / Trochu pozadu / Splněno.
- Souhrn roku nahoře, filtr podle období, detail s grafem průběhu (proti rovnoměrnému plánu), kroky, historie check-inů a série check-inů v řadě.
- Check-in: nálada 😣–🤩, aktuální číslo, odškrtnutí kroků, poznámka. Po skončení období vyhodnocení (Splněno / Napůl / Nevyšlo) a možnost pokračovat v dalším období.
- Karta na Dnes, odznak na záložce a upozornění v 18:00 v den check-inu. Nápady na cíle pro rychlý start. Cíl může být soukromý nebo sdílený s domácností.
- Vypínač v Nastavení › Funkce. Nový druh záznamu `goal` nepotřebuje změnu schématu CloudKit.

### Verze 0.19.4 – Domov na šířku bez čáry
- Domov na šířku: levý sloupec (Členové) už nekreslí vlastní pozadí, takže uprostřed nahoře nevzniká předěl.

### Verze 0.19.3 – potvrzení dole, přesnější diktování
- Potvrzovací hláška (např. po splnění úkolu) se ukazuje úplně dole nad lištou záložek, vedle tlačítka +.
- Diktování nákupu bez AI: opraví drobné přeslechy („jogurd“ → Jogurt) a rozdělí věci řečené jedním dechem („mléko chleba vejce“).

### Verze 0.19.2 – diktování nákupu s Apple Intelligence
- Nadiktovaný nákup po krátké pauze zpracuje Apple Intelligence přímo v telefonu (FoundationModels, iOS 26): rozdělí věci, dá je do 1. pádu, množství do poznámky a názvy srovná s vašimi položkami a katalogem. Bez Apple Intelligence se použijí dosavadní pravidla.

### Verze 0.19.1 – widgety se vejdou, velké widgety na iPadu
- Widget s úkoly počítá místo i s mezerami mezi kategoriemi, takže text nepřetéká; menší ikonky a řádky.
- Na iPadu extra velký widget: úkoly ve dvou sloupcích, nákup ve třech.

### Verze 0.19.0 – verze pro iPad
- Aplikace i widgety běží nativně na iPadu (všechny orientace, Split View). Na iPadu se záložky dají přepnout na postranní panel; obrazovky používají široké rozložení podle šířky okna.

### Verze 0.18.2 – vypínání funkcí, čistší karty
- Nastavení › Funkce: každý si v telefonu může vypnout Nákupní seznam, Věrnostní karty, Narozeniny a výročí, Sezónní výzvy, Akvárko, Týden s Nemem a Nápady od Nema (data zůstávají). Bez nákupu mají karty vlastní záložku. Každá nová funkce dostane svůj přepínač.
- Karty se z Nákupu otevírají rovnou přes celou obrazovku.
- Kód z fotky se ořízne a překreslí digitálně; původní fotka se neukládá ani neukazuje (jen výřez kódu, který appka neumí nakreslit). Na dlaždici je počáteční písmeno obchodu v jeho barvě na bílém kolečku.

### Verze 0.18.1 – karty nahoře v Nákupu
- Tlačítko „Karty“ vlevo nahoře v Nákupu (místo „Vše koupeno“) otevře věrnostní karty; sekce pod seznamem zmizela.

### Verze 0.18.0 – věrnostní karty
- Nákup › **Věrnostní karty**: pastelové dlaždice v barvě obchodu, filtr podle druhu obchodu (Supermarkety, Drogerie, Lékárny…), dlaždice „+ Karta“.
- Přidání vyfocením nebo z galerie; čárový/QR kód a název obchodu se přečtou přímo v telefonu (Vision). Jde i jen opsat číslo.
- Klepnutí ukáže kartu přes celou obrazovku s ostrým kódem (EAN kreslí appka sama, QR/Code 128/PDF417/Aztec přes Core Image) a jasem na maximum.
- U karty jde vybrat pobočky v okolí (Apple Mapy); když k nim přijdeš, přijde upozornění „Jsi u obchodu… Nechceš použít kartu?“ a klepnutí kartu otevře. Sleduje iOS (max. 20 nejbližších poboček), stačí poloha „Při používání“.
- Karta je sdílená s domácností, nebo jen tvoje (přepínač v úpravách). Nový druh záznamu `loyaltyCard`, bez změny CloudKit schématu.

### Verze 0.17.4 – mazání položek z nabídky
- Dlouhé podržení dlaždice v „Potraviny a další“ → „Smazat z nabídky“: položka zmizí z katalogu, návrhů i „Naposledy nakupované“ pro celou domácnost. Smazání vestavěné položky ji skryje, vlastní položka se odstraní.
- Pod katalogem „Smazané položky (N)“ vrátí skryté zpět; napsat nebo nadiktovat ji jménem ji vrátí taky.

### Verze 0.17.3 – přeskočení doma akvárku neškodí
- „Přeskočit“ u úkolu doma znamená, že teď není potřeba: akvárko to nezhorší. Přeskočený návyk nebo úkol ze sezónní výzvy dál ubírá čtvrtinou.

### Verze 0.17.2 – spolehlivější diktování, výzva pro toho, kdo ji přijme
- Diktování nákupu: vynechá úvod („chci koupit“, „potřebuju“…), vrací tvary do 1. pádu podle vlastních položek a katalogu („tuňáka“ → Tuňák, „rýži“ → Rýže), číslo dá do poznámky jako „2 ks“; rozpoznávání dostane nápovědu se jmény položek.
- Sezónní výzva: úkoly dostane ten, kdo ji přijal; když ji přijme i druhý, karta ukáže „X už výzvu přijal(a). Přidáš se?“ a po přijetí jsou úkoly přiřazené oběma.

### Verze 0.17.1 – ranní souhrn jako seznam, přehlednější widget
- Ranní souhrn ve stylu „Výpis“ má každou položku na vlastním řádku (• …) pod nadpisem kategorie; stejný úkol ve více místnostech se ukáže jednou s „(3×)“.
- Widget s úkoly má mezeru mezi kategoriemi (návyky, domov, připomínky).

### Verze 0.17.0 – narozeniny a výročí, noční akvárko
- Domov › Členové › **Narozeniny a výročí**: narozeniny, svátky, výročí a další data (s rokem nebo bez), nápad na dárek.
- Připomenutí týden předem (i s nápadem na dárek) a v den D v čase ranního souhrnu; na Dnes karta s blížícími se daty (7 dní) a tlačítko „Dárek do nákupu“.
- Data jsou sdílená s domácností (nový druh záznamu `occasion`, bez změny CloudKit schématu).
- Akvárko od 20:00 do 6:00 usíná: tmavá voda, měsíční svit, svítící medúzy a pomalejší rybky.

### Verze 0.16.0 – sezónní místnost, čí úkoly, větší Nemo
- Přijatá sezónní výzva je dočasná místnost: vždy první, přes celou šířku, v barvách sezóny, s postupem a počtem dní do konce. Aktivní je vždy jen jedna; po velkém dni zmizí a nesplněné úkoly se přeskočí.
- Splněná výzva = bonus do akvárka (počítá se jako 10 úkolů doma + poklad se znakem výzvy). Nesplněné úkoly a návyky za poslední týden akvárko kalí; přeskočení jen čtvrtinou.
- Jednorázově: Báře se vánoční výzva nabídne znovu (už přijaté vánoční úkoly se přesunou do nové vánoční místnosti, nic se nemaže).
- Dnes: volba „Úkoly: Všech / Moje / člen“ u seznamu; cizí úkoly domácnosti se nepočítají do „Dnes tě čeká“.
- Řádek s nákupem na kartě Dnes je celý klikací (otevře Nákup).
- Větší a detailnější Nemo (paprsky ploutví, lesk, duhovka, pusinka).

### Verze 0.15.1 – akvárko potřebuje péči
- Když pár dní nic nesplníš, voda v akvárku se zakalí, na skle rostou řasy, rostliny povadnou, rybky se schovají a Nemo zpomalí. Stačí zase něco splnit a vyčistí se. Dny dovolené se nepočítají; nově začínající uživatel není trestán.

### Verze 0.15.0 – Nemovo akvárko
- Ve Statistikách je živé akvárko: každých 5 úkolů doma zasadí rostlinku (řasy, korály, sasanky…), každých 10 splněných návyků přivede nového kamaráda (rybka, ježík, krevetka, chobotnička, želva…), každých 10 mušlí jedna mušle na dno a odznaky přidávají poklady. Čím víc toho za týden uděláš, tím víc bublinek. Nic se neodebírá.
- Pod akvárkem je vidět, co přibude příště. Na Nema i kamarády jde klepnout.

### Verze 0.14.0 – Nemo klaun, sezónní výzvy
- Nemo je kreslený klaun očkatý; každé klepnutí jiný zvuk (4 hlasy). Když ho někdo klepe moc rychle (7× za 3 s), zezelená, zakymácí se a poblinká.
- Úkol pro víc lidí ukazuje všechny ikonky překryté přes sebe.
- Sezónní výzvy na kartě Dnes: Vánoce, Velikonoce, Jarní úklid, Hurá na prázdniny, Podzimní hnízdění. „Přijmout výzvu“ naplánuje tematické úkoly do domácnosti před velkým dnem (do odpovídající místnosti), „Teď ne“ výzvu skryje.

### Verze 0.13.8 – odznak u Nákupu
- Nastavení › Vzhled › „Počet položek u karty Nákup“: zapíná/vypíná červené číslo na kartě Nákup.

### Verze 0.13.7 – košík, množství, zprávy o nákupu, zvuk rybičky
- Koupené věci sjedou dolů do „Koupeno“ (přeškrtnuté, klepnutím zpět na seznam) a tlačítko „Vyčistit koupené“ je odklidí do „Naposledy nakupované“.
- Detail potraviny: množství s předvolbami (1×, 2×, 500 g, 1 kg, 1 l…) a tlačítky −/+ (u gramů po 100).
- Když někdo jiný přidá něco do nákupu, přijde nenápadné upozornění bez zvuku (vypnutelné v Notifikacích).
- Klepnutí kamkoli do pole „Potřebuji…“ otevře klávesnici.
- Nemo při dotyku udělá „blub-blip“.

### Verze 0.13.6 – co v ranním souhrnu
- Nastavení › Notifikace › „Co v ranním souhrnu“: návyky, domácnost, připomínky, nákupní seznam; „Jen počet“ nebo „Výpis“ (jména věcí). Pod volbami ukázka na dnešek.

### Verze 0.13.5 – skrývací „Naposledy nakupované“
- Sekci „Naposledy nakupované“ jde klepnutím na nadpis skrýt a znovu ukázat; aplikace si stav pamatuje.

### Verze 0.13.4 – úprava položek katalogu
- Dlouhým podržením jde upravit i kterákoli vestavěná položka katalogu (název, ikonka, kategorie, poznámka). Přejmenovaná položka nahradí původní dlaždici.

### Verze 0.13.3 – jedna otevřená kategorie
- V katalogu Nákupu je rozbalená vždy jen jedna kategorie; otevření jiné zavře předchozí.

### Verze 0.13.2 – nákup na kartě Dnes
- Na kartě Dnes je nahoře krátký řádek „V nákupním seznamu jsou 3 položky“ (jen když něco je); klepnutím otevře Nákup.

### Verze 0.13.1 – poznámky, diktování a vlastní položky v nákupu
- Poznámka u položky: napiš „mléko, bez laktózy“ (text za čárkou je poznámka) nebo podrž dlaždici › Přidat poznámku.
- Diktování: mikrofon v poli „Potřebuji…“, česky a v telefonu (Speech, on-device). „Dvě mléka, rohlíky a banány“ → 3 položky, u mléka poznámka 2×.
- Katalog má přes 360 běžných věcí ve 12 kategoriích; v každé kategorii dlaždice „+ Vlastní“ (název, ikonka, kategorie, poznámka). Vlastní věci zůstávají v katalogu.
- Nákup se nepočítá do statistik.

### Verze 0.13.0 – nákupní seznam
- Nová karta **Nákup** (sdílená s celou domácností přes iCloud): velké dlaždice s ikonkou a názvem, seřazené podle kategorií v pořadí jako v obchodě (ovoce a zelenina, pečivo, mléčné, maso a ryby…). Klepnutí na dlaždici = nakoupeno (zmizí ze seznamu s „plop“). Pole „Potřebuji…“ s našeptávačem; nová věc dostane ikonku a kategorii z katalogu (~130 běžných potravin a drogerie).
- **Naposledy nakupované** pod seznamem: aplikace si pamatuje, co a jak často kupujete. Jedním klepnutím věc vrátíš na seznam. Níž jsou sbalitelné kategorie s celým katalogem.
- Podržením dlaždice: upravit (název, ikonka, kategorie, poznámka třeba „2 ks“) nebo smazat. „Vše koupeno“ vlevo nahoře. **Sdílet** pošle seznam jako text podle kategorií.
- **Widget Nákupní seznam**: v nastavení widgetu zvolíš „Seznam k odškrtávání“ (klepnutím odškrtneš přímo z plochy), nebo „Počty podle kategorií“.
- Bublinky v pozadí jsou větší a praskají šťavnatěji (klik + stoupající „plop“ v pěti výškách, dvojitá vibrace).
- Statistiky už nepočítají připomínky, jen návyky a domácnost.
- Data: `ShoppingItem` jako sdílený záznam druhu `shopping` v existující entitě `NemoRecord`, takže schéma CloudKitu se nemění.

### Verze 0.12.3 – nová ikonka
- Ikona aplikace je Barbořin nový obrázek: klaun rybka před skleněným domečkem pod vodou (1024×1024, bez průhlednosti).

### Verze 0.12.2 – režim dovolená
- Nastavení › **Režim dovolená**: zvolíš od–do a jestli posunout i domácí úkoly. Návyky se na ty dny pozastaví: série nespadne a do statistik se dny nepočítají. Domácí úkoly z doby dovolené (i ty po termínu) se přesunou na den po návratu jako nově naplánované, takže se neberou jako odložené ani pozdě splněné. Upozornění během dovolené nechodí. Dovolenou jde ukončit dřív nebo zrušit.

### Verze 0.12.1 – rybičky pro ostatní
- Domov › Členové: u každého dalšího člena je 🐠. Přes něj mu pošleš **usměvavou 😊** nebo **zamračenou 😠 rybičku**. Druhému iPhonu přijde upozornění „Barbora ti posílá usměvavou rybičku.“ a poslední rybička se mu ukáže nahoře v Členech.
- Rybička je záznam ve sdílené domácnosti (`FishNudge`, druh `nudge` v existující entitě `NemoRecord`), takže schéma CloudKitu se nemění. Po 14 dnech se maže.

### Verze 0.12.0 – praskající bublinky
- Bublinky v pozadí jdou prasknout: klepni na bublinku (stačí kousek vedle) a praskne s malým kroužkem a kapičkami, zvukem „blup“ a jemným zavibrováním. Zvuk je potichu, když je telefon ztlumený. Bublinka se vrátí při dalším kole.

### Verze 0.11.9 – oprava pádu při přijetí pozvánky
- Po přijetí pozvánky se domácnost stahuje po částech; dokud nedorazili členové, aplikace sáhla do prázdného seznamu členů a spadla. Teď počká (a nic neukládá), dokud nejsou členové stažení, a „já“ má bezpečnou náhradu.

### Verze 0.11.8 – pozvánka odkazem
- Nastavení › Domácnost › **Poslat odkaz (Zprávy, WhatsApp…)**: pozvánka jako obyčejný odkaz přes běžné sdílení (a zkopíruje se). Kdo odkaz dostane, může se připojit. Pomůže, když Appleho okno sdílení u Zpráv jen točí kolečko.
- V okně sdílení jde nově zvolit i „kdokoli s odkazem“.
- Kroky iCloudu mají limit 30 s a srozumitelnou chybu (např. když v produkci chybí schéma databáze); chyby se logují (`cz.nemohome.app`, kategorie `sharing`).

### Verze 0.11.7 – ikonky místností podle názvu u všech
- Jednorázově dostane každá místnost, jejíž název aplikace pozná (kuchyň, koupelna, ložnice…), odpovídající ikonku, i když už nějakou měla. Pak už se ručně vybraná ikonka nepřepisuje.

### Verze 0.11.6 – ikonky místností ve stylu Apple
- Místnosti mají ikonku jako v Nastavení iPhonu: bílý plný symbol na barevném zaobleném čtverečku (`RoomIconBadge`) – na dlaždicích, v pořadí místností, ve statistikách i u domácích úkolů v seznamech.

### Verze 0.11.5 – záloha do souboru
- Nastavení › Data › **Uložit zálohu do souboru**: celý obsah aplikace (návyky i historie, úkoly, domácnost, místnosti, kategorie, kdo jsi) jako JSON (`NemoBackup`). Ukládá se to, co aplikace právě používá, ať je to databáze nebo starý soubor.
- **Obnovit ze zálohy…** načte soubor (umí i starý `nemo-state.json`) a po potvrzení nahradí data. Slouží k přechodu z vývojové verze na TestFlight (jiné prostředí iCloudu).

### Verze 0.11.4 – dvě poloviny všude a sezónní úkoly s místností
- Na šířku (iPhone Duo) jsou na dvě poloviny všechny karty: Návyky (ráno | večer), Domov (členové | místnosti), Statistiky (přehled | návyky a domácnost).
- Plus u sezónního úkolu otevře malý formulář: místnost (pneumatiky předvybere garáž, okapy zahradu…) a kdo to má na starosti (i více lidí).

### Verze 0.11.3 – jednotné Apple ikonky místností
- Místnost dostane ikonku podle názvu (Kuchyně → vidlička a nůž, Koupelna → sprcha, Garáž → auto…, `RoomIcons`); dokud ikonku nevybereš ručně, mění se s názvem. Existující místnosti s obecným domečkem se při spuštění přepnou na odpovídající ikonku.
- Sezónní úkoly v Domově mají místo emoji Apple ikonky ve stejném stylu jako místnosti.
- Na šířku je mezi oběma polovinami v Dnes mezera.

### Verze 0.11.2 – „Na zítra“ a opravená šířka
- U návyku v Dnes je při potažení doleva tlačítko **Na zítra**: denní návyk se dnes jen přeskočí; návyk „jednou za X dní/týdnů“ posune celou řadu o den (historie a série zůstávají podle původního plánu, `Habit.earlierRules`).
- Rozložení na dvě poloviny se teď řídí skutečnou šířkou obrazovky (na šířku, aspoň 560 bodů), ne velikostní třídou – funguje i na iPhonech, které na šířku hlásí „regular“ výšku.
- „Osobní návyky“ přejmenovány na „návyky“.

### Verze 0.11.0 – týdenní shrnutí a úkoly z fotky

- **Týden s Nemem:** v neděli v 19:00 upozornění a v neděli i v pondělí karta na Dnes: kolik je hotovo,
  jak šly návyky (i proti minulému týdnu), co nejlépe, co vázne, kdo kolik udělal doma a jeden tip.
  S Apple Intelligence k tomu Nemo napíše krátký vzkaz. Kdykoli i ze Statistik. (`WeeklyReport`)
- **Podle fotky:** v detailu místnosti „Vyfotit“ / „Vybrat fotku“. iPhone fotku rozpozná sám (Vision) a podle
  nalezených věcí (trouba, okno, kytky, postel…) navrhne úkoly; s Apple Intelligence přidá další nápady.
  Fotka se nikam neposílá ani neukládá. (`PhotoChoreHints`, `PhotoRecognizer`)

### Verze 0.10.0 – Fáze 5: upozornění, spravedlnost, mušle, sezóna

- **Upozornění:** ranní souhrn (čas v Nastavení › Notifikace), ve 20:00 připomenutí večerních návyků, které
  ještě nejsou hotové, a hned zpráva, když člen domácnosti splní úkol nebo ti přidá nový. Respektuje tichý
  režim a denní limit; plánuje se na týden dopředu po každé změně (`NotificationPlanner`, `HouseholdNews`).
- **Spravedlivě:** ve formuláři úkolu domácnosti volba „⚖️ Spravedlivě: …“ navrhne toho, kdo za posledních
  30 dní udělal doma nejméně (`FairShare`).
- **Mušle a odznaky:** za každý splněný úkol a návyk jedna 🐚, 8 odznaků (série, počet úkolů, místnosti,
  včasnost…) ve Statistikách, nový odznak oslaví toast (`Rewards`).
- **Sezónní úkoly:** v Domov › Místnosti karta s úkoly jednou za rok ve stejném měsíci (okna, pneumatiky,
  okapy, radiátory…), přidání jedním klepnutím (`SeasonalChore`).

### Verze 0.9.1 – na šířku a jednodušší statistiky

- Aplikace se otáčí na šířku. Dnes má na ležato dva sloupce (vlevo pozdrav, nápad a kalendář, vpravo seznam
  dne), Místnosti 4 dlaždice na řádek, Statistiky návyky a domácnost vedle sebe.
- Statistiky na jedné stránce bez přepínání oblastí: souhrn (hotovo celkem, úspěšnost návyků, doma,
  připomínky), návyky se sérií 🔥 a úspěšností, domácnost (kdo kolik udělal, nejčastější místnosti).
  Období Týden / Měsíc / Rok. Detail návyku a export CSV zůstávají.

### Verze 0.9.0 – chytré návrhy

- **Nápad od Nema** na kartě Dnes: když se pravidelný úkol za poslední 3 měsíce aspoň 3× (a aspoň v polovině
  případů) odložil, přeskočil nebo udělal pozdě, navrhne interval podle toho, jak se úkol opravdu dělá.
  Jedním klepnutím se změní, „Nechat“ návrh schová (pro tento interval). Logika: `FrequencyAdvisor` v NemoCore.
- **Nápady od AI** v detailu místnosti: Apple Intelligence (Foundation Models) přímo v iPhonu navrhne úkoly
  pro místnost. Potřebuje iOS 26, iPhone s Apple Intelligence a Xcode 26; jinak sekce není vidět a zůstávají
  vestavěné návrhy. Nic se neposílá na server.
- Větší rybička na kartě Dnes.

### Verze 0.8.1 – hravější vzhled

- Mořské pozadí s barevnými skvrnami a pomalu stoupajícími bublinkami (s „Omezit pohyb“ stojí).
- Na kartě Dnes plave Nemo (po klepnutí udělá kotrmelec), pod pozdravem je věta dne a vlnky.
- Odškrtnutí úkolu nebo návyku vystřelí jiskřičky, toast při splnění má veselé emoji.
- Prázdné stavy s hravými texty, karty s jemným barevným stínem.
- Widget: úkoly domácnosti mají ikonu své místnosti.
- Unit testy (⌘U) už nepadají: bez iCloud oprávnění (test, chybějící capability) se CloudKit nezapíná.

### Verze 0.8.0 – Fáze 4: iCloud a sdílení domácnosti

- Databáze se zrcadlí do iCloudu (`NSPersistentCloudKitContainer`, kontejner `iCloud.cz.nemohome.app`).
  Bez iCloudu aplikace funguje dál jen v telefonu.
- Dva soubory: `NemoHome.sqlite` (soukromý iCloud: tvoje návyky, osobní připomínky, nastavení a tvoje
  domácnost) a `NemoHome-shared.sqlite` (domácnost, kterou ti někdo nasdílel).
- Nastavení › Domácnost › **Pozvat do domácnosti**: Apple obrazovka sdílení (Zprávy, Mail, odkaz),
  seznam pozvaných a jejich stav. Sdílí se úkoly domácnosti, členové a místnosti; návyky a osobní
  připomínky zůstávají soukromé.
- Přijetí pozvánky: klepnutím na odkaz se aplikace otevře a domácnost se stáhne. Pak se zeptá
  **„Kdo jsi?“** (vybereš existujícího člena, nebo přidáš sebe).
- „Já“ je teď uložené v každém iPhonu zvlášť (dřív ve sdílených datech, což by u dvou lidí nefungovalo).
- Když správce sdílení ukončí, jeho data zůstanou; kdo odejde, tomu se vrátí jeho vlastní domácnost.
- Opravy z buildu na Macu: testy (⌘U) mají správný TEST_HOST, členové a kategorie mají po načtení
  z databáze stálé pořadí (kategorie podle tvého řazení).

#### Nastavení iCloudu v Xcode (jednou)

1. `xcodegen generate`, otevřít projekt, target **NemoHome → Signing & Capabilities**, Team = Matějův účet.
2. Capability **iCloud** by se měla objevit sama (z `project.yml`). Zkontroluj, že je zaškrtnuté
   **CloudKit** a v Containers kontejner `iCloud.cz.nemohome.app`. Když tam chybí nebo je červený,
   klikni na **+**, zadej `iCloud.cz.nemohome.app` a pak na šipku obnovení.
3. **Push Notifications** a **Background Modes → Remote notifications** jsou taky v `project.yml`;
   jen zkontroluj, že nejsou červené.
4. Na obou iPhonech musí být přihlášený iCloud a aplikace nainstalovaná z Xcode (vývojové prostředí
   CloudKitu). Matějův iPhone musí být v jeho vývojářském účtu jako zařízení (Xcode to udělá sám při instalaci).
5. Schéma CloudKitu se v development prostředí vytvoří samo při prvním uložení. Pro TestFlight/App Store
   je potřeba ho v [CloudKit Console](https://icloud.developer.apple.com) nasadit do Production.

### Verze 0.7.0 – Fáze 3: databáze

- Data jsou v Core Data databázi (`NemoHome.sqlite` ve sdíleném App Group kontejneru), kterou čte i widget.
- Každá položka (úkol, výskyt, návyk, splnění…) je samostatný záznam, takže se při ukládání zapisuje jen to,
  co se změnilo, a v iCloudu se později dva lidé nepřepíšou.
- Model splňuje pravidla CloudKitu; záznamy domácnosti visí na „sdíleném“ kořeni, osobní (návyky,
  připomínky, nastavení) na „soukromém“. Fáze 4 jen zapne iCloud a sdílení.
- Při prvním spuštění se data převedou ze starého souboru; ten zůstane jako `nemo-state.backup.json`.
- Nové testy databáze: v Xcode ⌘U (cíl NemoHomeTests).
- Řádky: text bez štítků je svisle uprostřed, avatary jsou na konci řádku.

### Verze 0.6.0 – čtvrté kolo připomínek

- Připomínky (osobní úkoly) jsou vždy bez termínu a bez priority; staré s datem se jednou převedou.
- U úkolů v Domově a na kartě Dnes už není název místnosti (je tam ikonka) ani ikonka opakování.
- Užší řádky všude.

### Verze 0.5.0 – třetí kolo připomínek

- Roztomilejší vzhled: zaoblené písmo, pastelové pozadí, rybička v pozdravu na kartě Dnes.
- Dnes: návyky se odškrtávají stejně jako úkoly, u všeho ikona a název, domácí úkoly řazené podle místností.
- Přejetí doleva: Na zítra a Přeskočit.
- U sdílených úkolů (které nemám jen já) se aplikace zeptá, kdo je udělal.
- Místnosti bez přehledu „Dnes v domácnosti“, v detailu místnosti se u úkolů neopakuje název místnosti.
- Členové: jen dnešní úkoly, budoucí na požádání.
- Widget: místo ukázkových dat ukáže, proč nevidí data aplikace. V Nastavení je řádek „Data pro widgety“.

### Verze 0.4.0 – druhé kolo připomínek

- Karta **Dnes**: datum, „Dnes tě čeká“ (návyky / úkoly doma / připomínky), kalendář (týden, přepnout na měsíc)
  a pod ním seznam vybraného dne s odškrtáváním vlevo. Řazení: vše dohromady, abecedně, podle kategorií.
  Samostatná karta Kalendář zrušena.
- **Tlačítko +** otevře rovnou celý formulář; typ (návyk / osobní úkol / domácnost) se přepíná nahoře.
- **Domácí úkol**: jen interval (každých N dní / týdnů / měsíců / let) a buď „naposledy splněno“, nebo „poprvé“.
  Bez času a dne v měsíci. Další termín se po splnění počítá od dne, kdy se úkol udělal. Úprava mění vždy celou řadu.
- **Návyky**: bez kategorií, jen ráno / večer / ráno i večer. Karta Návyky = seznam všech, klepnutím úprava.
- **Statistiky** (i série/streak) jsou jen na kartě Statistiky.
- **Domov**: záložky Členové a Místnosti.
- **Widgety** (malý, střední, velký, extra velký, na zamčenou obrazovku): obsah, řazení, osoba a zobrazení splněných
  se nastaví dlouhým podržením → Upravit widget. Položky jdou odškrtnout přímo ve widgetu.

#### Widgety a App Group (pro Matěje)

Aplikace a widget sdílí data přes App Group `group.cz.nemohome.app` (je v entitlements obou cílů).
Pokud widget ukazuje hlášku „Widget nevidí data aplikace“ nebo Nastavení → Data pro widgety
ukazuje „Chybí App Group“, není App Group zapnutá v podpisu. Při automatickém podepisování ji Xcode většinou
zaregistruje sám. Kdyby hlásil chybu, v cíli NemoHome i NemoWidgets
otevři Signing & Capabilities → + Capability → App Groups a zaškrtni `group.cz.nemohome.app`.

### Verze 0.3.0 – první kolo připomínek

- Nový návyk: jen název, ikona (emoji i systémové symboly), barva (24), kategorie, opakování.
- Domácí úkol: začíná dnes, bez popisu a data konce, může ho mít na starost více lidí,
  pole „Vím, kdy to bylo naposledy“ dopočítá další termín.
- Osobní úkol: vždy jednorázový, datum je nepovinné (úkol bez termínu = jen připomínka).
- Karta Dnes ve dvou sloupcích, pořadí sekcí v Nastavení → Pořadí na kartě Dnes.
- Kategorie v Nastavení: přidat, přejmenovat, změnit barvu, seřadit, smazat.
- Členové: Kdokoli → ty → ostatní. Místnosti nabízí navrhované úkoly.
- Ukázková data bez domácích úkolů; stávající se jednorázově přesunou do Koše (obnovitelné 30 dní).

## Struktura

```
project.yml              XcodeGen specifikace (z ní vznikne NemoHome.xcodeproj)
NemoHome/                aplikace (SwiftUI)
  App/                   vstupní bod, AppStore (stav + všechny akce)
  DesignSystem/          barvy, komponenty, řádek úkolu a návyku
  Features/              Today, Habits, Home, Calendar, Statistics, Settings, QuickAdd
  Resources/             Assets (ikona aplikace, akcentová barva)
Packages/NemoCore/       čistá business logika bez UI, s unit testy
  Recurrence/            RecurrenceRule + RecurrenceEngine
  Planner/               akce nad úkoly (splnit, přeskočit, odložit, vrátit, upravit, smazat)
  Stats/                 streaky, úspěšnost, statistiky úkolů a domácnosti, CSV export
  QuickAdd/              rozpoznání „vyčistit troubu každé 2 měsíce kuchyně“
tools/make_icon.py       kreslí ikonu aplikace (den, noc, tónovaná) ze stejného Nema jako scény; do PNG ji převede tools/scenes/icon.js
```

## Sestavení na Macu (pro Matěje)

Potřeba: macOS s Xcode 16 nebo novějším, [Homebrew](https://brew.sh).

1. Naklonuj repozitář:
   ```sh
   git clone https://github.com/MRzr/nemohome.git && cd nemohome
   ```
2. Nainstaluj XcodeGen a vygeneruj projekt:
   ```sh
   brew install xcodegen
   xcodegen generate
   open NemoHome.xcodeproj
   ```
3. V Xcode vyber target **NemoHome → Signing & Capabilities**, zaškrtni *Automatically manage signing*
   a jako **Team** vyber svůj Apple Developer účet. Pokud bundle ID `cz.nemohome.app` nejde zaregistrovat,
   změň ho (např. `cz.<tvoje-jmeno>.nemohome`) i v `project.yml`.
4. Vyber simulátor (např. iPhone 16) nebo připojený iPhone a stiskni **⌘R**.
5. Logické testy: `cd Packages/NemoCore && swift test` (nebo otevři balíček v Xcode a ⌘U).

Při prvním spuštění se načtou ukázková data (domácnost, místnosti, úkoly, návyky s historií).
V Nastavení je jdou kdykoli obnovit.

**Kód aplikace zatím nikdo nesestavil v Xcode** (vznikal na Linuxu, kde iOS SDK není). Logika v
`NemoCore` je zkompilovaná a otestovaná (43 testů). Pokud Xcode u UI hlásí chyby, pošli je prosím
(stačí zkopírovat výpis z Issue navigatoru) a opravím je.

Pro iCloud a sdílení (od 0.8.0) viz „Nastavení iCloudu v Xcode“ výše.
