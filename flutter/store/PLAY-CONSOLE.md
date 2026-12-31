# Podklady pro veřejné vydání na Google Play

Stav k 29. 12. 2026, verze 1.0.0 (1), balíček `io.github.lenny606.apex`.
Odpovědi vycházejí z kódu aplikace, serveru a z <https://picolino.site/privacy>. Když se změní,
co aplikace ukládá nebo kam to posílá, uprav zároveň zásady soukromí i tento soubor.

## 1. Záznam v obchodě

Texty: `listings/<jazyk>/` (`title.txt` max. 30 znaků, `short_description.txt` max. 80,
`full_description.txt` max. 4000). Výchozí jazyk je `en-US`.

| Jazyk        | Složka  | Hlavní grafika             |
| ------------ | ------- | -------------------------- |
| Angličtina   | `en-US` | `graphics/feature/en-US.png` |
| Čeština      | `cs-CZ` | `graphics/feature/cs-CZ.png` |
| Slovenština  | `sk`    | `graphics/feature/sk.png`    |
| Němčina      | `de-DE` | `graphics/feature/de-DE.png` |
| Polština     | `pl-PL` | `graphics/feature/pl-PL.png` |
| Španělština  | `es-ES` | `graphics/feature/es-ES.png` |
| Francouzština | `fr-FR` | `graphics/feature/fr-FR.png` |

Společné pro všechny jazyky (nahrát jen k `en-US`, ostatní jazyky je převezmou):

- ikona: `icon-512.png`
- telefon: `graphics/phone/*.png` (1080 × 1920)
- 7" i 10" tablet: `graphics/tablet/*.png` (2560 × 1440)

Rozhraní aplikace je jen anglicky a každý popis to uvádí. Po překladu aplikace tu větu odstraň
a screenshoty vygeneruj znovu (postup je v hlavičce `tool/store_assets_test.dart`).

Nastavení obchodu: typ Aplikace, kategorie **Zdraví a fitness**, web `https://picolino.site`.
Kontaktní e-mail je povinný a **veřejný**.

## 2. Obsah aplikace

| Formulář | Odpověď |
| --- | --- |
| Zásady ochrany soukromí | `https://picolino.site/privacy` |
| Reklamy | Ne |
| Přístup k aplikaci | Funkce jsou omezené přihlášením, viz níže |
| Cílová skupina | 18+ (doporučení: účet, generování AI, žádný obsah pro děti) |
| Zpravodajská aplikace | Ne |
| Reklamní ID | Ne (sloučený manifest nemá oprávnění `AD_ID`) |
| Státní aplikace | Ne |
| Finanční funkce | Žádné |
| Zdravotní aplikace | Aktivita a fitness; není to zdravotnický prostředek, nepoužívá Health Connect ani senzory |

### Přístup pro recenzenty

Je potřeba samostatný testovací účet na produkci s aspoň jedním plánem, ve kterém jsou cviky
a pauza. Přihlašovací údaje patří jen do Play Console, ne do repozitáře. Pokyny k vložení:

> Sign in with the email and password above. No other verification is needed. The Workout tab
> plays the prepared plan. Plans are edited under Administration, where AI images can be generated
> (open an activity, Media, Generate with AI) and reported. Account deletion is under Settings.

## 3. Zabezpečení údajů

- Shromažďuje aplikace údaje? **Ano**
- Šifrování při přenosu? **Ano** (jen HTTPS)
- Způsob vytvoření účtu: e-mail a heslo
- URL pro smazání účtu: `https://picolino.site/delete-account`
- Smazání údajů bez smazání účtu: plány, média a videa lze mazat jednotlivě v aplikaci;
  samostatnou URL pro takovou žádost nemáme, proto **Ne**

| Typ údajů | Shromažďováno | Povinné | Účel |
| --- | --- | --- | --- |
| Osobní údaje → E-mailová adresa | Ano | Povinné | Funkce aplikace, správa účtu |
| Osobní údaje → ID uživatelů | Ano | Povinné | Funkce aplikace, správa účtu |
| Zdraví a fitness → Informace o fitness | Ano (plány, série, váhy) | Volitelné | Funkce aplikace |
| Fotky a videa → Fotky | Ano | Volitelné | Funkce aplikace |
| Fotky a videa → Videa | Ano | Volitelné | Funkce aplikace |
| Aktivita v aplikaci → Další obsah vytvořený uživateli | Ano (popisy, odkazy na YouTube, nahlášení) | Volitelné | Funkce aplikace |

Nic z toho není dočasné (ephemeral), data se ukládají na serveru. Poloha, kontakty, platby,
zprávy, diagnostika a ID zařízení: aplikace je neposílá.

**Sdílení: Ne.** Název a popis aktivity jdou do OpenAI, jen když uživatel klepne na „Generate
with AI“. OpenAI je zpracovává pro nás jako poskytovatel služby, a to Google za sdílení nepovažuje.
Předpokladem je, že účet OpenAI má uzavřené podmínky zpracování údajů (DPA).

