# Stato del progetto

## Milestone 3 — in corso

- Integrazione della navigazione autonoma, gestione degli stati del drone, controllo della linea visiva, attacco del drone e movimento con accelerazione e margini di sicurezza.
- Ricerca dei percorsi nel Core in sviluppo; test Swift e build macOS ancora da eseguire.

## Milestone 2 — completata (build e test automatici)

- Implementati drone Scout procedurale, HUD e raggio centrati sul viewport AR, prova di tiro, generazione in spazio verificato, sweep continuo con margine di sicurezza, intersezioni e pausa per tracking/confini non sicuri.
- I test sintetici 01–07 sono passati, incluso il modello matematico di occlusione parziale del test 04. Totale 24 XCTest e 7 Python su macOS. [Esecuzione 50555269335](https://github.com/giocrosti/-Vector-ar/actions/runs/50555269335).
- IPA 0.3.0 verificato in `Build/Artifacts/Milestone2/VectorAR-unsigned.ipa` (465.009 byte, SHA-256 `248fc07cdcc3284da392be13ceabbb994ad06ebb4971adf7e82f7799d7e04a96`).
- Da verificare su iPhone l'occlusione visiva, la precisione della mesh durante le collisioni e la possibilità di generare droni in stanze reali. Warning non bloccanti nel costruttore del modello, da rimuovere durante l'evoluzione del rendering.
- Milestone 3 in sviluppo. Milestone 4–7 ancora da implementare.

## Milestone 1 — completata (build e test automatici)

- Implementati scansione LiDAR, visualizzazione della mesh ARKit, tracking e recupero, griglia di occupazione, confini/barriere, salvataggio e ripristino mappa locale, diagnostica JSON con dati reali.
- Test superati sul runner macOS (10 XCTest e 7 Python); build Release iOS arm64 riuscita. [Esecuzione 50554342826](https://github.com/giocrosti/-Vector-ar/actions/runs/50554342826).
- IPA 0.2.0 verificato in `Build/Artifacts/Milestone1/VectorAR-unsigned.ipa` (412.005 byte, hash `1d6f9663bff39566037544a91454e4a789f00e7425aa05a7daf7ae0bd31209c0`).
- Da verificare su iPhone la resa della mesh, le soglie di scansione, la rilocalizzazione e l'accuratezza dei dati LiDAR. La mesh è il wireframe di RealityKit; copertura e settori inesplorati sono mostrati mediante valori e indicazioni.
- La Milestone 2 ha integrato i dati di scansione nel motore delle collisioni.

## Milestone 0 — completata (build e IPA)

- Implementato il prototipo SwiftUI, il package `VectorARCore`, il progetto XcodeGen, i permessi, l'icona e gli script di compilazione e packaging.
- Workflow manuale GitHub Actions eseguito con successo su macOS 15, Xcode 16.4 e XcodeGen 2.49.1. [Esecuzione 50552722084](https://github.com/giocrosti/-Vector-ar/actions/runs/50552722084).
- Test superati su Windows (7 Python, parsing YAML e sintassi Bash) e macOS (7 Python e 2 XCTest). Nessun test automatico fallito.
- Verificato l'IPA scaricato in `Build/Artifacts/VectorAR-unsigned.ipa` (250.931 byte, iPhoneOS arm64, iOS 18, eseguibile senza firma Mach-O e archivio integro). Artifact e log su GitHub fino al 26 dicembre 2026.
- Da verificare su iPhone 15 Pro la firma tramite AltStore Classic, l'installazione e l'avvio del prototipo.
- Configurati cinque ruoli Codex. TOML, modalità strict e configurazione effettiva del client verificati (Sol medio, massimo due sottoagenti). La delega dei ruoli sarà provata nelle prossime sessioni.
- La Milestone 1 è stata sviluppata con i ruoli `motore_ar` e `interfaccia`.
