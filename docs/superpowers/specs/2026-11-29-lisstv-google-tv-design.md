# Liss TV — Aplicación Nativa para Smart TV (Google TV)

**Fecha:** 2026-11-29  
**Estado:** Aprobado  
**Workspace:** `C:\Users\casti\DEsktop\apps\lisstv_smarttv`  
**Referencia web:** `C:\Users\casti\Desktop\web\liss-tv`

---

## 1. Intención y Propósito

Construir la aplicación nativa de **Liss TV** para **Google TV / Android TV** que replique fielmente la identidad visual y las funcionalidades de la plataforma web (`liss-tv`), ofreciendo:

- Sensación de **plataforma de streaming premium y fluida** (60 fps, transiciones limpias, carga con *shimmer* y decodificación de video por hardware).
- **Excelente UX con el control remoto del TV (D-pad):** foco visual claro, navegación predecible sin zonas muertas, atajos rápidos y controles de reproductor pensados para sala de estar.
- **Integración real con la pantalla de inicio del TV:** publicar y mantener sincronizado **Continuar viendo** (*Watch Next*) en las sugerencias de video de Google TV, permitiendo reanudar reproducción directamente desde el launcher del televisor.
- **Arquitectura preparada para futuro multi-plataforma:** enfocada primero en Google TV, pero con las capacidades específicas del sistema operativo aisladas detrás de interfaces para habilitar Fire TV u otros ecosistemas más adelante sin reescribir la UI ni el dominio.
- **Código SOLID, limpio y modular:** separación estricta de responsabilidades y descomposición de la UI en widgets pequeños y legibles organizados en carpetas dedicadas.

---

## 2. Objetivos, No-Objetivos y Anti-Objetivos

### Objetivos
1. Paridad visual con la web de Liss TV (paleta oscura `#090a0c`, superficies `#131519`, acento rojo `#e50914`, tipografía Poppins, Hero destacado, carrusel panorámico 16:9 de *Continuar viendo*, grilla de pósteres 2:3, detalle con episodios y reproductor estilo Netflix).
2. Consumo directo del backend existente (`https://lisstv.isaacdev.site/api/v1/*` y `https://pocketbase.isaacdev.site/`) sin modificar el backend para la v1.
3. Reproducción nativa fluida de HLS (`.m3u8`) y MP4 con soporte de headers HTTP personalizados (`Referer`, `User-Agent`, etc.) y conmutación a `fallbackUrl`.
4. Sincronización bidireccional de `continueWatching` y `bookmarks` (Mi Lista) con PocketBase, 100% compatible con la web.
5. Integración nativa con **Google TV Watch Next** (`androidx.tvprovider`) y *deep linking* directo al reproductor en el minuto guardado.
6. Código limpio, testeable, cumpliendo principios SOLID y con widgets pequeños y enfocados.

### No-Objetivos (fuera de alcance en v1)
- Cambios en el servidor Next.js o nuevas colecciones en PocketBase (por ejemplo, emparejamiento por QR/código queda para una fase futura).
- Soporte activo en compilación para Tizen, webOS, Apple TV o Fire TV en v1 (solo se dejan las abstracciones listas).
- Descargas offline o Picture-in-Picture.
- Cambio de contraseña o subida de foto desde galería en Perfil (en TV no tiene sentido un selector de archivos; solo selección de avatares predefinidos de PocketBase y cierre de sesión).

### Anti-Objetivos (qué haría fracasar el proyecto aunque "funcione")
- Foco del control remoto que se pierde, queda atrapado o no muestra claramente qué elemento está seleccionado.
- Reproducción entrecortada o que ignore los headers/`Referer` que exigen los proveedores de stream.
- Pantallas monolíticas de 500+ líneas que mezclen llamadas HTTP, lógica de negocio y árbol de widgets.
- Acoplar la UI o el dominio a APIs concretas de Android/Kotlin o a respuestas crudas JSON del backend.

