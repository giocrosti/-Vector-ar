# VECTOR AR

Videogioco iOS originale di laser tag in realtà aumentata, progettato per iPhone 15 Pro e gli altri iPhone con LiDAR compatibili.

## Stato attuale

Milestone 0 completata. Il prototipo SwiftUI è stato compilato e i test sono passati. Il [primo IPA unsigned](https://github.com/giocrosti/-Vector-ar/actions/runs/50552722084) è disponibile. La firma e l'avvio su iPhone devono ancora essere verificati. Le funzionalità di gioco iniziano dalla Milestone 1.

## Ottenere l'IPA da Windows

1. Apri la scheda [Actions](https://github.com/giocrosti/-Vector-ar/actions) del repository.
2. Seleziona **Compila VECTOR AR unsigned**, poi **Run workflow** sul ramo `main`.
3. Attendi che il workflow termini con successo. Apri l'esecuzione e scarica l'artifact **VectorAR-unsigned**.
4. Estrai `VectorAR-unsigned.ipa` dall'archivio scaricato. Per firmarlo e installarlo segui la [guida AltStore](GUIDA_ALTSTORE.md).

Il workflow usa un runner macOS, seleziona Xcode 16.4, esegue i test, compila per iPhone arm64 e conserva l'IPA e i log per 7 giorni. La firma personale e l'installazione richiedono una verifica con un iPhone reale.

## Documentazione

- [Stato del progetto](PROJECT_STATUS.md) e [roadmap](ROADMAP.md).
- [Installazione Windows](INSTALLAZIONE_WINDOWS.md), [AltStore Classic](GUIDA_ALTSTORE.md) e [installazione su iPhone](INSTALLAZIONE_IPHONE.md).
- [Architettura](ARCHITETTURA.md), [test](GUIDA_TEST.md) e [scansione LiDAR](GUIDA_SCANSIONE_LIDAR.md).
- [Problemi noti](BUG_NOTI.md), [changelog](CHANGELOG.md) e [istruzioni di sviluppo](AGENTS.md).
