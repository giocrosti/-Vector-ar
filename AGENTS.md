# Istruzioni permanenti VECTOR AR

## Metodo di lavoro

- Lavora su una milestone alla volta e leggi solo i file pertinenti.
- Riutilizza il codice esistente, evita riscritture superflue e suddividi gli interventi in passi verificabili.
- Esegui i test pertinenti dopo ogni modifica. Evita compilazioni complete ripetute se bastano test mirati.
- Dopo due tentativi falliti sullo stesso problema, documenta il risultato e rivaluta l'approccio.
- Mantieni `PROJECT_STATUS.md` conciso e aggiornato. Registra qui le decisioni architetturali e aggiorna la documentazione pertinente.
- Registra commit descrittivi quando autorizzato. Chiedi autorizzazione prima di nuove pubblicazioni o servizi a pagamento.
- Distingui sempre test eseguiti, test falliti, test mancanti e prove che richiedono iPhone.

## Decisioni architetturali

- App iOS nativa SwiftUI, deployment target iOS 18, Swift 6, iPhone come famiglia prioritaria.
- XcodeGen con `project.yml` come fonte del progetto e dello scheme condiviso. Il progetto generato è ignorato da Git.
- `Core` è un package Swift locale senza dipendenze esterne o API ARKit e RealityKit. La logica di gioco futura deve essere testabile isolatamente con `swift test --package-path Core`.
- `App` contiene composizione SwiftUI e metadati. I moduli AR, ricostruzione, fisica, navigazione, AI, modalità, rendering, audio, haptics, rete, persistenza e diagnostica sono da introdurre progressivamente.
- Il servizio Bonjour previsto è `vector-ar`, da mantenere coerente con `ProjectIdentity` e `Info.plist`. Il bundle identifier provvisorio è `it.vectorar.game`.
- Compilazione manuale su GitHub Actions con macOS 15 e Xcode 16.4. Build Release per iphoneos arm64, firma disabilitata, artefatti temporanei. Nessun segreto Apple, profilo o entitlement a pagamento nel codice.
- Compatibilità hardware AR verificata a runtime. Lo spazio sconosciuto è bloccato per movimento e spawn dei droni. Separare occlusione visiva, collisione continua e verifica dei colpi.
- Interfaccia in italiano, modalità single player offline, multiplayer locale con host autorevole e coordinate AR condivise. Nessuna identificazione biometrica o trasmissione di immagini della fotocamera.