---

## 3. Restricciones y Contratos Existentes del Backend

### 3.1 Endpoints de Producción
- **API Liss TV:** `https://lisstv.isaacdev.site` (configurable por `--dart-define=API_BASE_URL=...` con ese valor por defecto).
- **PocketBase:** `https://pocketbase.isaacdev.site` (configurable por `--dart-define=POCKETBASE_URL=...` con ese valor por defecto).

### 3.2 Autenticación (PocketBase)
- Login directo en el TV con correo y contraseña mediante `POST /api/collections/users/auth-with-password` (SDK `pocketbase` en Dart).
- Sesión persistida localmente de forma segura (`flutter_secure_storage` o `shared_preferences`) y refrescada al iniciar la app (`authRefresh()`).
- Todas las peticiones a `/api/v1/*` envían `Authorization: Bearer <pb_token>`.
- Ante `401 UNAUTHORIZED`, la app intenta un `authRefresh` único; si falla, limpia sesión y redirige a Login.

### 3.3 Contratos REST `/api/v1/*` y Proxies Públicos
| Endpoint | Método | Parámetros / Body | Respuesta clave |
|---|---|---|---|
| `/api/v1/providers` | `GET` | — | `{ activeProvider, providers: [{ id, name, enabled, disabledReason, supportsMovies, supportsSeries }] }` |
| `/api/v1/catalog` | `GET` | `provider?`, `filter?` (`peliculas` \| `series`), `search?`, `page` (≥ 1) | `{ provider, lastPageNumber, hasMore, items: [V1MediaItem] }` |
| `/api/v1/detail` | `GET` | `link` (requerido), `provider?` | `V1MediaDetail` |
| `/api/v1/stream` | `POST` | `{ link, provider?, season?, episode?, language?, serverId?, detailContext?, params? }` | `{ url, fallbackUrl, headers, directSegments, referer }` |

**Esquemas exactos (fuente: `liss-tv/utils/api-v1.ts`):**
- `V1MediaItem`: `{ id: string?, link: string, image: string, rating: string, title: string, year: string, type: "movie" | "serie" | null, provider: string?, context: Map<string, dynamic>? }`.
- `V1MediaDetail`: `{ link, title?, image?, backgroundImage?, rating?, year?, duration?, tags: List<String>, caption?, movieUrl?, updatedAt?, type: "movie" | "serie" | null, provider?, context?, episodes: List<V1Season> }`.
- `V1Season`: `{ season: string, episodes: List<V1Episode> }`.
- `V1Episode`: `{ link: string, title: string, image: string, numberEpisode: string, caption: string, context: Map<string, dynamic>? }`.
- **Errores estándar `/api/v1/*`:** `{ error: { code: "INVALID_REQUEST" | "UNAUTHORIZED" | "NOT_FOUND" | "STREAM_UNAVAILABLE" | "UPSTREAM_ERROR", message: string } }`.

**Proxies públicos (`/api/image` y `/api/video/m3u8`):**
- Tanto `/api/image?url=...` como `/api/video/m3u8?...` son **endpoints públicos sin autenticación Bearer** (`Access-Control-Allow-Origin: *`).
- Si una URL de imagen o stream viene relativa (comienza con `/`), el cliente la resuelve prefijando `API_BASE_URL` (`https://lisstv.isaacdev.site`).
- Gracias a que `/api/image` es público, `posterArtUri` en Google TV *Watch Next* y `cached_network_image` cargan directamente la URL HTTPS resuelta sin requerir un `ContentProvider` local ni inyección de tokens.

