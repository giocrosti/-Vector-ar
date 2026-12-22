# Stato del progetto

## 0.13.1 · Build 21, sorgenti su main

Coperture con mesh e profondità LiDAR, interruzione del fuoco, manovra laterale e controllo dei colpi in entrambe le direzioni. [CI completa](https://github.com/giocrosti/-Vector-ar/actions/runs/51015587971) su `1713302` superata con 127 test Core, 7 UI, 10 Python e build arm64. Tiro simulato 10/10 statico e 20/20 in movimento. Dopo un tocco sintetico perso il test usa una pressione di 0,18 s. Ancora da provare su iPhone con [divano e mobili](GUIDA_TEST.md), inclusi i tocchi rapidi e la fluidità. [Pre-release 0.13.1](https://github.com/giocrosti/-Vector-ar/releases/tag/v0.13.1) dal commit `057ecaa`. [Build](https://github.com/giocrosti/-Vector-ar/actions/runs/51022394224) arm64 verificata. IPA e ZIP riscaricati dai link pubblici e confrontati con gli originali. SHA-256 IPA `2965ab624e2fdde1ccb35b06bc3cd49e6d4fc4363e55d8e02507b38f05771c5a`.

## Revisione single player

- [Fase 0](https://github.com/giocrosti/-Vector-ar/actions/runs/50882219807) e [fase 1](https://github.com/giocrosti/-Vector-ar/actions/runs/50887689980) verificate. In fase 1 superati 103 test Core e 7 UI, 10/10 sul bersaglio statico e 20/20 sullo Scout con mira automatizzata. Sul simulatore tutti i contatti derivano dalla verifica geometrica di riserva.
- [Fasi 2–3](https://github.com/giocrosti/-Vector-ar/actions/runs/50998169638) verificate insieme dopo il timeout della fase 2. [Fase 4](https://github.com/giocrosti/-Vector-ar/actions/runs/50998840939) superata con 117 test Core, 9 Python e build arm64.
- [Fase 5 e verifica finale](https://github.com/giocrosti/-Vector-ar/actions/runs/51000042367) su `50cb6ba`. Superati 121 test Core, 7 UI e 10 Python, build arm64 riuscita. Confermati 10/10 da fermo e 20/20 in movimento con mira automatizzata, tutti tramite sfera di riserva. Verificate le 32 coppie arma e drone.
- [Prove iPhone](GUIDA_TEST.md) ancora necessarie per LiDAR, movimento, resa USDZ, audio, vibrazioni e confronto prestazioni entro il 15%.
- [Pre-release 0.13.0](https://github.com/giocrosti/-Vector-ar/releases/tag/v0.13.0) · build 20 dal commit `7d6ae44`. [CI di rilascio](https://github.com/giocrosti/-Vector-ar/actions/runs/51003004692) verde con 121 test Core e 10 Python. IPA arm64 e ZIP riscaricati e verificati. Tutti gli 8 USDZ e i 59 WAV coincidono con il repository. SHA-256 IPA `ab40e89e48cddeca5ea4f5c7591f6b3cda2b8a51b87e234d82e0c1c1aecd49e7`.
- [Ripresa su un altro computer o in una nuova conversazione](RIPRESA_PROGETTO.md). Clone pulito verificato. Multiplayer rinviato.
