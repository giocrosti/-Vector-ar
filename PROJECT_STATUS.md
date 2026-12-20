# Stato del progetto

## VECTOR AR · single player

- **0.12.3** · [IPA iOS arm64 unsigned](https://github.com/giocrosti/-Vector-ar/actions/runs/50676123427/artifacts/17387070435) con firma personale. [Schermate](https://github.com/giocrosti/-Vector-ar/actions/runs/50676123427/artifacts/17387030673). Artifact temporanei fino al 27 dicembre 2026. Nessuna release pubblicata.
- [CI finale](https://github.com/giocrosti/-Vector-ar/actions/runs/50676123427) superata con 97 test Core, 7 Python e 5 UI su iPhone 16 Pro simulato. Copia locale verificata, SHA-256 `5c4e548017710980a304638c057f76e9d0cb3d3bc25010f444eb1293239b5f75`.
- Fase 7 · Stanza virtuale con touch e giroscopio. Schermate controllate in orizzontale con drone, cambio visuale e munizioni da 16 a 15. Il simulatore usa volumi semplificati per la grafica. Multiplayer rinviato.
- Fasi 0–5 verificate in CI. Taratura, simulazione a 60 Hz, collisioni, mira, IA, fuoco nemico e modelli procedurali. Fase 6 con audio spaziale, HUD, aptica, ondate e raccolte.
- Su iPhone restano le prove di fluidità, tracking tra stanze, precisione dei colpi, comandi, audio e vibrazioni in [GUIDA_TEST.md](GUIDA_TEST.md).