### 3.4 Colecciones de PocketBase (`users` y `avatars`) y Reglas de Deduplicación
Para mantener 100% compatibilidad con la web:
- `users.continueWatching`: arreglo JSON **global entre todos los proveedores** (no se filtra por proveedor activo; cada ítem conserva su propio `provider`). Orden cronológico (el más reciente al final; la UI lo invierte para mostrarlo primero). **Clave de deduplicación:** `link` normalizado (removiendo `/player/?$` al final). Cada ítem sigue el contrato:
  ```json
  {
    "title": "string",
    "image": "string",
    "backgroundImage": "string?",
    "link": "string",
    "startTime": 0,
    "currentTime": 120.5,
    "duration": 3600,
    "provider": "string?",
    "context": {},
    "next": { "...": "MoviePreview opcional para series" }
  }
  ```
- `users.bookmarks`: arreglo JSON **global entre todos los proveedores** (`link`, `title`, `image`, `rating?`, `year?`, `backgroundImage?`, `duration?`, `caption?`, `tags?`, `type?`, `provider?`), con el más reciente al inicio y deduplicado por `link`.
- `avatars`: colección de avatares predefinidos (`sort: "category,name"`). Al elegir uno en Perfil, se descarga la imagen del avatar seleccionado y se actualiza el campo `avatar` de `users` mediante `multipart/form-data` (exactamente como `ProfileView.tsx` en la web).

---

## 4. Enfoques Considerados

Se evaluaron tres alternativas arquitectónicas:

1. **Enfoque 1 — Flutter + Módulos Nativos detrás de Interfaces (Elegido):**
   - Toda la UI, estado y dominio en Flutter (aprovechando el workspace existente y librerías del ecosistema).
   - Reproductor nativo basado en **Media3 / ExoPlayer** (vía `video_player` en Android, con decodificación por hardware y headers HTTP).
   - Integración con Google TV (*Watch Next* y *Deep Links*) implementada en un módulo Kotlin acotado, expuesta a Dart detrás de una interfaz abstracta `TvLauncherBridge`.
   - *Trade-off:* requiere mantener ~200 líneas de Kotlin para `androidx.tvprovider` e `Intent`s, pero ofrece fluidez nativa, ecosistemas ricos de componentes Flutter y portabilidad futura.

2. **Enfoque 2 — Nativa pura Android TV (Kotlin + Jetpack Compose for TV):**
   - Integración directa con el SDK de Google TV sin `MethodChannel`.
   - *Descartado:* obliga a descartar el proyecto Flutter y ata el 100% de la UI a Android/Google TV, impidiendo reutilizar la base en futuras plataformas.

3. **Enfoque 3 — Contenedor WebView sobre `lisstv.isaacdev.site` + Bridge nativo:**
   - Reutiliza la web tal cual.
   - *Descartado:* rendimiento inferior en TVs con poca RAM, limitaciones de HLS en WebView de Android TV y navegación D-pad inferior a una app nativa.

---

## 5. Arquitectura, SOLID y Organización de Carpetas

### 5.1 Principios de Código Obligatorios (SOLID & Clean Code)
- **Single Responsibility (SRP):** cada archivo/clase/widget cumple una única responsabilidad. Los widgets grandes se dividen en sub-widgets pequeños y nombrados (objetivo: widgets ≤ ~120 líneas, archivos enfocados).
- **Open/Closed (OCP):** nuevas plataformas de TV o nuevos orígenes de datos se añaden implementando interfaces existentes sin modificar lógica de UI ni casos de uso.
- **Liskov Substitution (LSP):** cualquier implementación de `TvLauncherBridge` (ej. `AndroidTvLauncherBridge`, `NoOpTvLauncherBridge` para plataformas sin soporte o tests) es intercambiable.
- **Interface Segregation (ISP):** contratos de repositorio pequeños por dominio (`AuthRepository`, `CatalogRepository`, `ContinueWatchingRepository`, `FavoritesRepository`, `StreamRepository`, `TvLauncherBridge`).
- **Dependency Inversion (DIP):** controladores y widgets dependen de abstracciones de dominio inyectadas mediante `flutter_riverpod`, nunca de `Dio`, `PocketBase` ni `MethodChannel` directamente.
- **Sin `dynamic` innecesario:** modelos inmutables fuertemente tipados con parseo defensivo en la capa `data` (mappers explícitos DTO → Entidad de dominio).

