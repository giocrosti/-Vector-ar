# Problemi noti e verifiche aperte

- Nella 0.9.0 la velocità di acquisizione iniziale dipende dai dati LiDAR disponibili. Il simulatore verifica l’accesso rapido e la gestione del dispositivo privo di LiDAR. Avvio effettivo, tempi, volo e aptica richiedono un iPhone compatibile.

- La build iOS 0.7.0, tutti i test Core e i test UI di navigazione sul simulatore hanno esito positivo. L'utente ha installato e provato la versione 0.7.0 su iPhone.
- L'utente ha segnalato movimento a scatti, colpi invisibili e comandi scomodi nella 0.7.0. La 0.8.0 ha superato i 78 test automatici; le correzioni richiedono validazione fisica.
- Non sono ancora disponibili misure su iPhone 15 Pro per precisione LiDAR, occlusione parziale, stabilità del tracking, rilocalizzazione, navigazione multidrone, 60 FPS e stato termico. Le soglie conservative possono impedire lo spawn quando lo spazio osservato è insufficiente; occorre completare la scansione o ridurre l'arena.
- La resa di audio spaziale, aptica, modelli ed effetti e l'ergonomia dell'HUD richiedono le prove in `GUIDA_TEST.md`. Le metriche diagnostiche FPS misurano il flusso AR e non costituiscono un benchmark hardware del rendering.
- La diagnostica grafica campiona localmente la griglia e la geometria per limitare il carico. Il JSON non include mappe o immagini dell'ambiente.
- Il multiplayer è rinviato per decisione dell'utente.
