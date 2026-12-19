# Architettura

## Milestone 0

| Percorso | Responsabilità |
| --- | --- |
| `App/` | Entry point SwiftUI, schermata di avvio e Info.plist |
| `Core/` | Package Swift indipendente, identità del progetto e XCTest |
| `Resources/` | Catalogo asset e icona originale |
| `Scripts/` | Build iOS, controlli architettura e packaging |
| `Tests/` | Test Python per i metadati e la struttura dell'IPA |
| `.github/workflows/` | Pipeline macOS attivata manualmente |

`project.yml` genera `VectorAR.xcodeproj` con lo scheme condiviso `VectorAR`. L'app dipende dal package locale `VectorARCore`, che può essere compilato e testato su macOS indipendentemente da iOS. Non sono presenti librerie applicative di terze parti.

## Milestone 1

- `App/AR` gestisce la sessione ARKit e la sua integrazione RealityKit, il tracking, i permessi, la diagnostica e il ripristino della mappa AR.
- `App/Reconstruction` converte vertici e indici degli anchor in coordinate globali, e campiona la profondità filtrando le osservazioni a bassa affidabilità.
- `ScanOccupancyGrid` in `VectorARCore` rappresenta l'occupazione sparsa di voxel nel volume delimitato. Le celle sconosciute restano tali finché raggi di profondità validi non forniscono evidenza, e una cella occupata non viene liberata da osservazioni successive durante la stessa scansione.
- L'interfaccia SwiftUI usa un modello osservabile con snapshot dello stato. Il file diagnostico JSON è distinto dalla mappa privata salvata in locale.

## Evoluzione prevista

- ARKit e RealityKit saranno confinati ai moduli che gestiscono sessione, ricostruzione e rendering. La matematica, il modello di occupazione, le collisioni e la navigazione risiederanno in moduli indipendenti.
- Il motore tratterà spazio libero osservato, occupato e sconosciuto come stati distinti. Lo spazio sconosciuto resterà escluso da percorso e spawn.
- Occlusione, collisioni continue e verifica dei colpi saranno sistemi separati con test mirati.
- La logica di gioco e di rete condividerà modelli e configurazioni centralizzate. Il multiplayer avrà coordinate calibrate e host autorevole.

Il servizio Bonjour dichiarato segue [le indicazioni Apple sulla rete locale](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy).