### 5.2 Estructura de Carpetas (`lib/`)
```text
lib/
├── main.dart                          # Bootstrap mínimo y ProviderScope
├── app/
│   ├── app.dart                       # MaterialApp.router + Theme + Shortcuts globales TV
│   ├── config/
│   │   └── app_config.dart            # URLs (API_BASE_URL, POCKETBASE_URL) y constantes
│   ├── router/
│   │   ├── app_router.dart            # GoRouter + guards de sesión + deep link handler
│   │   └── app_routes.dart            # Nombres y paths de rutas
│   └── theme/
│       ├── app_colors.dart            # Tokens exactos de la web (#090a0c, #131519, #e50914...)
│       ├── app_typography.dart        # Escala Poppins optimizada para lectura a 3m (10-foot UI)
│       └── app_theme.dart             # ThemeData oscuro
├── core/
│   ├── error/
│   │   └── app_failure.dart           # Errores tipados de dominio (Auth, Network, Stream, NotFound)
│   ├── network/
│   │   ├── api_client.dart            # Cliente Dio + interceptor Bearer + refresh 401
│   │   └── pocketbase_client.dart     # Instancia PocketBase + persistencia de AuthStore
│   ├── utils/
│   │   ├── media_formatters.dart      # Limpieza de título duplicado, año, rating, tiempo restante
│   │   └── url_resolver.dart          # Resolución de URLs relativas contra API_BASE_URL
│   └── widgets/
│       ├── focus/
│       │   ├── tv_focusable.dart      # Wrapper reutilizable: foco D-pad, escala, borde #e50914, onSelect
│       │   └── tv_focus_scope.dart    # Helpers de FocusTraversalGroup y scroll-to-focused
│       ├── feedback/
│       │   ├── app_shimmer.dart       # Skeleton loader shimmer
│       │   ├── app_error_view.dart    # Estado de error con botón reintentar enfocable
│       │   └── app_empty_view.dart    # Estado vacío
│       ├── media/
│       │   ├── poster_card.dart       # Tarjeta 2:3 (catálogo y Mi Lista)
│       │   ├── poster_card_skeleton.dart
│       │   └── rating_badge.dart      # Badge ★ reutilizable
│       └── layout/
│           ├── brand_logo.dart        # Logo LISS TV
│           ├── tv_top_navbar.dart     # Barra superior estilo web
│           ├── nav_link_item.dart     # Item individual de la barra
│           ├── provider_selector_button.dart
│           └── provider_selector_dialog.dart
├── platform/
│   └── tv_launcher/
│       ├── tv_launcher_bridge.dart           # Interfaz abstracta (Watch Next + Deep Link inicial/stream)
│       ├── watch_next_program.dart           # Modelo agnóstico de plataforma
│       ├── android_tv_launcher_bridge.dart   # Implementación MethodChannel para Google TV
│       └── noop_tv_launcher_bridge.dart      # Implementación segura para otras plataformas/tests
└── features/
    ├── auth/
    │   ├── domain/ (entities, repositories)
    │   ├── data/ (pocketbase_auth_repository.dart)
    │   └── presentation/
    │       ├── controllers/auth_controller.dart
    │       ├── screens/login_screen.dart
    │       └── widgets/ (login_backdrop.dart, login_card.dart, tv_text_field.dart)
    ├── home/
    │   ├── domain/ (entities, repositories)
    │   ├── data/ (catalog_api_repository.dart, continue_watching_repository.dart)
    │   └── presentation/
    │       ├── controllers/ (catalog_controller.dart, continue_watching_controller.dart, providers_controller.dart)
    │       ├── screens/home_screen.dart
    │       └── widgets/
    │           ├── hero/ (home_hero.dart, hero_metadata_row.dart, hero_action_buttons.dart, home_hero_skeleton.dart)
    │           ├── continue_watching/ (continue_watching_section.dart, panoramic_continue_card.dart, continue_progress_bar.dart)
    │           └── catalog/ (catalog_section_header.dart, catalog_poster_grid.dart)
    ├── search/
    │   └── presentation/
    │       ├── controllers/search_controller.dart
    │       ├── screens/search_screen.dart
    │       └── widgets/ (search_input_bar.dart, search_results_grid.dart)
    ├── detail/
    │   ├── domain/ (media_detail.dart, season.dart, episode.dart)
    │   ├── data/ (detail_api_repository.dart)
    │   └── presentation/
    │       ├── controllers/detail_controller.dart
    │       ├── screens/detail_screen.dart
    │       └── widgets/ (detail_hero_backdrop.dart, detail_meta_chips.dart, detail_action_bar.dart, season_selector.dart, episode_row_tile.dart, detail_skeleton.dart)
    ├── my_list/
    │   ├── domain/ (favorite_item.dart, favorites_repository.dart)
    │   ├── data/ (pocketbase_favorites_repository.dart)
    │   └── presentation/
    │       ├── controllers/favorites_controller.dart
    │       ├── screens/my_list_screen.dart
    │       └── widgets/ (favorite_poster_card.dart)
    ├── profile/
    │   ├── domain/ (avatar_item.dart, profile_repository.dart)
    │   ├── data/ (pocketbase_profile_repository.dart)
    │   └── presentation/
    │       ├── controllers/profile_controller.dart
    │       ├── screens/profile_screen.dart
    │       └── widgets/ (profile_header_card.dart, avatar_picker_grid.dart)
    └── player/
        ├── domain/ (stream_source.dart, playback_request.dart, stream_repository.dart)
        ├── data/ (stream_api_repository.dart)
        └── presentation/
            ├── controllers/ (player_controller.dart, playback_progress_sync.dart)
            ├── screens/player_screen.dart
            └── widgets/ (player_controls_overlay.dart, tv_progress_slider.dart, player_control_button.dart, next_episode_banner.dart, player_error_overlay.dart)
```

