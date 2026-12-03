# Módulo En Vivo (Live TV) — Diseño para Liss TV Smart TV

## 1. Intención y contexto

Agregar el módulo **En Vivo** a la app nativa de Android TV / Google TV (`lisstv_smarttv`) replicando la interfaz estilo Apple TV esmerilado y el flujo de zapping de la versión web (`C:\Users\casti\DEsktop\web\liss-tv`), conectado a los endpoints v1 ya disponibles en el backend de Liss TV.

Al finalizar la implementación y pruebas, se compilará un APK `release` y se instalará y ejecutará en el televisor conectado por ADB (`192.168.1.12:44347`).

## 2. Objetivos, no-objetivos y anti-objetivos

### Objetivos
- Integrar el catálogo y reproducción de canales en vivo con los endpoints existentes:
  - `GET /api/v1/live/channels`
  - `POST /api/v1/live/stream` (con `mode: "native"`)
- Replicar fielmente la estética y ergonomía de la web (`LiveTvWorkspace`, `LiveChannelShelf`, `LiveChannelCard`, `LiveGuideDrawer`):
  - Reproductor a pantalla completa (100% del canvas).
  - `TvTopNavbar` superior con destino **En Vivo** que aparece/desaparece junto con el HUD inferior tras inactividad (`4.5 s`).
  - Shelf inferior esmerilado con información del canal activo (`EN VIVO · Canal XX · Categoría` + nombre), barra de acciones rápidas (`Anterior`, `Siguiente`, `Favorito`, `Silenciar`, `Buscar canal`, `Guía completa`), barra horizontal de categorías (`Todos`, `Favoritos (N)` si hay, y categorías ordenadas en español) y riel horizontal de tarjetas 16:9 con placa blanca de logo.
  - Zapping ciego con `ArrowUp` / `ArrowDown` (cuando el HUD está oculto) o teclas dedicadas `ChannelUp` / `ChannelDown` / `PageUp` / `PageDown` (siempre), mostrando un toast discreto en la esquina superior izquierda durante `2.4 s`.
  - Guía completa fullscreen esmerilada con barra superior de búsqueda usando un `TextField` nativo de Android TV, con manejo seguro de foco D-Pad (sin trampas ni pérdida de foco), botón limpiar, contador y botón cerrar; muestra grilla de resultados al buscar o rieles por categoría (incluyendo `Favoritos` primero) cuando la búsqueda está vacía.
- Persistir canales favoritos localmente en el dispositivo (`SharedPreferences`), igual que `localStorage` en la web.
- Mantener la pantalla encendida (`WakelockPlus`) mientras el usuario está en **En Vivo**.

### No-objetivos
- Sincronizar favoritos de canales en vivo con PocketBase (en la web son locales).
- EPG / programación horaria (el backend solo expone lista de canales y stream).
- Botón de pantalla completa dentro del shelf (la app de Smart TV ya corre siempre en pantalla completa).
- Proxy local de prefetch HLS (los streams en vivo ya pasan por el proxy de Liss TV y no requieren prefetch VOD).
- Guardar progreso de reproducción o integrar Watch Next de Android TV para canales en vivo.

### Anti-objetivos (qué haría fallar la solución aunque compile)
- Trampas de foco o errores de `FocusNode` en el buscador de la Guía completa al abrir/cerrar el teclado nativo de Android TV o al moverse con D-Pad hacia los resultados.
- Romper el reproductor VOD existente (`PlayerScreen`) o la navegación de `TvTopNavbar` en `HomeScreen`, `MyListScreen` y `SearchScreen`.
- Dejar `VideoPlayerController` o timers vivos al salir de **En Vivo** o al cambiar rápido de canal (condiciones de carrera donde un canal anterior termina de inicializar después del nuevo).

## 3. Restricciones técnicas

- **Autenticación:** Todas las llamadas a `/api/v1/live/*` usan `ApiClient` (Bearer token de PocketBase con refresh automático ante 401).
- **Reproductor:** `video_player` (`^2.9.5`, ExoPlayer en Android). Al resolver `POST /api/v1/live/stream` con `mode: "native"`:
  - `format == "hls"` → `VideoFormat.hls`.
  - `format == "mpegts"` → `VideoFormat.other` (ExoPlayer `TsExtractor` reproduce `video/mp2t` crudo entregado por `&raw=1`).
- **Imágenes / Logos:** `logo` puede venir como ruta relativa (p. ej. `/logo-with-background.png`) o URL externa. Si es relativa se resuelve contra `AppConfig.apiBaseUrl`; si falla la carga o está vacía, se muestra el logo local `assets/images/logo.png` dentro de la placa blanca.
- **TV Overscan y D-Pad:** Respetar `AppConfig.tvOverscanHorizontal` (48) y `AppConfig.tvOverscanVertical` (28), usar `TvFocusable` y manejo explícito de `Back`/`Escape` para cerrar Guía → ocultar HUD → salir a Inicio.

## 4. Enfoques considerados

