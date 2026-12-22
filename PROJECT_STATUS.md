# Stato del progetto

## Prove comparative 0.13.3 A e 0.13.4 B

A comprende ingressi e misure, B aggiunge le ottimizzazioni. Prime prove Core superate (141 A, 143 B). Test statico inizialmente bloccato su entrambe, distanza fissata nel simulatore. Ripresa dalle [build A](https://github.com/giocrosti/-Vector-ar/actions/runs/51082773244) e [B](https://github.com/giocrosti/-Vector-ar/actions/runs/51081900576). Verificare esito e IPA prima di pubblicare. [Confronto iPhone](GUIDA_TEST.md) ancora necessario.

## [0.13.2 · Build 22 per iPhone](https://github.com/giocrosti/-Vector-ar/releases/tag/v0.13.2)

- Comparsa e salti Phantom tra 2 e 4 m in spazio libero osservato, con margine dai bordi. Fuoco nemico vincolato a profondità, griglia e linea di vista. Pulsante semiautomatico aggiornato dopo un tocco perso nei test.
- [CI completa](https://github.com/giocrosti/-Vector-ar/actions/runs/51049257047) su `e7fc9db`. Superati 130 test Core, 7 UI, 10 Python e build arm64. Tiro simulato 10/10 statico e 20/20 mobile. IPA e ZIP pubblici riscaricati e verificati. SHA-256 IPA `5818a532a3ca573e612acc749b8e1ed2bb93f5e845ccf165c7ecff0803a22425`.
- [Prove su iPhone](GUIDA_TEST.md) ancora necessarie per pareti, mobili, passaggio tra stanze, attese con profondità insufficiente, tocchi e prestazioni. [Problemi noti](BUG_NOTI.md).
- [Ripresa su un altro computer](RIPRESA_PROGETTO.md). Multiplayer rinviato. Versioni precedenti in [CHANGELOG.md](CHANGELOG.md).
