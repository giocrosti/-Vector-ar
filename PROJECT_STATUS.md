# Stato del progetto

## Milestone 1 — in corso

- Implementazione di scansione LiDAR, mesh RealityKit, tracking, arena e diagnostica. `VectorARCore` include una griglia di occupazione a voxel con celle libere, occupate e sconosciute.
- Test sintetici della griglia aggiunti. I test Swift e la build iOS verranno eseguiti sul runner macOS al termine dell'integrazione.
- Prove fisiche da eseguire su iPhone 15 Pro e sulle altre configurazioni hardware compatibili.

## Milestone 0 — completata (build e IPA)

- Implementato il prototipo SwiftUI, il package `VectorARCore`, il progetto XcodeGen, i permessi, l'icona e gli script di compilazione e packaging.
- Workflow manuale GitHub Actions eseguito con successo su macOS 15, Xcode 16.4 e XcodeGen 2.49.1. [Esecuzione 50552722084](https://github.com/giocrosti/-Vector-ar/actions/runs/50552722084).
- Test superati su Windows (7 Python, parsing YAML e sintassi Bash) e macOS (7 Python e 2 XCTest). Nessun test automatico fallito.
- Verificato l'IPA scaricato in `Build/Artifacts/VectorAR-unsigned.ipa` (250.931 byte, iPhoneOS arm64, iOS 18, eseguibile senza firma Mach-O e archivio integro). Artifact e log su GitHub fino al 26 dicembre 2026.
- Da verificare su iPhone 15 Pro la firma tramite AltStore Classic, l'installazione e l'avvio del prototipo.
- Configurati cinque ruoli Codex. TOML, modalità strict e configurazione effettiva del client verificati (Sol medio, massimo due sottoagenti). La delega dei ruoli sarà provata nelle prossime sessioni.
- Milestone 1 in sviluppo. Milestone 2–7 ancora da implementare.
