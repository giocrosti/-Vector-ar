# Guida ai test

## Verifiche automatiche

| Comando | Scopo |
| --- | --- |
| `python -m unittest discover -s Tests -p 'test_*.py' -v` | Permessi, icona e packaging su Windows o macOS |
| `swift test --package-path Core` | Compilazione del package e XCTest, su macOS con Xcode |
| `bash Scripts/build_unsigned.sh` | Generazione progetto, test, build iOS arm64 e verifica Mach-O |

La pipeline GitHub Actions esegue questi controlli prima del packaging. Conserva il log della compilazione, i risultati XCTest e il risultato Xcode negli artifact. I test di packaging usano bundle sintetici per verificare la struttura e il rifiuto di input errati.

## Prova fisica Milestone 0

1. Firma e installa l'IPA con AltStore Classic.
2. Verifica che il nome e l'icona siano corretti.
3. Apri l'app e controlla che mostri VECTOR AR, Prototipo tecnico e la versione 0.1.0.
4. Ruota il telefono, chiudi e riapri l'app. Segnala eventuali crash o problemi visivi.

I test matematici sulle collisioni, i colpi, la navigazione e il tracking saranno introdotti nelle milestone pertinenti. Occlusione visiva LiDAR, stabilità del tracking e prestazioni richiederanno prove fisiche. L'esportazione dei log diagnostici JSON è prevista dalla Milestone 1. Per ora condividi il log Actions, oppure il testo dell'errore e la versione iOS, evitando dati personali.
