# Stato del progetto

## Milestone 7 — in corso (finale single player)

- Profili grafici adattivi, gestione termica e dell'energia, pool di effetti, dettaglio dinamico, diagnostica estesa della scena e della partita. Test Core e test UI del simulatore in preparazione.
- Milestone 6 multiplayer rinviata per decisione dell'utente; nessuna funzionalità multiplayer sviluppata.

## Milestone 5 — completata (build e test automatici)

- Implementati interfaccia single player, HUD adattivo, anteprima 3D senza fotocamera, quattro modelli distinti e propulsori animati, fasci di tiro limitati dalla geometria, particelle, audio spaziale originale, feedback aptico e impostazioni persistenti.
- Tutti i 51 XCTest e 7 Python superati. [Build macOS 50610975746](https://github.com/giocrosti/-Vector-ar/actions/runs/50610975746) riuscita; IPA 0.6.0 verificato in `Build/Artifacts/Milestone5/VectorAR-unsigned.ipa` (710.761 byte, SHA-256 `a47139e7f20391443803ecd7914d71e98dedd97adeebf0fb18160be2fa499171`).
- Da verificare su iPhone audio, aptica, resa 3D/occlusione e HUD durante le partite; link comunicato all'utente.
- La Milestone 6 multiplayer è rinviata. Prossimo obiettivo: Milestone 7, ottimizzazione, diagnostica estesa e test finali single player.

## Milestone 4 — completata (build e test automatici)

- Implementate modalità Allenamento (statico/mobile), Sopravvivenza a ondate con boss e Time Attack, quattro difficoltà, quattro droni, blaster Pulse/Flux/Nova/Arc, ricarica e calore, bonus e cronologia locale. Movimento multidrone verificato e gestione della prima intersezione del tiro.
- Tutti i 48 XCTest e 7 Python superati. [Build macOS 50609668881](https://github.com/giocrosti/-Vector-ar/actions/runs/50609668881) riuscita; IPA 0.5.0 verificato in `Build/Artifacts/Milestone4/VectorAR-unsigned.ipa` (598.682 byte, SHA-256 `8553b4ae44d020f19e8f4479b2bae09d87e3b3a97b612c708c97279a9b9cf387`).
- Da verificare su iPhone le tre modalità, collisioni e separazione in AR, prestazioni e bilanciamento. Il link per le prove è stato comunicato all'utente.
- Ambito aggiornato dall'utente: esclusivamente single player. La Milestone 6 multiplayer è rinviata; si proseguirà con 5 e 7.

## Milestone 3 — completata (build e test automatici)

- Implementati A* 3D con levigatura verificata, macchina a stati completa del drone, controllo della visibilità, attacchi verificati del drone, traiettorie con accelerazione e separazione.
- Test sintetici di percorso, apertura, aggiornamento ostacoli e droni convergenti (test 08) superati. Totale 35 XCTest e 7 Python; [build macOS 50556174735](https://github.com/giocrosti/-Vector-ar/actions/runs/50556174735) riuscita.
- IPA 0.4.0 verificato in `Build/Artifacts/Milestone3/VectorAR-unsigned.ipa` (494.359 byte, SHA-256 `71434853e292c6f7f338db0864efa13624ee74ef5a9424250a5f2c2ba8299c4d`).
- Da verificare su iPhone l'AI in ambienti reali, i tempi di ricerca e la fluidità. La prova attuale ha un drone; la separazione multidrone è testata nel Core e verrà integrata nella Milestone 4.
- La Milestone 4 ha integrato più droni e completato le regole single player.

## Milestone 2 — completata (build e test automatici)

- Implementati drone Scout procedurale, HUD e raggio centrati sul viewport AR, prova di tiro, generazione in spazio verificato, sweep continuo con margine di sicurezza, intersezioni e pausa per tracking/confini non sicuri.
- I test sintetici 01–07 sono passati, incluso il modello matematico di occlusione parziale del test 04. Totale 24 XCTest e 7 Python su macOS. [Esecuzione 50555269335](https://github.com/giocrosti/-Vector-ar/actions/runs/50555269335).
- IPA 0.3.0 verificato in `Build/Artifacts/Milestone2/VectorAR-unsigned.ipa` (465.009 byte, SHA-256 `248fc07cdcc3284da392be13ceabbb994ad06ebb4971adf7e82f7799d7e04a96`).
- Da verificare su iPhone l'occlusione visiva, la precisione della mesh durante le collisioni e la possibilità di generare droni in stanze reali. Warning del modello risolti nella Milestone 3.
- Milestone 3 completata. Milestone 4–7 ancora da implementare.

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