---

## 6. Diseño Visual y UX con Control Remoto (10-Foot UI)

### 6.1 Tokens de Diseño (fieles a `app/globals.css`)
- **Fondo principal:** `#090A0C`
- **Superficie / tarjetas:** `#131519` (`#1C1F26` en foco/hover)
- **Borde sutil:** `rgba(255, 255, 255, 0.08)`
- **Marca / acento:** `#E50914` (hover/foco intenso `#F40612`)
- **Texto:** primario `#FFFFFF`, secundario `#9CA3AF`, atenuado `#6B7280`
- **Tipografía:** `Poppins` para títulos/encabezados y `Inter`/sans limpia para metadatos y sinopsis, escalada para legibilidad a 2.5–3 metros.
- **Overscan seguro:** margen horizontal consistente (`48dp` laterales, `28dp` superior/inferior) para evitar recortes en televisores.

### 6.2 Navegación, Composición de Pantallas y Control Remoto
- **Navegación principal (decisión propuesta por el asistente):** Barra superior fija igual a la web (`LISS TV | Inicio  Películas  Series  Mi Lista | [Proveedor] [Buscar] [Perfil]`) que transiciona a fondo sólido `#090A0C` al hacer scroll.
  - **Atajo clave de UX en TV:** pulsar el botón **Back** del control remoto mientras se navega por filas inferiores del catálogo devuelve el foco directamente a la barra superior (y un segundo **Back** desde la barra superior solicita confirmación para salir de la app). Así se conserva el 100% del diseño web sin obligar al usuario a subir 10 filas con `↑`.
  - **Soporte multi-proveedor en la barra (decisión propuesta por el asistente):** el proveedor seleccionado se persiste localmente (`shared_preferences`) entre reinicios. Si el proveedor activo tiene `supportsMovies: false` o `supportsSeries: false`, la pestaña correspondiente se oculta (evitando botones deshabilitados muertos en el D-pad); si el usuario estaba en esa pestaña al cambiar de proveedor, vuelve a `Inicio`.
