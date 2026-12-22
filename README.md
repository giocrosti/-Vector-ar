# VECTOR AR

Videogioco iOS originale di laser tag in realtà aumentata, progettato per iPhone 15 Pro e gli altri iPhone con LiDAR compatibili.

[Scarica VECTOR AR 0.13.2 per iPhone](https://github.com/giocrosti/-Vector-ar/releases/download/v0.13.2/VectorAR-0.13.2.ipa) · [Installazione con AltStore](INSTALLAZIONE_IPHONE.md) · [Riprendi lo sviluppo su un altro computer](RIPRESA_PROGETTO.md)

## Stato attuale

**Gioca** avvia Sopravvivenza direttamente in orizzontale. Il LiDAR aggiorna la mappa durante la partita. In **Personalizza partita** puoi scegliere le altre modalità e preparare manualmente l’arena.

**Personalizza partita → Stanza virtuale** avvia la stessa modalità senza fotocamera. Trascina un dito per mirare e due per spostarti. Su iPhone puoi anche ruotare il telefono. Con test UI e pubblicazione autorizzata, la CI genera l’archivio **VectorAR-screenshots**. Per l’IPA temporaneo consulta [lo stato delle build](PROJECT_STATUS.md). Il multiplayer è rinviato.

La versione comprende Allenamento, Sopravvivenza, Time Attack, quattro tipi di drone e otto armi, scansione LiDAR, navigazione e collisioni, bonus, statistiche, effetti, audio spaziale, aptica, profili prestazionali e diagnostica. Per le limitazioni hardware e le prove necessarie consulta [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Ottenere l'IPA da Windows

1. Apri la scheda [Actions](https://github.com/giocrosti/-Vector-ar/actions) del repository.
2. Seleziona **Compila VECTOR AR unsigned**, poi **Run workflow** sul ramo `main`. Abilita `run_ui_tests` per includere i test sul simulatore. Per creare e caricare IPA, log e schermate occorre abilitare anche `publish_artifacts` previa autorizzazione.
3. Attendi che il workflow termini con successo. Apri l'esecuzione e scarica l'artifact **VectorAR-unsigned**.
4. Estrai `VectorAR-unsigned.ipa` dall'archivio scaricato. Per firmarlo e installarlo segui la [guida AltStore](GUIDA_ALTSTORE.md).

Il workflow usa un runner macOS, seleziona Xcode 16.4, esegue i test, compila per iPhone arm64 e conserva l'IPA e i log per 7 giorni. La firma personale e l'installazione richiedono una verifica con un iPhone reale.

## Documentazione

- [Stato del progetto](PROJECT_STATUS.md) e [roadmap](ROADMAP.md).
- [Installazione Windows](INSTALLAZIONE_WINDOWS.md), [AltStore Classic](GUIDA_ALTSTORE.md) e [installazione su iPhone](INSTALLAZIONE_IPHONE.md).
- [Architettura](ARCHITETTURA.md), [test](GUIDA_TEST.md) e [scansione LiDAR](GUIDA_SCANSIONE_LIDAR.md).
- [Problemi noti](BUG_NOTI.md), [changelog](CHANGELOG.md) e [istruzioni di sviluppo](AGENTS.md).
