# Ambient-Control

Un iPad viejo convertido en el panel del cuarto: música del Mac, luces, clima, tareas y reloj.

## Ambient, la app del iPad (`ipad/`)

App nativa con Liquid Glass. Necesita iPadOS 26 o posterior.

- **Música:** lo que suena en el Mac, con portada, avance, volumen y playlists. Necesita NotchWidgets con el cambio de `mac/`.
- **Luces:** tiras BLEDOM (las de Lotus Lantern) por Bluetooth, con escenas. El fondo toma su color.
- **Tareas:** los Recordatorios de Apple, los mismos del iPhone y el Mac, y el próximo evento del Calendario.
- **Clima**, **temporizador** y **reposo**: tras unos minutos sin tocarla queda solo la hora.
- **Siri y Atajos:** «Pon Película en Ambient», «Apaga las luces de Ambient».

Para instalarla, conecta el iPad al Mac con el cable y ejecuta `ipad/instalar.sh`. Con una cuenta gratis de Apple hay que repetirlo cada 7 días.

Para verla en el simulador con datos de ejemplo, usa los argumentos `-demo YES -pagina musica -escena 2`.

## El Mac (`mac/`)

`notchwidgets-control-ipad.patch` agrega «Control desde el iPad» al menú de NotchWidgets. Viene apagado. La conexión es por el wifi, cifrada con un código, y solo acepta órdenes de música.

## La página web

`index.html` es la primera versión, para abrir en Bluefy. No puede usar las luces mientras Ambient esté conectada a ellas.
