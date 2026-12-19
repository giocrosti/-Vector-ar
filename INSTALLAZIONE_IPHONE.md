# Installazione e aggiornamento su iPhone

Richiedi prima un artifact ottenuto da una compilazione GitHub Actions con esito positivo. Conserva l'IPA sul telefono in File, ad esempio tramite un trasferimento USB o iCloud Drive. L'iPhone deve eseguire iOS 18 o successivo.

1. Configura [AltStore Classic](GUIDA_ALTSTORE.md), mantieni AltServer attivo e collega iPhone e PC via USB o Wi-Fi.
2. In iPhone apri Impostazioni > Privacy e sicurezza > Modalità sviluppatore. Attivala, riavvia e conferma con il codice del dispositivo. [Istruzioni Apple](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device).
3. Apri AltStore Classic, vai in **My Apps**, tocca **+** e scegli `VectorAR-unsigned.ipa` in File.
4. Attendi firma e installazione. Se richiesto, autorizza il profilo sviluppatore personale in Impostazioni > Generali > VPN e gestione dispositivo.
5. Apri VECTOR AR. Nella Milestone 0 dovresti vedere la schermata tecnica con il numero di versione.

Per aggiornare il gioco, scarica una nuova build e ripeti l'importazione dell'IPA usando lo stesso account Apple. Rinnova la firma periodicamente come descritto nella guida AltStore. Se l'installazione fallisce, annota il testo esatto dell'errore e la versione iOS e AltStore impiegata.
