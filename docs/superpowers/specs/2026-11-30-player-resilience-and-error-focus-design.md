# Diseño: Resiliencia del Reproductor HLS y Foco en Pantalla de Error

**Fecha:** 2026-11-30  
**Alcance:** Cambio enfocado en `lib/features/player/` y sus pruebas (`test/features/player/`).

## Intención y Por Qué

Al reproducir video en Google TV (Xiaomi TV), la reproducción se interrumpe con *"Se interrumpió la reproducción del video."* de forma intermitente o al adelantar bastante. Además, cuando aparece la pantalla de error, los botones **Reintentar** y **Volver** no reciben foco con el control remoto, dejando al usuario atrapado hasta presionar Atrás.

La causa raíz combina tres problemas:
1. `LocalHlsPrefetchProxy` colapsa los *master playlists* a una sola variante (máxima calidad), eliminando el ABR nativo de ExoPlayer, descarga segmentos sin reintentos (un solo fallo devuelve `502`), y acumula prefetches sin cancelar al adelantar rápido.
2. `PlayerScreen` dispara `seekTo` sin debounce en cada pulsación/repetición y ante un error en runtime no intenta recuperarse desde el segundo actual (ni bajar a reproducción directa sin proxy ni re-resolver el stream) antes de rendirse.
3. `PlayerErrorOverlay` depende de `autofocus: true` en un árbol donde `_rootFocusNode` ya tiene el foco, por lo que nunca toma foco al montarse, y **Reintentar** reinicia desde el `startTime` inicial en lugar de la posición actual.

## Objetivos, No-Objetivos y Anti-Objetivos

- **Objetivos:**
  - Priorizar alta calidad en HLS conservando ABR real para que ExoPlayer pueda bajar de calidad suavemente en lugar de cortar la reproducción.
  - Hacer que la descarga de segmentos y el adelanto rápido toleren micro-cortes y saltos grandes sin saturar conexiones ni romper la reproducción.
  - Recuperarse automáticamente en segundo plano desde la posición actual antes de mostrar un error fatal.
  - Garantizar foco inmediato y navegación D-pad funcional en **Reintentar** y **Volver**, retomando desde el último segundo reproducido al reintentar.
- **No-Objetivos:**
  - Cambiar de librería de reproducción (se mantiene `video_player` / ExoPlayer).
  - Agregar selector manual de resolución en la UI.
- **Anti-Objetivos:**
  - Romper el soporte de pistas de audio separadas (`#EXT-X-MEDIA:TYPE=AUDIO`) o streams no-HLS (MP4 directo).
  - Perder la posición de reproducción al recuperarse automáticamente o al presionar **Reintentar**.

## Restricciones

- Plataforma: Flutter en Android TV / Google TV (`video_player` 2.9.5 / ExoPlayer).
- Debe replicar la resiliencia del reproductor web de Liss TV (`fragLoadingMaxRetry: 4`, prefetch acotado, cancelación al hacer seek y ABR activo).
- Debe mantener compatibilidad con headers personalizados (`Referer`, etc.) y listas de pruebas existentes en `test/features/player/`.

## Enfoques Considerados

1. **Opción A (Elegida) — Proxy multi-variante con ABR real + reintentos/cancelación + debounce al adelantar + recuperación automática:**
   - Mantiene el prefetch concurrente de segmentos mientras preserva todas las variantes del *master playlist* (ordenadas de mayor a menor calidad) para que ExoPlayer priorice alta calidad y baje de nivel si es necesario.
   - *Trade-off:* Requiere soportar múltiples variantes y cancelación de descargas obsoletas en el proxy, pero combina arranque rápido, ABR fluido y tolerancia a fallos.
2. **Opción B — Reproducción HLS directa en ExoPlayer (sin proxy local):**
   - Más simple, pero pierde el prefetch concurrente en servidores lentos y depende de la calidad inicial conservadora de ExoPlayer.
3. **Opción C — Proxy de una sola calidad con reintentos + bajada manual al fallar:**
   - Más rápido de cambiar, pero bajar de calidad implica reiniciar el reproductor (pausa visible) en vez de transición fluida por ABR.

**Por qué se eligió la Opción A:** El usuario requiere priorizar alta calidad sin sacrificar estabilidad (bajar calidad si hace falta antes de fallar), manteniendo el comportamiento probado del reproductor web.

## Diseño de la Solución

