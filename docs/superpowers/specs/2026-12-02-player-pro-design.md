# Diseño: Reproductor Pro (Auto-play, Buffer/Hora de Fin, Seek Flotante y Drawer de Episodios)

**Fecha:** 2026-12-02  
**Alcance:** Mejoras de experiencia premium en `lib/features/player/` y `lib/core/utils/media_formatters.dart`, con pruebas unitarias/widget y verificación en Android TV con APK `release`.

## Intención y Por Qué

Elevar el reproductor de `lisstv_smarttv` al nivel de pulido de Netflix, Max y Prime Video en Smart TV:
- Maratón continuo de series con cuenta regresiva inteligente al final del capítulo.
- Información clara de reproducción (rango de buffer descargado, tiempo restante y hora estimada de finalización).
- Feedback inmediato al adelantar/retroceder sin tapar el video.
- Cambio rápido de episodio/temporada sin abandonar el reproductor.

## Objetivos, No-Objetivos y Anti-Objetivos

- **Objetivos:**
  - Mostrar rango de buffer, tiempo restante y `"Termina a las HH:MM"` en `TvProgressSlider`.
  - Mostrar un badge flotante animado (`+10s`, `-10s`, acumulado en pulsaciones rápidas) al hacer seek.
  - Agregar cuenta regresiva automática de `10s` en `NextEpisodeBanner` al entrar en los últimos `15s` (o al terminar el video), con botones *"Reproducir"* y *"Cancelar"*.
  - Agregar un panel lateral *"Episodios"* dentro del reproductor para series, cargando temporadas bajo demanda desde `DetailRepository`.
- **No-Objetivos:**
  - Selector de pistas de subtítulos/audio o cambios en el backend.
  - Previsualización de miniaturas (thumbnails/sprites) sobre la barra de progreso.
- **Anti-Objetivos:**
  - Cortar escenas finales antes de tiempo (la cuenta regresiva automática solo inicia en los últimos `15s` o al terminar).
  - Romper la navegación D-pad o atrapar el foco al abrir/cerrar el drawer de episodios o cancelar el auto-play.

## Enfoques Considerados

1. **Enfoque elegido — Widgets modulares en `lib/features/player/presentation/widgets/` + carga perezosa de temporadas en `PlayerScreen`:**
   - Reutiliza `DetailRepository` y `buildNextEpisodeChain` existentes sin cambiar la firma de `PlaybackRequest` en toda la app.
   - *Trade-off:* El primer clic en *"Episodios"* tarda un instante en cargar el detalle de la serie (con spinner en el drawer) y queda cacheado para el resto de la sesión.
2. **Enfoque descartado — Precargar todas las temporadas al entrar a `PlayerScreen`:**
   - Evita el spinner al abrir el drawer, pero agrega una llamada de red innecesaria en cada reproducción (incluso cuando el usuario no abre el drawer).

## Diseño de la Solución

### 1. Barra de Progreso Pro (`MediaFormatters` + `TvProgressSlider`)
- Agregar `MediaFormatters.formatEndsAt(double remainingSeconds, {DateTime? now})` → `'Termina a las HH:mm'` (formato 24h; cadena vacía si `remainingSeconds <= 0`).
- En `TvProgressSlider`: añadir `bufferedSeconds` (default `0.0`) y `endsAtLabel` (`String?`).
  - Dibujar la barra de buffer (`Color(0x66FFFFFF)`) detrás de la barra de progreso (`AppColors.brand`).
  - Mostrar tiempo transcurrido a la izquierda, `endsAtLabel` centrado y `-${formatTime(remaining)}` (o duración total) a la derecha.
- En `PlayerScreen`: calcular `bufferedSeconds` combinando el fin del buffer reportado por `controller.value.buffered` y `_hlsProxy?.cachedAheadSeconds` (acotado a `durationSeconds`).

### 2. Feedback Flotante de Seek (`SeekFeedbackBadge`)
- Nuevo widget `lib/features/player/presentation/widgets/seek_feedback_badge.dart`.
- Al pulsar flecha izquierda/derecha o `mediaFastForward`/`mediaRewind`, acumular el delta (`_seekFeedbackDeltaSeconds`) durante `900ms` y mostrar un pill translúcido a izquierda o derecha (`-10s`, `+20s`, `+30s`) con ícono, sin abrir la barra completa de controles si estaba oculta.

### 3. Auto-play con Cuenta Regresiva (`NextEpisodeBanner` + `PlayerScreen`)
- `NextEpisodeBanner` acepta `int? countdownSeconds` y `VoidCallback? onCancelAutoPlay`.
- Cuando faltan `<= AppConfig.completionThresholdSeconds` y hay `next`, aparece el banner en modo manual.
- Cuando faltan `<= 15s` (o el video terminó) y el usuario no canceló (`!_autoPlayCancelled`), inicia un `Timer.periodic(1s)` desde `10` hasta `0`:
  - Muestra `"Siguiente en ${countdown}s"` con indicador circular de progreso y botón *"Cancelar"*.
  - Al llegar a `0`, invoca `_playNextEpisode()`.
  - Pulsar *"Cancelar"* o `Back` detiene la cuenta regresiva y marca `_autoPlayCancelled = true` para ese episodio.

### 4. Drawer Rápido de Episodios (`PlayerEpisodesDrawer`)
- Nuevo widget `lib/features/player/presentation/widgets/player_episodes_drawer.dart`.
- Botón *"Episodios"* (`Icons.video_library_rounded`) en `PlayerControlsOverlay` visible cuando el contenido es una serie (`_activeRequest?.next != null`, `#s\d+-e\d+` en `link`, o `context?['season'] != null`).
- Al abrirse:
  - Pausa temporalmente la reproducción (si estaba reproduciendo) y atrapa el foco dentro del drawer (`FocusScope`).
  - Carga `MediaDetail` desde `detailRepositoryProvider` (cacheado por `baseLink` en la sesión).
  - Muestra selector horizontal de temporadas + lista vertical scrolleable de episodios, destacando el episodio actual.
  - Al elegir un episodio, cierra el drawer, construye `PlaybackRequest` con `buildNextEpisodeChain` y reproduce ese capítulo.
  - Al pulsar `Back` o cerrar, cierra el drawer y reanuda si estaba reproduciendo antes de abrirlo.
