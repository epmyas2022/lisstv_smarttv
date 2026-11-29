# Liss TV — Smart TV (Google TV / Android TV)

Aplicación nativa de Smart TV para **Liss TV**, desarrollada en Flutter con foco total en fluidez a 60fps en hardware de TV, navegación 100% con control remoto (D-pad), reproducción HLS optimizada con precarga paralela de segmentos e integración nativa con la pantalla principal de Android TV / Google TV (*Watch Next* y *Preview Channels*).

---

## Características principales

- **Diseño cinematográfico adaptado a TV (10-foot UI):**
  - Paleta oscura fiel a [lisstv.isaacdev.site](https://lisstv.isaacdev.site) (`#090A0C`, `#131519`, acento `#E50914`), tipografía **Outfit** + **DM Sans** y márgenes seguros de *overscan*.
  - Hero destacado con enriquecimiento de metadatos, carrusel horizontal **Continuar viendo** con barra de progreso y catálogo paginado en grid de 6 columnas.
- **Navegación D-pad y entrada de texto diseñada para TV:**
  - **Teclado en pantalla integrado (`TvOnscreenKeyboard`)** estilo Netflix / YouTube TV para **Búsqueda** (panel dividido con resultados en vivo) y **Login** (QWERTY, mayúsculas, símbolos y atajos `@` / `.com`), sin modales ni teclado del sistema tapando campos.
  - **Dictado por voz nativo** en Búsqueda mediante `RecognizerIntent.ACTION_RECOGNIZE_SPEECH` (compatible con el micrófono del control remoto sin permisos adicionales).
- **Reproductor HLS de alto rendimiento:**
  - `LocalHlsPrefetchProxy`: proxy HTTP local en `127.0.0.1` delante de ExoPlayer que **descarga 3 segmentos en paralelo** por adelantado con caché LRU en memoria (máx. 10 segmentos) y selecciona automáticamente la variante de **calidad máxima** (`RESOLUTION` / `BANDWIDTH`) en manifiestos `.m3u8` maestros.
  - Controles TV con auto-ocultado rápido (2.8s), atajos multimedia, barra de progreso con *seek* rápido, cambio a fuente alternativa (*fallback*), guardado de progreso en segundo plano sin bloqueos al salir y banner **Siguiente episodio** con foco automático.
- **Integración nativa con el launcher de Android TV / Google TV:**
  - Sincronización automática de **Continuar viendo** con **Watch Next** (*Reproducir a continuación*) y con el canal propio **`Liss TV • Continuar viendo`** (`PreviewChannel`).
  - *Deep links* `lisstv://play?...` con `android:launchMode="singleTask"` para reanudar reproducción directamente desde la pantalla principal del televisor.
- **Sincronización con cuenta y multiselección de proveedores:**
  - Inicio de sesión contra PocketBase (`users`), gestión de **Mi Lista** (`bookmarks`), progreso en **Continuar viendo** (`continueWatching`), cambio de proveedor activo (`/api/v1/providers`) y selector de avatar en **Perfil**.

---

## Arquitectura

Arquitectura modular por *features* siguiendo principios SOLID, con separación entre `domain/`, `data/` y `presentation/`:

```text
lib/
├── main.dart                         # Punto de entrada y límites de caché de imágenes para TV
├── app/
│   ├── app.dart                      # LissTvApp, NavigationMode.directional y deep links
│   ├── config/app_config.dart        # Endpoints de API, PocketBase y constantes TV
│   ├── router/                       # GoRouter persistente con guards de sesión y deep links
│   └── theme/                        # AppColors, AppTypography (Outfit + DM Sans), AppTheme
├── core/
│   ├── error/                        # AppFailure tipados
│   ├── network/                      # ApiClient (Dio + refresh 401), PocketBaseClient, TokenStorage
│   ├── utils/                        # UrlResolver, MediaFormatters
│   └── widgets/                      # TvFocusable, TvOnscreenKeyboard, TvTopNavbar, PosterCard
├── platform/
│   └── tv_launcher/                  # Interfaz TvLauncherBridge + implementación Android TV / NoOp
└── features/
    ├── auth/                         # Login con teclado TV integrado y persistencia de sesión
    ├── home/                         # Hero, Continuar viendo, catálogo paginado y proveedores
    ├── search/                       # Búsqueda dividida (teclado + voz + grid en vivo)
    ├── detail/                       # Detalle cinematográfico, temporadas y episodios
    ├── my_list/                      # Favoritos sincronizados con PocketBase
    ├── profile/                      # Información de cuenta y selector de avatares
    └── player/                       # PlayerScreen, LocalHlsPrefetchProxy y PlaybackProgressSync

android/app/src/main/kotlin/site/isaacdev/lisstv/tv/
├── MainActivity.kt                   # MethodChannel/EventChannel, deep links y dictado por voz
├── WatchNextManager.kt               # Publicación en Watch Next y PreviewChannel de Android TV
└── TvTextInputDialog.kt              # Utilidad nativa opcional de entrada de texto
```

### Stack principal
- **Flutter** (`material_ui`, Dart SDK `^3.14`)
- **Estado y DI:** `flutter_riverpod`
- **Navegación:** `go_router`
- **Red y Backend:** `dio`, `pocketbase`, `flutter_secure_storage`, `shared_preferences`
- **Multimedia e Imágenes:** `video_player` (ExoPlayer), `wakelock_plus`, `cached_network_image`, `google_fonts`
- **Nativo Android TV (Kotlin):** `androidx.tvprovider` (`WatchNextPrograms`, `Channels`, `PreviewPrograms`)

---

## Endpoints utilizados

- **API Liss TV:** `https://lisstv.isaacdev.site`
  - `/api/v1/providers`, `/api/v1/catalog`, `/api/v1/detail`, `/api/v1/stream`
  - Proxies públicos `/api/image` y `/api/video/m3u8`
- **PocketBase:** `https://pocketbase.isaacdev.site`
  - Colecciones `users` (`continueWatching`, `bookmarks`, `avatar`) y `avatars`

---

## Requisitos y comandos

### 1. Instalar dependencias
```bash
flutter pub get
```

### 2. Análisis estático y pruebas
```bash
flutter analyze
flutter test
```

### 3. Compilar APK release (recomendado para Smart TV)
> En dispositivos Android TV con CPU/RAM limitadas, se recomienda probar siempre en modo `--release` (el modo debug con JIT puede provocar lentitud o ANR al iniciar).

```bash
flutter build apk --release
```
El binario se genera en `build/app/outputs/flutter-apk/app-release.apk`.

### 4. Instalar en Android TV / Google TV por ADB
```bash
adb connect <IP_DEL_TV>:<PUERTO>
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n site.isaacdev.lisstv.tv/.MainActivity
```

---

## Notas de plataforma (Google TV vs Android TV)

- **Watch Next y Canal en pantalla principal:** La app declara `READ_EPG_DATA` y `WRITE_EPG_DATA` y publica automáticamente en `WatchNextPrograms` y en el canal `Liss TV • Continuar viendo`.
  - En **Android TV** estándar y launchers compatibles (como **Projectivy Launcher**), la fila aparece directamente en la pantalla de inicio y abre el reproductor mediante `lisstv://play?...`.
  - En el launcher de fábrica de **Google TV** (`launcherx`), Google restringe la fila principal *"Seguir viendo"* a apps registradas en su programa *Media Actions Partner*.
- **Optimización para TV de bajos recursos:** Todas las imágenes remotas usan `memCacheWidth` acorde al tamaño del card (`280px` pósters, `480px` continuar viendo, `1280px` hero), `RepaintBoundary` en elementos enfocables y un límite global de caché de imágenes de `60 MB` (`120` entradas).
