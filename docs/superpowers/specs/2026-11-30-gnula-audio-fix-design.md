# Diseño: Corrección de Audio en Streams de Gnula en Smart TV

**Fecha:** 2026-11-30  
**Alcance:** Cambio pequeño en `lib/features/player/` y sus pruebas en `test/features/player/`.

## Intención y Por Qué

En la app de Smart TV (`lisstv_smarttv`), todos los videos del proveedor **Gnula** reproducen imagen sin audio, mientras que en la web (`liss-tv`) y en el resto de proveedores de la TV (`megadede`, `seriesmetro`, `sololatino`) el audio funciona bien.

El diagnóstico en la Xiaomi TV (`MiTV-AXFU0`, Media3/ExoPlayer 1.9.2) confirmó que:
1. Los streams de Gnula (tanto **SaveFiles** como **Vidara**) sí contienen pistas de audio AAC-LC válidas.
2. Al pasar por `LocalHlsPrefetchProxy`, ExoPlayer nunca instancia un decodificador de audio ni un `AudioTrack` en streams de Gnula; al omitir el proxy local (`allowPrefetchProxy: false`), tanto SaveFiles como Vidara levantan `c2.android.aac.decoder` + `AudioTrack` y reproducen con audio normal.
3. Gnula es el único proveedor cuyos segmentos se sirven directo desde CDN (`directSegments: true`), y cuando un manifiesto de Gnula viene cacheado desde MinIO (`?path=...`), el backend puede omitir el flag `directSegments` aunque siga siendo proveedor `gnula`.

## Objetivos, No-Objetivos y Anti-Objetivos

- **Objetivos:**
  - Restaurar la reproducción con audio en todos los títulos de **Gnula** (SaveFiles, Vidara y manifiestos cacheados en MinIO) en Google TV.
  - Mantener `LocalHlsPrefetchProxy` activo y endurecido para los demás proveedores que dependen de segmentos proxeados.
- **No-Objetivos:**
  - Cambiar de motor de reproducción (`video_player` / Media3) o modificar el backend `web/liss-tv`.
  - Eliminar `LocalHlsPrefetchProxy` de forma global.
- **Anti-Objetivos:**
  - Romper la reproducción, el ABR o la recuperación automática en `megadede`, `seriesmetro` o `sololatino`.
  - Volver a pasar por el proxy local cuando Gnula sirve manifiestos cacheados en MinIO sin el campo `directSegments`.

## Restricciones

- Plataforma: Flutter en Android TV / Google TV (`video_player` 2.9.5 / Media3 1.9.2).
- Debe preservar el paso de `effectiveHeaders` (`Referer`, etc.) cuando se reproduce directo sin `LocalHlsPrefetchProxy`.
- Debe mantener compatibilidad con toda la suite de pruebas en `test/features/player/`.

## Enfoques Considerados

1. **Opción A (Elegida) — Omitir `LocalHlsPrefetchProxy` para streams directos / Gnula + endurecer el proxy para el resto:**
   - Reproducción HLS directa en ExoPlayer cuando el stream es `directSegments: true` o proviene del proveedor `gnula`, más endurecimiento defensivo en `LocalHlsPrefetchProxy` (omitir `#EXT-X-I-FRAME-STREAM-INF` y usar extensión `.ts` en rutas de segmentos).
   - *Trade-off:* Probado en vivo en la Xiaomi TV con audio inmediato en SaveFiles y Vidara; evita overhead del proxy en CDNs directos y conserva el prefetch local en proveedores lentos. Gnula usa el buffer nativo de ExoPlayer en lugar del prefetch de 2 segmentos en Dart.
2. **Opción B — Mantener `LocalHlsPrefetchProxy` activo en Gnula y depurar el proxy:**
   - Conserva el prefetch en Dart para Gnula, pero añade complejidad y riesgo sobre CDNs directos que no lo necesitan.
3. **Opción C — Desactivar `LocalHlsPrefetchProxy` globalmente:**
   - Más simple, pero pierde el prefetch concurrente en proveedores lentos (`megadede`, `seriesmetro`, `sololatino`).

**Por qué se eligió la Opción A:** Resuelve el bug confirmado en la TV con mínimo riesgo, aprovecha la semántica de `directSegments` del backend y protege el rendimiento de los demás proveedores.

## Diseño de la Solución

### 1. Omitir `LocalHlsPrefetchProxy` para streams directos y Gnula (`PlayerScreen`)
- Extraer una función/helper testeable (p. ej. `shouldUseLocalHlsProxy(...)`) que devuelva `false` cuando:
  - `streamSource.directSegments == true`, o
  - la URL contiene `directSegments=true`, o
  - el proveedor efectivo (`activeRequest.provider ?? widget.request.provider`) es `'gnula'` (cubre manifiestos de Gnula servidos desde caché MinIO `?path=...` donde el backend no incluye `directSegments`).
- Aplicar esa evaluación al inicializar video en `PlayerScreen._initVideo` (tanto en fuente principal como en fallback/recuperación), manteniendo `effectiveHeaders` intactos para ExoPlayer.

### 2. Endurecimiento defensivo de `LocalHlsPrefetchProxy`
- En `_rewriteMasterPlaylist`, omitir etiquetas `#EXT-X-I-FRAME-STREAM-INF:` (playlists solo de keyframes sin audio para trick-play que ExoPlayer no necesita en reproducción normal y que reescritas a `/raw` sin MIME HLS pueden interferir con la detección de pistas).
- En `_rewriteMediaPlaylist` y `_handleRequest`, servir segmentos bajo una ruta con extensión `.ts` (p. ej. `/seg/<v>/<i>.ts`, manteniendo compatibilidad o actualizando pruebas) y enviar `Accept-Ranges: none` / `Content-Type: video/mp2t` de forma explícita.

## Qué Queda a Criterio del Implementador

- Ubicación exacta del helper `shouldUseLocalHlsProxy` (en `player_controller.dart` o en un archivo dedicado de `features/player/`).
- Detalle de los casos de prueba unitarios en `test/features/player/` cubriendo `directSegments: true`, proveedor `gnula` con caché MinIO, otros proveedores con proxy activo, y omisión de `#EXT-X-I-FRAME-STREAM-INF` en `LocalHlsPrefetchProxy`.
