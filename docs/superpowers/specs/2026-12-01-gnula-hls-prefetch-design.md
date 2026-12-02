# Diseño: Prefetch Concurrente HLS para Gnula en Alta Calidad (Smart TV)

**Fecha:** 2026-12-01  
**Alcance:** Cambio acotado en `lib/features/player/` y `test/features/player/`, con verificación obligatoria en la Xiaomi TV compilando el APK en modo `release`.

## Intención y Por Qué

En `lisstv_smarttv`, los videos de **Gnula** (y cualquier stream con ancho de banda limitado por conexión) se traban frecuentemente esperando la descarga del siguiente segmento HLS, degradando la UX.

En la web (`liss-tv`) esto se resolvió con prefetch concurrente de segmentos ([hls-concurrent-loader.ts](file:///C:/Users/casti/Desktop/web/liss-tv/utils/hls-concurrent-loader.ts)), buffer más grande y tope a 720p. En Smart TV ya existe [LocalHlsPrefetchProxy](file:///C:/Users/casti/DEsktop/apps/lisstv_smarttv/lib/features/player/data/local_hls_prefetch_proxy.dart), pero actualmente se omite para Gnula y streams `directSegments: true` debido al fix de audio del 30 de noviembre ([2026-11-30-gnula-audio-fix-design.md](file:///C:/Users/casti/DEsktop/apps/lisstv_smarttv/docs/superpowers/specs/2026-11-30-gnula-audio-fix-design.md)). Al omitirlo, ExoPlayer descarga un solo segmento a la vez de forma secuencial.

## Objetivos, No-Objetivos y Anti-Objetivos

- **Objetivos:**
  - Lograr reproducción fluida sin pausas entre segmentos en **Gnula** y streams lentos, manteniendo **alta calidad (1080p / ABR sin tope a 720p)**.
  - Reactivar `LocalHlsPrefetchProxy` para Gnula garantizando que el **audio funcione en el 100% de los streams** (SaveFiles, Vidara y manifiestos cacheados en MinIO) en la Xiaomi TV.
  - Potenciar el prefetch concurrente del proxy local para absorber la tasa de bits de 1080p sin saturar la memoria del televisor.
- **No-Objetivos:**
  - Limitar la resolución máxima a 720p.
  - Reemplazar `video_player` / Media3 por otro motor nativo (`media_kit` o ExoPlayer custom en Kotlin).
  - Modificar el backend `web/liss-tv`.
- **Anti-Objetivos:**
  - Perder el audio en Gnula (regresión del 30 de noviembre).
  - Provocar OOM (falta de memoria) en televisores Android TV con RAM limitada por caché de segmentos 1080p sin cota en bytes.
  - Romper la reproducción o recuperación automática en `megadede`, `seriesmetro` o `sololatino`.

## Restricciones

- Plataforma: Flutter en Android TV / Google TV (`video_player` 2.9.5 / Media3 1.9.2).
- **Compilación para pruebas en TV:** Siempre compilar e instalar el APK en modo **release** (`flutter build apk --release`) para validar en la Xiaomi TV conectada por ADB.
- Conservar la suite de pruebas en `test/features/player/` y actualizar los tests correspondientes.

## Enfoques Considerados

1. **Opción A (Elegida) — Reactivar y potenciar `LocalHlsPrefetchProxy` para Gnula manteniendo 1080p:**
   - Verificar/corregir la causa raíz del audio de Gnula en el proxy (validando en vivo en la Xiaomi TV con APK release) y potenciar el prefetch concurrente (más segmentos en paralelo, pre-calentamiento al cargar variante, límite de caché por bytes y streaming progresivo en cache miss).
   - *Trade-off:* Aprovecha la arquitectura existente sin añadir dependencias nativas pesadas y ataca directamente el cuello de botella de descarga secuencial por conexión.
2. **Opción B — Opción A + colchón de pre-buffering al iniciar y tras seek:**
   - Añade espera controlada hasta tener varios segmentos en caché antes de entregar.
   - *Trade-off:* Agrega 1–3 segundos de latencia al arranque y al adelantar/retroceder.
3. **Opción C — Reemplazar `video_player` por ExoPlayer nativo custom o `media_kit`:**
   - Permite configurar un buffer nativo grande directamente sin proxy Dart.
   - *Trade-off:* Reescritura grande de la capa de reproducción y, en ExoPlayer nativo, la descarga de segmentos HLS sigue siendo secuencial (1 a la vez).

**Por qué se eligió la Opción A:** Resuelve la descarga secuencial en CDNs lentos manteniendo 1080p, con cambio acotado y red de seguridad automática (`PlaybackRecoveryPolicy.retryDirectWithoutProxy`) si el proxy falla.

## Diseño de la Solución

### 1. Diagnóstico y Garantía de Audio para Gnula en `LocalHlsPrefetchProxy`
- Validar con APK release en la Xiaomi TV (vía `adb logcat`) si el endurecimiento previo (`2fb23a3`: omisión de `#EXT-X-I-FRAME-STREAM-INF` y rutas `.ts`) ya permite audio en Gnula (SaveFiles y Vidara) o si existe otro detalle en el manifiesto/respuesta del segmento.
- Endurecer el manejo de MIME/headers en `_serveSegment`: preservar el `Content-Type` real del segmento upstream cuando sea específico (p. ej. `video/mp4`, `audio/aac`) y usar `video/mp2t` como fallback solo cuando sea genérico o ausente, evitando confundir al extractor de Media3 en streams fMP4/TS.
- Mantener la detección de pistas de audio separadas (`_hasSeparateAudioTrack`) que delega directo a ExoPlayer si el master declara `#EXT-X-MEDIA:TYPE=AUDIO` con `URI`.

### 2. Prefetch Concurrente Optimizado para 1080p (`LocalHlsPrefetchProxy`)
- **Mayor paralelismo:** Aumentar `prefetchAhead` de `2` a `4` segmentos en paralelo y `maxConnectionsPerHost` de `6` a `8` para multiplicar el rendimiento efectivo cuando el CDN limita velocidad por conexión.
- **Pre-calentamiento al cargar variante:** Invocar `_prefetchUpcoming(variantIdx, -1)` inmediatamente al cargar una variante en `_ensureVariantLoaded` (hoy solo ocurría en playlists directos, no en master playlists).
- **Caché ampliada con techo de memoria:** Aumentar `maxCachedSegments` a `20` y añadir un límite explícito en bytes (`maxCacheBytes`, p. ej. `48 MB`) para desalojar los segmentos más antiguos si el tamaño acumulado excede el presupuesto de RAM en TV.
- **Streaming progresivo en cache miss:** Cuando ExoPlayer pide un segmento que no está en caché ni en vuelo (p. ej. arranque o tras un seek), hacer streaming de los chunks directo a `request.response` conforme llegan en lugar de esperar a completar el 100% del segmento en memoria antes de enviar el primer byte.
- **Calidad alta preservada:** Mantener `preferMaxQuality: true` sin tope de 720p.

### 3. Reactivación del Proxy para Gnula (`player_controller.dart` y `player_screen.dart`)
- Actualizar `shouldUseLocalHlsProxy(...)` para que permita el proxy local también en `gnula` y streams `directSegments: true` (dejando intacto `allowPrefetchProxy: false` para el paso de recuperación automática `retryDirectWithoutProxy`).
- Pasar la nueva configuración (`prefetchAhead: 4`, `maxCachedSegments: 20`, `maxCacheBytes: 48 * 1024 * 1024`) desde `PlayerScreen._initVideo`.

## Qué Queda a Criterio del Implementador

- Ajuste fino de timeouts de lectura/conexión y política de reintentos antes de iniciar el streaming progresivo en cache miss.
- Detalle de los casos de prueba unitarios en `test/features/player/local_hls_prefetch_proxy_test.dart` y `test/features/player/player_controller_test.dart` (presupuesto en bytes, pre-warm de variante, streaming en miss, preservación de `Content-Type`, y reactivación de `shouldUseLocalHlsProxy`).
