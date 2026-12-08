# HYROX Pro – Garmin-kisasovellus HYROXiin

## Asennus kelloon (ei vaadi ohjelmia)

1. Avaa tämän repon **Releases**-sivu ja lataa oman kellosi tiedosto, esimerkiksi `HyroxPro-fr265.prg`.
2. Kytke kello tietokoneeseen USB-kaapelilla.
3. Kopioi tiedosto kellon kansioon `GARMIN/APPS`. Macilla kellon saa auki esimerkiksi OpenMTP-ohjelmalla.
4. Irrota kello. Sovellus löytyy kellon sovelluslistasta nimellä **HYROX Pro**.

Tuetut kellot: Forerunner 165, 255/255S, 265/265S, 955, 965, fēnix 7/7S/7X, epix (Gen 2) ja Venu 3.

Oma Connect IQ -kisasovellus HYROXiin. Syke ja juoksuvauhti näkyvät koko kisan ajan.

## Näyttö kisan aikana

Näyttö on Garminin oman juoksunäytön tyylinen: kolme kenttäriviä ja niiden välissä erotinviivat.

```
        ‿‿‿‿‿          <- värikaari: vihreä = juoksu, oranssi = asema, sininen = roxzone
       RUN 3/8
        4:12           <- osuuden aika
  ───────┬───────
  Vauhti │ Syke Z4
   4:58  │  168        <- syke sykealueen värillä
  ───────┴───────
       38:45           <- kokonaisaika
   ka 5:02  830 m      <- juoksun keskivauhti ja arvioitu matka
```

- **Asemalla:** vauhdin paikalla on aseman keskisyke, ja alarivillä näkyy seuraava osuus.
- **Roxzonella:** näkyvät vauhti ja seuraava asema.

## Napit

| Nappi | Ennen starttia | Kisan aikana | Maalissa |
|---|---|---|---|
| **START** | aloita kisa | valikko: Jatka / Peru edell. LAP / Lopeta kisa | Tallenna / Hylkää |
| **BACK/LAP** | sulje sovellus | **seuraava osuus** (ainoa nappi, jota kisassa tarvitaan) | Tallenna / Hylkää |
| **UP / DOWN** | askelpituus ±1 cm | – | selaa tuloksia |
| **MENU** (pitkä UP) | Roxzone päälle/pois | – | – |

- Viimeisellä osuudella (Wall Balls) LAP lopettaa kisan.
- Tuplapainallussuoja: 3 sekunnin sisällä tullut toinen LAP ohitetaan.
- Kosketusnäyttö ei toimi kisan aikana, joten hikinen käsi ei tee vahinkokierroksia.
- Osuuden vaihtuessa kello värisee: asemalle 2 kertaa, juoksuun ja roxzonelle 1 kerran.

Roxzone omana osuutena (oletus): Run → Roxzone → asema → Roxzone → Run … eli 31 LAP-painallusta.
Jos Roxzone on pois, LAP painetaan vain juoksun ja aseman välillä (16 osuutta).

## Miten vauhti mitataan hallissa

GPS ei toimi hallissa, joten sovellus ei käytä sitä. Vauhti lasketaan näin:

1. Kellon oma nopeus (ranteen kiihtyvyysanturi tai HRM-Pro/foot pod), jos kello antaa sen.
2. Muuten kadenssi × askelpituus.
3. **Kalibrointi kisan aikana:** juoksuosuus on tunnettu matka (oletus 1000 m). Jokaisen juoksun jälkeen sovellus korjaa vauhtiarviota, joten Run 2–8 ovat tarkempia kuin Run 1.

Maalinäytössä näkyy kalibroitu askelpituus. Syötä se UP/DOWN-napeilla seuraavaa kertaa varten.
Askelpituuden saat myös treenistä: juokse esimerkiksi ratakierroksia kisavauhdilla ja säädä arvoa, kunnes vauhti täsmää.

## Kääntäminen

GitHub Actions kääntää sovelluksen automaattisesti jokaisella pushilla (`.github/workflows/build.yml`).
Uusi versio julkaistaan Releases-sivulle, kun repoon pushataan tagi, esimerkiksi `v0.2.0`.

Oman forkin käyttöönotto:
1. Lisää salaisuudet `GARMIN_USERNAME` ja `GARMIN_PASSWORD` (Garmin-tilisi) kohtaan
   *Settings → Secrets and variables → Actions*.
2. Aja workflow kerran. Se tulostaa Garminin SDK-lisenssin ja sen hash-arvon.
   Jos hyväksyt lisenssin, lisää hash-arvo muuttujaksi `ACCEPTANCE_HASH` (välilehti *Variables*).
3. Valinnainen: salaisuus `DEVELOPER_KEY_B64` (base64-koodattu DER-avain) pitää allekirjoitusavaimen samana.
   Se tarvitaan Connect IQ Storeen. Ilman sitä käytetään kertakäyttöistä avainta, joka riittää `.prg`-tiedostoille.

Paikallisesti: VS Code + Monkey C -lisäosa + Connect IQ SDK, sitten **Monkey C: Build for Device**.

## Ennen kisaa

- Tee vähintään yksi treeni sovelluksella ja tarkista, että syke ja vauhti näkyvät.
- Aktiviteetti tallentuu Garmin Connectiin sisäjuoksuna kierroksineen.
- Jos sovellus sulkeutuu kesken, kisa tallennetaan automaattisesti.
- "Peru edell. LAP" korjaa kellon näytön ja ajat, mutta FIT-tiedostoon kierros jää.