- **Composición de `Inicio`, `Películas` y `Series` (paridad con `app/page.tsx`):**
  - Las tres vistas comparten `HomeScreen` con su filtro (`null`, `"peliculas"`, `"series"`): muestran **Hero destacado** + **Continuar viendo** (global, si tiene ítems) + **Grilla de catálogo** con paginación infinita.
  - El **Hero** toma `items[0]` del catálogo actual y dispara en paralelo `GET /api/v1/detail?link=<items[0].link>&provider=<provider>` para enriquecer `backgroundImage`, `caption`, `tags`, `duration`, `rating`, `year` y `context` (mostrando primero los datos básicos del ítem mientras llega el detalle).
- **Feedback de foco (`TvFocusable`):**
  - Escala animada suave (`1.0` → `1.05`, 180 ms `Curves.easeOutCubic`).
  - Borde `#E50914` de `2.5dp` con halo sutil y `Scrollable.ensureVisible` centrado para que la tarjeta enfocada nunca quede cortada en los bordes.
- **Acciones secundarias en tarjetas (sin mouse/hover):**
  - En *Continuar viendo* y *Mi Lista*, pulsar `OK/Enter` ejecuta la acción principal (Reproducir / Abrir detalle).
  - Mantener presionado `OK/Enter` (*long press*) o pulsar el botón `Menu` abre un menú contextual limpio con *"Quitar de Continuar viendo"* / *"Quitar de Mi Lista"* y *"Ver detalles"*.

---

## 7. Reproductor Nativo y Sincronización de Progreso

### 7.1 Motor de Video
- `video_player` (respaldado por **AndroidX Media3 ExoPlayer** en Google TV) con aceleración por hardware.
- **Alcance de pistas y servidores (paridad con `SmartTvPlayer` web):** en v1 no se requiere selector de pistas de audio/subtítulos ni selector manual de servidor/idioma en el reproductor; `/api/v1/stream` resuelve automáticamente la mejor fuente (`url` y `fallbackUrl`) usando `detailContext` y `params`. El campo `directSegments` es metadato interno del proxy web y no requiere lógica especial en ExoPlayer.
- Inyección directa de `httpHeaders` retornados por `/api/v1/stream` (incluyendo `Referer` cuando `referer` venga separado o dentro de `headers`).
- **Fallback automático y manual:** si `url` falla al inicializar o durante la carga, el controlador cambia automáticamente a `fallbackUrl` (si existe). Además, si hay `fallbackUrl` disponible, el overlay muestra el botón *"Cambiar fuente"* igual que la web.

### 7.2 Controles D-Pad del Reproductor
- `Play/Pause` / `OK` (con overlay oculto): pausa/reanuda y muestra los controles por 4 segundos (no se auto-ocultan si está en pausa).
- `←` / `→` (con overlay oculto o con la barra de progreso enfocada): retrocede / adelanta **10 segundos** (manteniendo pulsado acelera el salto a 30s) con indicador visual en pantalla.
- Botones multimedia físicos del control (`KEYCODE_MEDIA_PLAY_PAUSE`, `MEDIA_FAST_FORWARD`, `MEDIA_REWIND`) soportados explícitamente.
- `Back`: si el overlay está visible, lo oculta; si está oculto, sincroniza progreso y sale del reproductor.
- **Siguiente episodio:** al quedar ≤ 180 segundos de un episodio con `next` definido, aparece el banner enfocable *"Siguiente episodio"* con cuenta regresiva y botón inmediato.

