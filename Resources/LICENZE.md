# Risorse VECTOR AR

Le geometrie dei droni, dei blaster, dei portali e degli effetti sono originali del progetto e vengono costruite proceduralmente in RealityKit. I materiali sono definiti nel codice Swift. Le riflessioni AR sono prodotte sul dispositivo.

Le forme d’onda di gioco vengono generate da SoundDesign.swift a partire da oscillatori, inviluppi e rumore deterministico originali. I simboli di sistema e gli effetti particellari RealityKit sono forniti dai framework Apple.

## Campioni audio originali

I file WAV in `Resources/Audio` sono stati sintetizzati appositamente per VECTOR AR con Python, usando oscillatori, modulazione, inviluppi e rumore deterministico. Sono originali del progetto e non contengono registrazioni, librerie di campioni o musica di terzi. Formato PCM mono, 16 bit, 44.100 Hz.

- `pulse.wav`, `flux.wav`, `nova.wav`, `arc.wav`: spari delle quattro armi.
- `hit.wav`, `blocked.wav`, `destroyed.wav`: impatti ed esplosione del drone.
- `reload.wav`, `bonus.wav`, `enemy.wav`, `charging.wav`, `whistle.wav`, `shield.wav`, `heartbeat.wav`: azioni, carica, passaggio del proiettile e feedback del giocatore.
- `droneScout.wav`, `droneSentinel.wav`, `droneTitan.wav`, `dronePhantom.wav`: ronzii in loop da due secondi.
- `ambient.wav`, `musicTension.wav`: composizione originale in due tracce sincronizzate da otto secondi a 120 BPM. Il secondo strato cresce con le ondate.

`SoundDesign.swift` conserva la sintesi deterministica di riserva per tutti i segnali.

## Stanza virtuale

Geometria, materiali e illuminazione della stanza sono originali e generati in VirtualRoom.swift. Nessuna risorsa esterna.

I segnali di conferma, impatto e rottura dello scudo sono sintesi originali di SoundDesign.swift.