**K posouzení:** přehrávač YouTube je vložený v aplikaci a Google při přehrání dostane IP adresu
a údaje o přehrávání. Přehrání spouští uživatel a zásady soukromí to popisují, proto to tabulka
neuvádí. Přísnější varianta je přiznat „Aktivita v aplikaci → Interakce s aplikací“ jako sdílené.

## 4. Hodnocení obsahu (dotazník IARC)

Kategorie: **Všechny ostatní typy aplikací**.

| Téma | Odpověď |
| --- | --- |
| Násilí, sex, vulgarita, drogy, hazard | Ne |
| Komunikace nebo sdílení obsahu mezi uživateli | Ne, obsah vidí jen vlastník účtu |
| Sdílení polohy | Ne |
| Digitální nákupy | Ne |
| Obsah vytvářený AI | Ano, ilustrace cviků; lze je v aplikaci nahlásit |
| Přístup k obsahu z internetu | Ano, videa YouTube, která si uživatel sám uloží |

## 5. Stav v Play Console (29. 12. 2026)

Nic z toho není odeslané ke kontrole.

| Část | Stav |
| --- | --- |
| Výchozí záznam v obchodě | Uloženo: texty a hlavní grafika v 7 jazycích, ikona, snímky telefonu a tabletů. Ikona a hlavní grafiky (obsahují ikonu) jsou označené jako vytvořené pomocí AI |
| Zásady soukromí, reklamy, inzertní ID, státní aplikace, finanční funkce, zdravotní aplikace | Uloženo |
| Kategorie | Uloženo: Zdraví a fitness |
| Zabezpečení údajů | Koncept, celé vyplněné. Uložit půjde až po vyplnění cílového publika |
| Status obchodníka | Uloženo: na Apex se nevztahuje |
| Cílové publikum, hodnocení obsahu, přihlašovací údaje | Nevyplněno |
| Kontaktní e-mail a web | Nevyplněno |
| Země | Uloženo: všechny |
| Produkční vydání | Nevytvořeno |

## 6. Postup veřejného vydání

### Příprava mimo Play Console

- [x] Sloučit a nasadit denní limit AI obrázků (PR 47, nasazeno 29. 12. 2026)
- [ ] Nastavit měsíční limit útraty u OpenAI a ověřit podmínky zpracování údajů
- [ ] Projít na telefonu přihlášení, časovač se zvukem, videa, nahrání fotky a smazání účtu
- [ ] Vytvořit na produkci testovací účet pro recenzenty s jedním hotovým plánem

### Dokončení formulářů

Pořadí je důležité: cílové publikum se odemkne až po přihlašovacích údajích a bez něj nejde uložit
zabezpečení údajů.

1. **Obsah aplikace → Přihlašovací údaje**: testovací účet a pokyny z části 2.
2. **Obsah aplikace → Cílové publikum a obsah**: 18+.
3. **Obsah aplikace → Zabezpečení údajů**: otevřít koncept, projít na Náhled, **Uložit**.
4. **Nastavení obchodu → Kontaktní údaje**: veřejný e-mail, web `https://picolino.site`.
5. **Obsah aplikace → Hodnocení obsahu**: odpovědi v části 4, vyžaduje e-mail a souhlas s podmínkami.

Status obchodníka je potřeba změnit, pokud Apex začne souviset s podnikáním (platby, reklama).

### Vydání

1. **Testování a vydání → Produkce → Země/oblasti**: hotovo, vybrané jsou všechny.
2. **Produkce → Vytvořit nové vydání → Přidat z knihovny**: vybrat 1 (1.0.0), stejný soubor jako
   v interním testování. Pokud se aplikace mezitím změnila, zvýšit `version` v `pubspec.yaml`
   (číslo za `+` musí být vyšší než u posledního nahraného) a nahrát nový AAB.
3. Doplnit poznámky k vydání, **Další**, vyřešit případné chyby a **Uložit**.
4. **Přehled publikování**: zapnout **Řízené publikování**, pokud má být datum zveřejnění ve
   vašich rukou. Bez něj aplikace vyjde hned po schválení.
5. **Přehled publikování → Odeslat aplikaci ke kontrole**. Tlačítko je zamčené, dokud na panelu
   aplikace zbývají povinné úkoly.
6. Po schválení (u řízeného publikování) kliknout na **Publikovat změny**.

Kontrola nové aplikace může trvat i několik dní. Výsledek přijde e-mailem a do Play Console.

### Po zveřejnění

- [ ] Nainstalovat aplikaci z veřejného odkazu
      `https://play.google.com/store/apps/details?id=io.github.lenny606.apex`
- [ ] Sledovat Android vitals, recenze a útratu u OpenAI
- [ ] Další verze: vyšší číslo za `+`, nový AAB nejdřív do interního testování, pak do produkce
