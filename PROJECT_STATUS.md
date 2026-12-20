# Stato del progetto

## Revisione gameplay

- Fase 6 · HUD, audio e ondate 0.12. Indicatori dei droni, audio posizionale, aptica per arma, pausa di 4,5 secondi, boss e raccolte in aree osservate. Prova fisica in GUIDA_TEST.md.

- [CI fase 5](https://github.com/giocrosti/-Vector-ar/actions/runs/50673075387) superata con 95 test Core e 7 Python.
- Fase 5 · Grafica 0.11. Modelli procedurali PBR, luci emissive, ombre, riflessi e particelle. La fase 4 ha superato 95 test Core e 7 Python. Prova fisica in GUIDA_TEST.md.

- [IPA 0.10.0 verificato](https://github.com/giocrosti/-Vector-ar/actions/runs/50672487485/artifacts/17383984682) · 95 test Core e 7 Python superati.
- Fase 4 · Fuoco nemico. Direttore degli attacchi, preavviso sonoro, mira predittiva, capsula del giocatore e danni direzionali. Prova fisica in GUIDA_TEST.md.

- [CI fase 3](https://github.com/giocrosti/-Vector-ar/actions/runs/50672063211) superata con 84 test Core e 7 Python.
- Fase 3 · Volo e manovre. Sterzata continua, ingresso con portale, slot tattici e manovre distinte. Fase 2 verificata con 82 test Core e 7 Python. Prova fisica in GUIDA_TEST.md.

- Fase 2 · Armi e mira. Mira assistita regolabile, traccianti dalla bocca dell’arma, arma 3D e danni multipli per Arc e Nova. Fase 1 verificata con 77 test Core e 7 Python. Prova fisica in GUIDA_TEST.md.

- Fase 1 · Simulazione e collisioni. Simulazione a 60 Hz, collisioni sincrone su mesh e pausa senza rimozione dei droni. Fase 0 verificata con 74 test Core e 7 Python. Prova fisica in GUIDA_TEST.md.

- Fase 0 · Taratura e diagnostica. Parametri persistenti, scambio JSON, contatori per causa e tempi p50/p95. Prova fisica in GUIDA_TEST.md.

## VECTOR AR 0.9.0 — single player

- **Gioca** apre Sopravvivenza con tracking locale ARKit e mappatura LiDAR continua. La preparazione manuale è facoltativa. Aggiunti mira con zoom, HUD laterale, doppio impulso al danno e pianificazione anticipata delle virate.
- [Build 10f6794](https://github.com/giocrosti/-Vector-ar/actions/runs/50644174290) riuscita su Xcode 16.4. Superati 70 test Core, 7 Python e 4 di navigazione su simulatore.
- [IPA iOS arm64 unsigned](https://github.com/giocrosti/-Vector-ar/actions/runs/50644174290/artifacts/17373662324) disponibile fino al 27 dicembre 2026. Copia verificata in `Build/Artifacts/0.9.0/VectorAR-unsigned.ipa`, 864.112 byte. SHA-256 `3c1de6c849e031b2cfd7a40fc20662be3388317e9f13402a09f75c2280e42519`.
- Prove iPhone aperte in `GUIDA_TEST.md` per tempo di comparsa dei droni, fluidità, mira, schivata, vibrazioni, tracking e occlusione in stanze collegate.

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