### 1. `LocalHlsPrefetchProxy` multi-variante y resiliente
- **Master playlist multi-variante (ABR real):**
  - Si el manifest es un *master playlist* sin audio separado (`#EXT-X-MEDIA:TYPE=AUDIO.*URI=`), en vez de colapsarlo a una sola media playlist, reescribir el master playlist conservando todas las variantes (ordenadas de mayor a menor resolución/bandwidth para priorizar alta calidad) apuntando a `/variant?v=<id>`.
  - Si el manifest ya es una *media playlist* directa, servirla como `/playlist.m3u8` (comportamiento compatible).
  - Cada variante carga y cachea su media playlist bajo demanda, reescribiendo segmentos a `/seg?v=<id>&i=<idx>` y claves/mapas (`#EXT-X-KEY`, `#EXT-X-MAP`) a `/raw?u=...`.
- **Reintentos y timeouts por segmento:**
  - `_fetchBytes` realiza hasta 4 intentos (1 inicial + 3 reintentos con backoff progresivo corto, p. ej. 250ms, 600ms, 1200ms) con timeout de conexión y lectura, evitando devolver `502` ante micro-cortes o resets TCP.
  - En errores HTTP definitivos de cliente (404/410) no desperdiciar reintentos largos; en 429/5xx/timeouts sí reintentar.
- **Prefetch acotado y cancelable al adelantar:**
  - Reducir `prefetchAhead` por defecto a `2` (como en la web) y `maxConnectionsPerHost` adecuado para que las descargas en background no bloqueen al segmento activo.
  - Rastrear el último segmento/variante activo (`generation` / ventana activa) y usar `HttpClientRequest.abort()` en prefetches que queden fuera de la ventana al hacer un salto grande (`seek`), liberando sockets inmediatamente.
  - Evitar almacenar segmentos obsoletos en caché si la generación cambió durante la descarga.

### 2. Debounce al adelantar y recuperación automática en `PlayerScreen`
- **Seek con debounce visual:**
  - Al pulsar/mantener izquierda o derecha repetidamente (`_seekBy`), acumular el objetivo (`_pendingSeekTarget`) para reflejarlo de inmediato en la barra de progreso y ejecutar `controller.seekTo(...)` tras ~250ms sin nuevas pulsaciones (evitando ráfagas de seeks sobre ExoPlayer y el proxy).
- **Recuperación automática en runtime (`_handleRuntimeError`):**
  - Guardar la última posición válida reproducida (`_lastKnownPositionSeconds`) en cada tick válido.
  - Ante `controller.value.hasError` en reproducción, ejecutar una escalera de recuperación automática antes de mostrar `PlayerErrorOverlay` (con indicador de carga y un máximo de intentos para evitar bucles):
    1. Si estaba usando `_hlsProxy`, reintentar la misma URL **sin proxy** (`allowPrefetchProxy: false`) desde `_lastKnownPositionSeconds`.
    2. Si ya estaba sin proxy (o falla el paso 1), re-resolver la sesión vía `playbackSessionResolverProvider` (por si expiró el token/URL del CDN) y reanudar desde `_lastKnownPositionSeconds`.
    3. Si existe `fallbackUrl` distinta y no usada aún, cambiar a `fallbackUrl` desde `_lastKnownPositionSeconds`.
    4. Solo si la escalera se agota, mostrar `PlayerErrorOverlay` con el mensaje de error.

### 3. Foco y Reintentar en `PlayerErrorOverlay` y `PlayerScreen`
- Agregar un `FocusNode` dedicado para el botón **Reintentar** (y opcionalmente **Volver**) en `PlayerErrorOverlay` (o pasado desde `PlayerScreen`) y solicitar foco explícitamente en `WidgetsBinding.instance.addPostFrameCallback` al entrar en estado `_error != null` (y al reconstruir si ningún botón del overlay tiene foco).
- Asegurar que en `_handleKey` de `PlayerScreen`, si `_error != null` y el foco cayó en `_rootFocusNode`, presionar flechas o Select redirija foco al botón **Reintentar** en lugar de quedar muerto.
- Navegación horizontal limpia entre **Reintentar** y **Volver** con D-pad (`arrowLeft` / `arrowRight`), y que **Reintentar** llame a `_loadSession` conservando `_lastKnownPositionSeconds` como `startTime`.

## Qué Queda a Criterio del Implementador

- Detalles exactos de los tiempos de backoff y del debounce de seek (~200–300ms) siempre que las pruebas unitarias cubran reintentos, cancelación al saltar de segmento y orden de variantes.
- Estructura exacta de helpers internos para rastrear requests abortables en `LocalHlsPrefetchProxy`.
- Cobertura de tests unitarios (proxy multi-variante, reintentos, cancelación de prefetches) y widget tests (foco automático en `PlayerErrorOverlay`, navegación D-pad entre `Reintentar` y `Volver`, retomar posición).