### 7.3 Reglas de Sincronización (paridad con `hooks/useMovie.ts`)
- **Protección contra sobreescritura:** si `startTime > 20` y `currentTime < 5`, no se guarda progreso (evita borrar el avance antes del *seek* inicial).
- **Guardado periódico:** cada 20s actualiza estado local; cada ~78s, al pausar, al salir del reproductor o al pasar la app a segundo plano (`AppLifecycleState.paused`), sincroniza con PocketBase (`users.continueWatching`) y con Google TV *Watch Next*.
- **Umbral de completado (180s antes del final):**
  - Si es película o último episodio: se elimina de `continueWatching` en PocketBase y se elimina la tarjeta de *Watch Next* en Google TV.
  - Si hay siguiente episodio (`next`): se reemplaza en `continueWatching` por el siguiente episodio (`currentTime: 0, duration: 0`) y se actualiza *Watch Next* con `WATCH_NEXT_TYPE_NEXT`.

---

## 8. Integración Nativa con Google TV (*Watch Next* y Deep Links)

### 8.1 Configuración Android TV (`AndroidManifest.xml` y Gradle)
- Declarar `android.hardware.touchscreen` con `android:required="false"` y `android.software.leanback` con `android:required="false"`.
- Agregar `android.intent.category.LEANBACK_LAUNCHER` en `MainActivity` y un `android:banner` (`320x180dp`) con el branding de Liss TV para que la app aparezca nativamente en la fila de apps de Google TV.
- Actualizar `applicationId` a un identificador propio (`site.isaacdev.lisstv.tv`, propuesta del asistente) y `minSdk` ≥ 24 (requerido por Media3 y `androidx.tvprovider`).
- Dependencia nativa en `android/app/build.gradle.kts`: `androidx.tvprovider:tvprovider`.

### 8.2 Abstracción Multi-plataforma (`TvLauncherBridge`)
```dart
abstract class TvLauncherBridge {
  Future<void> upsertWatchNext(WatchNextProgram program);
  Future<void> removeWatchNext(String internalProviderId);
  Future<void> syncWatchNextList(List<WatchNextProgram> programs);
  Future<Uri?> getInitialDeepLink();
  Stream<Uri> get deepLinkStream;
}
```
- En Android TV se provee `AndroidTvLauncherBridge` vía `MethodChannel('site.isaacdev.lisstv.tv/launcher')` + `EventChannel` para deep links en caliente (`onNewIntent`).
- En cualquier otra plataforma (o en pruebas) se inyecta `NoOpTvLauncherBridge`.

### 8.3 Mapeo a Google TV *Watch Next* (`WatchNextManager.kt`)
- Usa `TvContractCompat.WatchNextPrograms` y `PreviewProgram` / `WatchNextProgram.Builder`:
  - `internalProviderId`: el `link` normalizado del contenido (clave única para actualizar o borrar sin duplicar).
  - `type`: `TYPE_MOVIE` o `TYPE_TV_EPISODE`.
  - `watchNextType`: `WATCH_NEXT_TYPE_CONTINUE` (si `currentTime > 0`) o `WATCH_NEXT_TYPE_NEXT` (si es el siguiente episodio pendiente).
  - `title`, `description` (ej. *"42 min restantes"*), `posterArtUri` (`backgroundImage` 16:9 o `image`), `posterArtAspectRatio = ASPECT_RATIO_16_9`, `durationMillis`, `lastPlaybackPositionMillis`, `lastEngagementTimeUtcMillis`.
  - `intentUri`: `lisstv://play?link=<encoded>&provider=<encoded>&startTime=<seconds>&title=<encoded>&image=<encoded>&bg=<encoded>`.
