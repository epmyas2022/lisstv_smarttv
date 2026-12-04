# Diseño: Reproducción Fluida con Prefetch Priorizado y Colchón de Buffer (Smart TV)

**Fecha:** 2026-12-02  
**Alcance:** Cambio acotado en `lib/features/player/` y `test/features/player/`, con verificación obligatoria en Android TV compilando el APK en modo `release`.

## Intención y Por Qué

En `lisstv_smarttv`, algunos videos de alta calidad (1080p / bitrate alto) se traban periódicamente mientras descargan los siguientes segmentos HLS, dependiendo del servidor donde están alojados y de fluctuaciones del ancho de banda. El usuario prefiere **mantener la máxima calidad** y acepta **esperar unos segundos extra al inicio** (o en una pausa de recarga limpia) con tal de que la reproducción sea fluida de principio a fin en cualquier proveedor.

Hoy [LocalHlsPrefetchProxy](file:///C:/Users/casti/DEsktop/apps/lisstv_smarttv/lib/features/player/data/local_hls_prefetch_proxy.dart) dispara hasta `6` descargas paralelas sin priorización (compitiendo por ancho de banda con el segmento inmediato `N+1`), usa un timeout de lectura atascada de `15s`, y [PlayerScreen](file:///C:/Users/casti/DEsktop/apps/lisstv_smarttv/lib/features/player/presentation/screens/player_screen.dart) llama a `play()` de inmediato sin acumular un colchón mínimo de segmentos.

## Objetivos, No-Objetivos y Anti-Objetivos

- **Objetivos:**
  - Eliminar los micro-cortes frecuentes (*arranca–se traba–arranca*) en videos de alta calidad en cualquier proveedor HLS, manteniendo `preferMaxQuality: true`.
  - Priorizar siempre el segmento inmediato (`N+1`) y regular la concurrencia de prefetch según la velocidad real del host.
  - Acumular un **colchón de arranque** y aplicar **histéresis de re-buffering** cuando el servidor es lento, mostrando un estado visual claro al usuario.
  - Detectar y reintentar más rápido conexiones/segmentos atascados antes de que se vacíe el buffer de ExoPlayer.
- **No-Objetivos:**
  - Bajar automáticamente la resolución o poner tope de 720p.
  - Reemplazar `video_player` / Media3 por un reproductor nativo custom en Kotlin o `media_kit`.
  - Implementar caché en disco o proxy por rangos para videos directos MP4/MKV en esta iteración.
  - Modificar el backend.
- **Anti-Objetivos:**
  - Romper el audio en Gnula (mantener intacta la salvaguarda `_hasSeparateAudioTrack` y la preservación de `Content-Type` / rutas `.ts`).
  - Superar el presupuesto seguro de RAM en Android TV (provocar OOM).
  - Dejar el reproductor bloqueado indefinidamente esperando buffer si un host es extremadamente lento (siempre debe existir un tope máximo de espera).

## Restricciones

- Plataforma: Flutter en Android TV / Google TV (`video_player` 2.9.5 / Media3).
- Validación final obligatoria en dispositivo ADB compilando APK en modo `release` (`flutter build apk --release`).
- Conservar y ampliar la suite de pruebas en `test/features/player/`.

## Enfoques Considerados

1. **Enfoque 1 (Elegido) — Evolucionar `LocalHlsPrefetchProxy` + colchón inteligente en `PlayerScreen` (100% Dart, en RAM):**
   - Cola de prefetch priorizada con concurrencia adaptativa (`1` a `3` descargas simultáneas), timeouts ágiles contra conexiones colgadas, ventana ampliada con techo seguro de RAM (`80 MB`), y colchón de arranque + histéresis de re-buffering en `PlayerScreen`.
   - *Trade-off:* Cambio acotado, sin dependencias nuevas ni riesgo de reescribir el motor de video. No cubre streams no-HLS (MP4/MKV) ni excede el presupuesto en RAM.
2. **Enfoque 2 — Igual que el Enfoque 1 pero con caché temporal en disco (200–250 MB):**
   - Permite colchones de 2–3+ minutos en 4K sin presionar la RAM, pero añade complejidad de I/O y limpieza de archivos temporales.
3. **Enfoque 3 — Reproductor nativo Media3 / ExoPlayer en Kotlin con `LoadControl` y `SimpleCache`:**
   - Control nativo total y soporte también para MP4/MKV, pero implica reescribir toda la capa de reproducción y mantener código nativo Android aparte.

**Por qué se eligió el Enfoque 1:** Ataca directamente las causas raíz observadas en el código actual (auto-congestión de 6 descargas paralelas, arranque sin colchón y timeouts lentos de 15s) manteniendo el alcance pequeño y seguro.

## Diseño de la Solución

### 1. Cola Priorizada y Concurrencia Adaptativa (`LocalHlsPrefetchProxy`)
- **Ventana y presupuesto:** Ampliar la ventana planificada a `prefetchAhead = 10` segmentos, `maxCachedSegments = 28`, `maxCacheBytes = 80 * 1024 * 1024` (80 MB), y retener los últimos `2` segmentos reproducidos (`segIdx - 2`) para que retroceder 10s no requiera redescarga.
- **Concurrencia controlada (`1` a `3`):** En lugar de lanzar todos los segmentos de la ventana en paralelo:
  - Mantener una cola ordenada por cercanía al segmento actual (`currentIdx + 1`, `currentIdx + 2`, ...).
  - Usar un límite dinámico de descargas simultáneas (`maxConcurrentPrefetches`, por defecto `3`, mínimo `1`):
    - Cuando el segmento inmediato (`currentIdx + 1`) aún no está en caché y está descargando o en miss, **no iniciar nuevas descargas de segmentos lejanos** hasta asegurar prioridad para `N+1` y `N+2`.
    - Medir el throughput real de cada segmento completado (EMA de bytes/segundo) y las duraciones `#EXTINF` del playlist: si el host responde lento por conexión pero escala con concurrencia, mantener `2–3` slots; si el ancho de banda total se degrada o aparecen errores/timeouts, reducir temporalmente a `1–2` slots para no fragmentar el ancho de banda.
- **Detección rápida de segmentos atascados:** Reducir `connectionTimeout` a `6s`, timeout de primera respuesta a `8s` y timeout por inactividad entre chunks (`readTimeout`) a `6s` (antes `15s`), permitiendo reintentar antes de que ExoPlayer agote el buffer.
- **Telemetría de buffer expuesta al reproductor:** Exponer métodos/getters ligeros en `LocalHlsPrefetchProxy`:
  - `cachedAheadSegments`: cuántos segmentos consecutivos por delante del actual están ya completos en caché.
  - `cachedAheadSeconds`: segundos estimados (sumando las duraciones `#EXTINF` parseadas) listos en caché por delante.
  - `waitForBufferCushion({int minSegments, double minSeconds, Duration maxWait})`: `Future<void>` que resuelve en cuanto se alcanza el colchón o se agota `maxWait` (o si el proxy se dispone / termina el playlist).

### 2. Colchón de Arranque e Histéresis de Re-buffering (`PlayerScreen`)
- **Pre-buffer inicial (Startup Cushion):** Tras `controller.initialize()` (y tras un `seekTo` inicial si `startSeconds > 0`), cuando el proxy local está activo, esperar mediante `waitForBufferCushion(minSegments: 3, minSeconds: 12.0, maxWait: Duration(seconds: 7))` antes de llamar `controller.play()`.
  - En hosts rápidos, esto añade `< 1s` imperceptible.
  - En hosts lentos, acumula un colchón de ~12–20s antes de arrancar.
- **Histéresis ante re-buffering en reproducción:** Si durante la reproducción (`isPlaying`) ExoPlayer entra en `isBuffering` de forma sostenida (ej. > `1.5s`) y el proxy reporta `< 1` segmento listo por delante, pausar brevemente la reproducción, mostrar el indicador de carga de buffer y esperar `waitForBufferCushion(minSegments: 2, minSeconds: 8.0, maxWait: Duration(seconds: 6))` antes de reanudar (`play()`), respetando siempre si el usuario pausó manualmente o salió.
- **Feedback visual limpio:** Mostrar un texto discreto junto al spinner cuando se está acumulando colchón (p. ej. `"Preparando reproducción fluida..."` / `"Cargando buffer..."`) para que los segundos extra se sientan intencionales.

### 3. Invariantes Preservadas
- Mantener `_hasSeparateAudioTrack` intacto (no interceptar streams con audio separado).
- Mantener `PlaybackRecoveryPolicy` (`retryDirectWithoutProxy` → `reResolveSession` → `switchToFallback`).

## Qué Queda a Criterio del Implementador

- Estructura interna exacta de la cola de prefetch y el suavizado EMA para ajustar concurrencia entre `1` y `3`.
- Cobertura de pruebas unitarias en `test/features/player/local_hls_prefetch_proxy_test.dart` (orden de prioridad `N+1` primero, límite de concurrencia, timeout de chunk atascado, cálculo de `cachedAheadSeconds` con `#EXTINF`, resolución de `waitForBufferCushion` por meta y por `maxWait`, y retención de `segIdx - 2`).
