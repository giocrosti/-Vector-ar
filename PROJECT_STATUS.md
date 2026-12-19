# Stato del progetto

## Milestone 2 — in corso

- Drone Scout procedurale, HUD con mirino centrato sul viewport AR, prova di tiro, pausa per tracking e confini non sicuri e interrogazioni sulla ricostruzione.
- Integrazione in corso dei test matematici per raggio-triangolo, raggio-sfera, confronto delle distanze e collisione continua. Build macOS ancora da eseguire.

## Milestone 1 — completata (build e test automatici)

- Implementati scansione LiDAR, visualizzazione della mesh ARKit, tracking e recupero, griglia di occupazione, confini/barriere, salvataggio e ripristino mappa locale, diagnostica JSON con dati reali.
- Test superati sul runner macOS (10 XCTest e 7 Python); build Release iOS arm64 riuscita. [Esecuzione 50554342826](https://github.com/giocrosti/-Vector-ar/actions/runs/50554342826).
- IPA 0.2.0 verificato in `Build/Artifacts/Milestone1/VectorAR-unsigned.ipa` (412.005 byte, hash `1d6f9663bff39566037544a91454e4a789f00e7425aa05a7daf7ae0bd31209c0`).
- Da verificare su iPhone la resa della mesh, le soglie di scansione, la rilocalizzazione e l'accuratezza dei dati LiDAR. La mesh è il wireframe di RealityKit; copertura e settori inesplorati sono mostrati mediante valori e indicazioni.
- Milestone 2 in sviluppo. Milestone 3–7 ancora da implementare.

## Milestone 0 — completata (build e IPA)

- Implementato il prototipo SwiftUI, il package `VectorARCore`, il progetto XcodeGen, i permessi, l'icona e gli script di compilazione e packaging.
- Workflow manuale GitHub Actions eseguito con successo su macOS 15, Xcode 16.4 e XcodeGen 2.49.1. [Esecuzione 50552722084](https://github.com/giocrosti/-Vector-ar/actions/runs/50552722084).
- Test superati su Windows (7 Python, parsing YAML e sintassi Bash) e macOS (7 Python e 2 XCTest). Nessun test automatico fallito.
- Verificato l'IPA scaricato in `Build/Artifacts/VectorAR-unsigned.ipa` (250.931 byte, iPhoneOS arm64, iOS 18, eseguibile senza firma Mach-O e archivio integro). Artifact e log su GitHub fino al 26 dicembre 2026.
- Da verificare su iPhone 15 Pro la firma tramite AltStore Classic, l'installazione e l'avvio del prototipo.
- Configurati cinque ruoli Codex. TOML, modalità strict e configurazione effettiva del client verificati (Sol medio, massimo due sottoagenti). La delega dei ruoli sarà provata nelle prossime sessioni.
- La Milestone 1 è stata sviluppata con i ruoli `motore_ar` e `interfaccia`.