- **Flujo de Deep Link (hidratación completa antes de reproducir):**
  1. Usuario selecciona la tarjeta de Liss TV en la fila *Seguir viendo* de Google TV.
  2. Android lanza `MainActivity` con el `Intent` `lisstv://play?...`.
  3. `MainActivity` entrega la URI al `TvLauncherBridge` (tanto en arranque en frío como en `onNewIntent`).
  4. `AppRouter` verifica sesión válida (si no hay sesión, guarda el deep link pendiente y tras iniciar sesión navega directo) y abre `PlayerScreen`.
  5. **Hidratación asíncrona en `PlayerController`:** antes de llamar a `/api/v1/stream`, busca el `link` normalizado en `users.continueWatching` de PocketBase para recuperar `context`, `provider`, `next` y el `currentTime` más reciente (por si el usuario avanzó desde la web). Si no está en `continueWatching`, consulta `GET /api/v1/detail?link=...&provider=...` para reconstruir `detailContext` y metadatos (igual que el fallback de `PlayerView.tsx` en web). Con el `PlaybackRequest` hidratado, llama a `POST /api/v1/stream` e inicia reproducción en el minuto exacto.
- **Sincronización inicial:** al iniciar la app y cargar `continueWatching` desde PocketBase, se llama a `syncWatchNextList` para que los títulos vistos en la web también aparezcan en el inicio de Google TV.

---

## 9. Decisiones del Usuario vs. Propuestas del Asistente vs. Detalles para el Constructor

### Decidido por el usuario
- Plataforma inicial: **Google TV**, diseñada con abstracciones para soportar otras plataformas en el futuro.
- Enfoque técnico: **Flutter + módulos nativos desacoplados** (para aprovechar componentes de terceros y fluidez nativa).
- Estética: **igual a la web `liss-tv`**, con sensación premium fluida y excelente UX con el control del TV.
- **Logo oficial de la app:** emblema hexagonal de borde rojo con texto `LISS TV` proporcionado por el usuario (`uploaded_media_1795977630701.png`), usado como `ic_launcher`, banner de Android TV (`tv_banner.png` 320×180 sobre fondo oscuro `#090A0C`), pantalla de splash y `BrandLogo` dentro de la app.
- Integración OS: **Continuar viendo** en las sugerencias de video del TV (*Watch Next*).
- Login v1: **Correo y contraseña directo en el TV** contra `https://pocketbase.isaacdev.site/`.
- Backend de producción: `https://lisstv.isaacdev.site`.
- Estándar de código: **SOLID y limpio**, con widgets pequeños separados en carpetas distintas.

### Propuestas del asistente (sujetas a confirmación al aprobar este documento)
- **Navegación principal:** barra superior idéntica a la web + atajo `Back` para saltar directo a la barra desde cualquier fila.
- **Stack de librerías Flutter:** `flutter_riverpod`, `go_router`, `dio`, `pocketbase`, `video_player`, `cached_network_image`, `google_fonts`, `shimmer`, `flutter_secure_storage`, `wakelock_plus` (mantener pantalla encendida durante reproducción).
- **Application ID Android:** `site.isaacdev.lisstv.tv` (reemplazando `com.example.lisstv_smarttv`).
- **Acciones secundarias en tarjetas:** *long-press* en `OK/Enter` o botón `Menu` para quitar de *Continuar viendo* / *Mi Lista*.
- **Perfil en TV:** muestra datos de usuario, selector de avatares predefinidos (colección `avatars`) y cierre de sesión; omite subida de archivos locales y cambio de contraseña en v1.

### Dejado al constructor (fase de plan e implementación)
- Diseño exacto de las clases de estado de Riverpod (`AsyncNotifier` vs `Notifier`), políticas de caché de imágenes y tiempos de debounce en búsqueda.
- Estructura exacta de pruebas unitarias/widget (repositorios mockeados, pruebas de foco D-pad, pruebas de `PlaybackProgressSync` y pruebas del mapper de `WatchNextProgram`).
- Generación de assets gráficos de launcher TV (`tv_banner.png` 320×180 y `ic_launcher` adaptados del logo de `liss-tv`).