1. **Enfoque A (Elegido) — Módulo dedicado `features/live_tv` con reproductor ligero propio sobre `POST /api/v1/live/stream` (`mode: "native"`):**
   - Sigue la arquitectura de la app (`domain`, `data`, `presentation`). Aísla la lógica de canales en vivo, zapping, favoritos locales, HUD y Guía sin tocar las ~1,400 líneas de `PlayerScreen` VOD.
   - *Trade-off:* duplica un mínimo de ciclo de vida de `VideoPlayerController` (init, dispose, mute, wakelock), pero garantiza zapping rápido, cancelación limpia de requests concurrentes y cero regresiones en VOD.
2. **Enfoque B — Reutilizar `PlayerScreen` con flag `isLive`:**
   - *Descartado:* `PlayerScreen` está fuertemente acoplado a VOD (progreso PocketBase, seek, proxy prefetch, next-episode, episodios). Mezclar ambos flujos añade fragilidad y complejidad innecesaria.
3. **Enfoque C — Usar `playbackUrl` directo de `/api/v1/live/channels` sin `/api/v1/live/stream`:**
   - *Descartado:* el `playbackUrl` de catálogo usa modo navegador (remux FFmpeg en servidor) en lugar de `mode: "native"` (`&raw=1`), no garantiza formato resuelto ni renueva tokens tras expirar.

## 5. Diseño de la solución

### 5.1 Contratos de red (`features/live_tv/data/`)

- **`GET /api/v1/live/channels`** (autenticado con Bearer via `ApiClient`, sin `limit` para traer el catálogo completo igual que la web):
  - Respuesta JSON: `{ total, page, hasMore, categories: string[], channels: [{ id, number, name, group, logo, streamHint, playbackUrl }] }`.
  - `streamHint` es un string enum `"hls" | "mpegts" | "auto"` (con fallback defensivo a `"auto"` si llega otro valor); es solo informativo, ya que el formato autoritativo de reproducción lo devuelve `/api/v1/live/stream`.
- **`POST /api/v1/live/stream`** (autenticado con Bearer via `ApiClient`):
  - Body: `{ "channelId": "<id>", "mode": "native" }`.
  - Respuesta JSON: `{ channelId, number, name, group, logo, format: "hls" | "mpegts", mimeType, url, relativeUrl, expiresAt }`.
  - La `url` devuelta (`/api/live/stream?t=<token_firmado>&kind=entry&raw=1`) es **auto-autenticada por el token firmado `t`** (TTL 6 horas), por lo que `VideoPlayerController.networkUrl` no requiere header `Authorization`.
  - Si `url` viene relativa (fallback cuando `APP_URL` no está definido), se resuelve contra `AppConfig.apiBaseUrl`.
  - *Decisión técnica:* Renovación reactiva — si ExoPlayer reporta error durante reproducción (por expiración tras 6h o corte temporal), se reintenta una vez en silencio re-resolviendo `POST /api/v1/live/stream`; si vuelve a fallar, se muestra `LivePlayerStatusOverlay`.

### 5.2 Estructura del módulo (`lib/features/live_tv/`)

- `domain/entities/live_channel.dart` (`LiveChannel`, `LiveCatalog`, `LiveStreamHint`)
- `domain/entities/live_stream_source.dart` (`LiveStreamSource`, `LiveStreamFormat`)
- `domain/repositories/live_tv_repository.dart`
- `data/live_tv_api_repository.dart` (implementación sobre `ApiClient`)
- `data/live_favorites_storage.dart` (`SharedPreferences`, clave `lisstv_live_favorites`)
- `presentation/controllers/live_tv_controller.dart` (Riverpod: carga de catálogo, categoría seleccionada, canal activo, zapping circular sobre la lista filtrada, búsqueda, favoritos)
- `presentation/screens/live_tv_screen.dart` (workspace completo: reproductor + manejo de ciclo de vida + detección de tecla remota + auto-ocultado de HUD + `TvTopNavbar` + `LiveChannelShelf` + toast + `LiveGuideOverlay`)
- `presentation/widgets/live_channel_card.dart` (tarjeta 16:9 superellipse con número `01`, corazón de favorito, punto rojo pulsante en canal activo, placa blanca centrada para logo y tipografía debajo)
- `presentation/widgets/live_channel_shelf.dart` (shelf inferior esmerilado: badge `EN VIVO · Canal XX · Grupo`, título del canal, botones esmerilados, pills de categorías, riel horizontal de tarjetas con auto-scroll al canal activo)
- `presentation/widgets/live_guide_overlay.dart` (guía fullscreen con barra superior fija de búsqueda + grilla de resultados o rieles por categoría)
- `presentation/widgets/live_zap_toast.dart` (píldora flotante superior izquierda al zapear con HUD oculto)
- `presentation/widgets/live_player_status_overlay.dart` (loader de sintonización / pantalla de error con botones `Reintentar` y `Siguiente canal`)

### 5.3 Integración en navegación existente

