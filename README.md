# VECTOR AR

Videogioco iOS originale di laser tag in realtà aumentata, progettato per iPhone 15 Pro e gli altri iPhone con LiDAR compatibili.

## Stato attuale

Implementazione single player completata fino alla Milestone 7. Sono passati tutti i 68 test automatici della [build 0.7.0](https://github.com/giocrosti/-Vector-ar/actions/runs/50612611975), inclusi tre test UI su iPhone simulato. L'[IPA unsigned 0.7.0](https://github.com/giocrosti/-Vector-ar/actions/runs/50612611975/artifacts/17360812091) è disponibile da firmare per le prove fisiche. La 0.8.0 integra le correzioni emerse dalla prova fisica. Il multiplayer è rinviato su richiesta dell'utente.

La versione comprende Allenamento, Sopravvivenza, Time Attack, quattro droni e blaster, scansione LiDAR, navigazione e collisioni, bonus, statistiche, effetti, audio spaziale, aptica, profili prestazionali e diagnostica. Per le limitazioni hardware e le prove necessarie consulta [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Ottenere l'IPA da Windows

1. Apri la scheda [Actions](https://github.com/giocrosti/-Vector-ar/actions) del repository.
2. Seleziona **Compila VECTOR AR unsigned**, poi **Run workflow** sul ramo `main`. Abilita `run_ui_tests` per includere i test sul simulatore.
3. Attendi che il workflow termini con successo. Apri l'esecuzione e scarica l'artifact **VectorAR-unsigned**.
4. Estrai `VectorAR-unsigned.ipa` dall'archivio scaricato. Per firmarlo e installarlo segui la [guida AltStore](GUIDA_ALTSTORE.md).

Il workflow usa un runner macOS, seleziona Xcode 16.4, esegue i test, compila per iPhone arm64 e conserva l'IPA e i log per 7 giorni. La firma personale e l'installazione richiedono una verifica con un iPhone reale.

## Documentazione

- [Stato del progetto](PROJECT_STATUS.md) e [roadmap](ROADMAP.md).
- [Installazione Windows](INSTALLAZIONE_WINDOWS.md), [AltStore Classic](GUIDA_ALTSTORE.md) e [installazione su iPhone](INSTALLAZIONE_IPHONE.md).
- [Architettura](ARCHITETTURA.md), [test](GUIDA_TEST.md) e [scansione LiDAR](GUIDA_SCANSIONE_LIDAR.md).
- [Problemi noti](BUG_NOTI.md), [changelog](CHANGELOG.md) e [istruzioni di sviluppo](AGENTS.md).
