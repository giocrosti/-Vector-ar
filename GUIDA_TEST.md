# Guida ai test

## Verifiche automatiche

| Comando | Scopo |
| --- | --- |
| `python -m unittest discover -s Tests -p 'test_*.py' -v` | Permessi, icona e packaging su Windows o macOS |
| `swift test --package-path Core` | Compilazione del package e XCTest, su macOS con Xcode |
| `bash Scripts/build_unsigned.sh` | Generazione progetto, test, build iOS arm64 e verifica Mach-O |
| `python Scripts/verify_ipa.py percorso/VectorAR-unsigned.ipa --version 0.2.0` | Verifica locale di integrità, architettura e assenza di firma dell'IPA scaricato |

La pipeline GitHub Actions esegue questi controlli prima del packaging. Conserva il log della compilazione, i risultati XCTest e il risultato Xcode negli artifact. I test di packaging usano bundle sintetici per verificare la struttura e il rifiuto di input errati.

## Prova fisica Milestone 0

1. Firma e installa l'IPA con AltStore Classic.
2. Verifica che il nome e l'icona siano corretti.
3. Apri l'app e controlla che mostri VECTOR AR, Prototipo tecnico e la versione 0.1.0.
4. Ruota il telefono, chiudi e riapri l'app. Segnala eventuali crash o problemi visivi.

## Milestone 1

I test Swift della griglia verificano lo spazio sconosciuto, l'integrazione dei raggi, la precedenza delle superfici occupate, i limiti dell'arena, la conversione in voxel e il reset.

Prove su iPhone 15 Pro:

1. Avvia la scansione e concedi il permesso fotocamera. Controlla che il tracking diventi normale e la mesh compaia sulle superfici reali; disattiva e riattiva la mesh.
2. Scansiona pareti, pavimento, mobili e angoli. Verifica che il numero di triangoli e il volume osservato crescano con le osservazioni e non con il semplice tempo trascorso.
3. Copri temporaneamente la fotocamera o manda l'app in background. Verifica che lo stato pronto venga revocato e che il recupero del tracking sia segnalato.
4. Cambia il confine dell'arena, aggiungi e rimuovi una barriera, salva una mappa stabile e ripristinala. Controlla la relocalizzazione nello stesso spazio e la richiesta di nuova scansione se il ripristino fallisce.
5. Esporta la diagnostica JSON. Condividi il file in caso di problemi, indicando la versione iOS e il comportamento osservato.

I test sulle collisioni, i colpi, la navigazione e le altre modalità saranno introdotti nelle milestone pertinenti. Occlusione visiva, stabilità del tracking e prestazioni richiedono prove fisiche.