- `AppRoutes.liveTv = '/en-vivo'` en `lib/app/router/app_routes.dart`.
- `TvNavDestination.liveTv` y enlace `En Vivo` (entre `Series` y `Mi Lista`, igual que en la web) en `lib/core/widgets/layout/tv_top_navbar.dart`.
- Conectar `onOpenLiveTv` en `app_router.dart`, `HomeScreen`, `MyListScreen` y `SearchScreen`, y la nueva ruta `/en-vivo` en `app_router.dart`.
- *Decisión técnica:* Mantener `TvTopNavbar` sin ocultar `ProviderSelectorButton` (igual que el `Navbar` web en `/en-vivo`) para no introducir variaciones innecesarias en el navbar compartido. Al abrir `Profile` (`context.push(AppRoutes.profile)`) o enviar la app a segundo plano (`AppLifecycleState.paused`/`inactive`), pausar el `VideoPlayerController` en vivo y reanudarlo al volver.

### 5.3.1 Selección inicial y relación entre categorías y zapping

- *Decisión técnica:* Al entrar a `/en-vivo` con catálogo cargado, se sintoniza automáticamente el primer canal (`channels.first`), igual que en la web (`LiveTvWorkspace.tsx`).
- Seleccionar una pill de categoría (`Todos`, `Favoritos (N)` o un grupo) **solo filtra el riel del shelf** sin interrumpir el canal que está reproduciendo (comportamiento exacto de la web).
- Al zapear (`Anterior`/`Siguiente`, `ChannelUp`/`ChannelDown` o `ArrowUp`/`ArrowDown` con HUD oculto), el pool es `filteredChannels` si no está vacío, o todos los canales si el filtro quedó vacío (p. ej. al quitar el último favorito). Si el canal activo no pertenece al pool actual, se toma índice base `0` y se aplica `((baseIdx + offset) % pool.length)` de forma circular.

### 5.4 Manejo de foco D-Pad y buscador nativo en la Guía

- **Workspace principal (`LiveTvScreen`):**
  - Con HUD oculto y Guía cerrada: `ArrowUp`/`ArrowDown` zapean silenciosamente (-1/+1) mostrando `LiveZapToast`; `Select`/`Enter`/`ArrowLeft`/`ArrowRight` revelan el HUD y enfocan el shelf; `Back` sale a Inicio.
  - Con HUD visible: `TvTopNavbar` arriba (`ArrowDown` baja al shelf), acciones rápidas → pills de categoría → tarjetas del shelf. `ChannelUp`/`ChannelDown`/`PageUp`/`PageDown` siempre zapean. `Back` oculta el HUD (si está reproduciendo sin error) o sale a Inicio si ya está oculto.
  - El temporizador de auto-ocultado (`4.5 s`) se reinicia ante cualquier tecla D-Pad y se pausa si el video está cargando, con error o con la Guía abierta.
- **Guía completa (`LiveGuideOverlay`):**
  - Usa un `FocusScope` dedicado (`autofocus: true`) para aislar el foco mientras está abierta y restaurar el foco al shelf al cerrarla.
  - El buscador usa un wrapper focusable de D-Pad alrededor del `TextField` nativo (patrón seguro en Flutter Android TV):
    - Navegar con D-Pad enfoca el contenedor de búsqueda sin disparar el teclado automáticamente al pasar por encima.
    - Pulsar `Select`/`Enter` sobre el buscador entra en modo edición (`_editingSearch = true`), solicita foco al `FocusNode` del `TextField` y abre el teclado nativo de Android TV.
    - Al confirmar (`onSubmitted`), presionar `Back`/`Escape`, o bajar con `ArrowDown` cuando el teclado se cierra, sale de modo edición (`unfocus()`), mantiene el texto escrito y devuelve el foco al contenedor o directamente al primer resultado/tarjeta de la guía.
    - Un botón `Limpiar` (si hay query) y el botón `Cerrar` quedan en la misma fila superior, navegables con `ArrowRight`/`ArrowLeft`.
    - Al seleccionar cualquier canal en la Guía, sintoniza ese canal y cierra la Guía limpiamente.

### 5.5 Concurrencia y recuperación del reproductor en vivo

- Cada intento de sintonizar un canal incrementa un contador `_playbackGeneration`. Si el usuario zapea rápido antes de que termine `POST /api/v1/live/stream` o `VideoPlayerController.initialize()`, las respuestas de generaciones anteriores se descartan y sus controllers se desechan inmediatamente.
- Si `initialize()` o el stream fallan, se muestra `LivePlayerStatusOverlay` con el mensaje de error y botones focusables `Reintentar` (re-resuelve `/api/v1/live/stream`) y `Siguiente canal`.

## 6. Decisiones dejadas al implementador

- Detalles exactos de `BackdropFilter` / opacidad para mantener 60 fps fluidos en dispositivos Android TV de gama media (usar `BackdropFilter` ligero o superficies translúcidas consistentes con `AppColors`).
- Estructura exacta de pruebas unitarias y de widgets (mínimo: repositorio API, favoritos locales, controlador de zapping/filtros y navegación de `TvTopNavbar` + `LiveGuideOverlay`).
- Comandos exactos de verificación (`flutter analyze`, `flutter test`, `flutter build apk --release`, `adb -s 192.168.1.12:44347 install -r ...` y `adb shell monkey`/`am start`).
