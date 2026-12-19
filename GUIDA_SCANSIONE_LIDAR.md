# Guida alla scansione LiDAR

## Preparazione

1. Installa la versione della Milestone 1 e apri VECTOR AR.
2. Scegli **Apri scansione** e autorizza la fotocamera. È richiesto un iPhone con ARKit, ricostruzione della scena e informazioni di profondità supportate via LiDAR; controlla la voce hardware nella diagnostica.
3. Rimani fermo durante l'avvio. Inquadra lentamente pavimento, pareti, angoli, soffitto e mobili. Evita movimenti bruschi e mantieni visibile l'ambiente circostante.
4. Controlla la qualità del tracking, il volume libero osservato e le indicazioni dinamiche. La mesh mostra la geometria ricostruita da ARKit. La copertura misura la parte dell'arena realmente osservata e può restare bassa dove ci sono ostacoli o zone inaccessibili.
5. In **Controlli scansione** scegli il semilato dell'arena. Aggiungi barriere virtuali davanti al telefono nelle zone che vuoi escludere. Reimposta la scansione se hai cambiato ambiente.
6. Attendi **Ambiente pronto**. Questo stato richiede evidenze di profondità e tracking normale; verifica comunque lo spazio fisico prima di giocare.

## Salvataggio e ripristino

Quando la mappatura è sufficientemente stabile, puoi salvare l'ambiente in **Controlli scansione**. La mappa ARKit e le impostazioni restano sul dispositivo. Quando ripristini la mappa, inquadra nuovamente lo stesso ambiente e attendi la relocalizzazione; il sistema deve acquisire osservazioni fresche. Se il tracking non si ristabilisce, reimposta e scansiona da capo.

## Diagnostica

Apri **Diagnostica** per vedere prestazioni, tracking, triangoli, ancore, superfici e dati della griglia. Premi **Prepara diagnostica JSON** e condividi il file con Codex. L'esportazione non include immagini o video della fotocamera e non esporta la mappa dell'ambiente.

Le istruzioni e le soglie dovranno essere confermate tramite prove fisiche su iPhone 15 Pro. [Ricostruzione ARKit](https://developer.apple.com/documentation/arkit/arworldtrackingconfiguration/scenereconstruction), [salvataggio e relocalizzazione](https://developer.apple.com/documentation/arkit/managing-session-life-cycle-and-tracking-quality).
