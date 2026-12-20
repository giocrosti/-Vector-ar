# Stato del progetto

## VECTOR AR 0.8.0 — correzioni dopo prova iPhone

- Riscontri 0.7.0: installazione e scansione riuscite; movimento a scatti, colpi invisibili, HUD poco ergonomico e arena percepita come limitata a una stanza.
- Implementati movimento interpolato, proiettili schivabili con preavviso, effetti di sparo e ricarica, contatore munizioni, comandi orizzontali e arena estendibile a stanze collegate.
- [Build 0.8.0](https://github.com/giocrosti/-Vector-ar/actions/runs/50640335824) su macOS, Xcode 16.4: **68 XCTest Core, 7 Python e 3 XCUITest**, tutti superati.
- [IPA unsigned 0.8.0](https://github.com/giocrosti/-Vector-ar/actions/runs/50640335824/artifacts/17372281293), verificato iOS arm64, 841.824 byte. SHA-256 `e3481271a95573988d77750c39a0be3d4635e42135d44fad9b5ff231289d9a31`. Disponibile su GitHub fino al 27 dicembre 2026; copia locale `Build/Artifacts/0.8.0/VectorAR-unsigned.ipa` e log `Build/Logs/CI-50640335824`.
- Gameplay, proiettili visibili, schivata, ergonomia orizzontale e scansione multistanza da validare sul dispositivo reale (vedi `GUIDA_TEST.md`).

## Milestone single player completate (0.7.0)

| Milestone | Esito |
| --- | --- |
| 0 — Progetto e CI | Completata · [build](https://github.com/giocrosti/-Vector-ar/actions/runs/50552722084) |
| 1 — LiDAR e tracking | Completata · [build](https://github.com/giocrosti/-Vector-ar/actions/runs/50554342826) |
| 2 — Collisioni e colpi | Completata · [build](https://github.com/giocrosti/-Vector-ar/actions/runs/50555269335) |
| 3 — Navigazione e AI | Completata · [build](https://github.com/giocrosti/-Vector-ar/actions/runs/50556174735) |
| 4 — Single player | Completata · [build](https://github.com/giocrosti/-Vector-ar/actions/runs/50609668881) |
| 5 — UI, modelli ed effetti | Completata · [build](https://github.com/giocrosti/-Vector-ar/actions/runs/50610975746) |
| 6 — Multiplayer | Rinviata su richiesta dell'utente |
| 7 — Ottimizzazione e regressione | Completata · [build finale](https://github.com/giocrosti/-Vector-ar/actions/runs/50612611975) |

### Implementazione

- Scansione LiDAR, griglia di occupazione, gestione tracking, arena e barriere, salvataggio mappa, collisioni continue, occlusione RealityKit, verifica dei colpi e navigazione A* con AI e separazione multidrone.
- Allenamento, Sopravvivenza e Time Attack; quattro difficoltà, droni e blaster, bonus, statistiche offline, interfaccia italiana, modelli animati, effetti, audio spaziale e aptica.
- Profili prestazionali adattivi, diagnosi e visualizzazioni individuali, JSON senza immagini o mappa privata, pool di entità e livelli di dettaglio.
- Configurazione multi-agente Codex salvata e utilizzata. Nessuna API a pagamento o servizio di gioco esterno.

### Test e artefatto precedente (0.7.0)

- macOS con Xcode 16.4: **58 XCTest Core, 7 Python e 3 XCUITest su iPhone 16 Pro simulato, tutti superati**. I casi sintetici 01–08 sono inclusi nella regressione. Nessun test automatico fallito nella build finale.
- IPA unsigned iOS 18 arm64, versione 0.7.0, verificato con `Scripts/verify_ipa.py`. File locale `Build/Artifacts/Milestone7/VectorAR-unsigned.ipa`, 795.163 byte, SHA-256 `05e163f31755f30081662a19b45ede68eadcf3370e1f86477062e2d017b78f92`.
- Artifact [VectorAR-unsigned](https://github.com/giocrosti/-Vector-ar/actions/runs/50612611975/artifacts/17360812091) e [log](https://github.com/giocrosti/-Vector-ar/actions/runs/50612611975) disponibili fino al 27 dicembre 2026; copia locale dei log in `Build/Logs/CI-50612611975`.

### Verifiche fisiche ancora necessarie

Rilocalizzazione e scansione multistanza su iPhone 15 Pro, spawn e collisioni in stanze reali, resa dell'occlusione parziale, più droni, audio/aptica, HUD e misurazione di FPS/temperatura. Le soglie sono conservative e possono richiedere più scansione o un'arena più piccola. Seguire `GUIDA_TEST.md` ed esportare la diagnostica in caso di problemi.

Prossimo obiettivo: validazione fisica della 0.8.0. Multiplayer in una sessione futura.
