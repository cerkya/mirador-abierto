# Mirador

Datos públicos abiertos de Colombia, para cualquier persona. **Gratis, sin anuncios, código abierto.** No pide cuenta, y todo lo que puede correr en el teléfono corre en el teléfono.

Mirador reúne en una app datos que el Estado ya publica pero que están dispersos:

- **Moverme**: paraderos zonales y estaciones troncales de TransMilenio, llegadas en vivo, horarios programados de los próximos 90 minutos, rutas entre dos paraderos, dónde van los buses de una ruta, novedades del servicio y la red de ciclorrutas de Bogotá.
- **Hoy**: calidad del aire (PM2.5 de la RMCAB), zonas WiFi gratis, pico y placa, la TRM y las tasas de interés y de usura del mes.
- **Mercado**: precios mayoristas de Corabastos y del SIPSA del DANE.
- **Revisar**: si una empresa está registrada o vigilada, medicamentos del INVIMA, sedes de salud del REPS, contratos y obras públicas de un municipio.
- Una ayuda para escribir peticiones y quejas que tú envías por el canal oficial de cada entidad.

La app descarga los catálogos (paraderos, WiFi, ciclorrutas, lugares) y busca en ellos dentro del teléfono, así que no envía dónde estás; para las llegadas en vivo solo envía el código del paradero.

<p>
  <img src="docs/capturas/mercado.png" alt="Precios de Corabastos en Mirador" width="240">
  <img src="docs/capturas/revisar-empresa.png" alt="Revisar una empresa en Mirador" width="240">
</p>

## Instalar (Android)

- **Con Obtainium**, que avisa y actualiza cada vez que sale una versión nueva: [agregar Mirador a Obtainium](https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/cerkya/mirador-abierto). Si el enlace no abre la app, en Obtainium toca «Add App» y pega `https://github.com/cerkya/mirador-abierto`.
- **A mano**: descarga `mirador-vX.Y.Z.apk` de la [última versión](https://github.com/cerkya/mirador-abierto/releases/latest) y ábrelo. Android te pedirá permiso para instalar apps de esa fuente.

Cada versión trae un archivo `.sha256` para comprobar que el APK es el publicado: `sha256sum -c mirador-vX.Y.Z.apk.sha256`.

## Estructura del repositorio

| Ruta | Qué es |
|---|---|
| `app/` | La app Flutter (Android e iOS) |
| `packages/core`, `packages/core_ui` | Paquetes Flutter compartidos: la analítica con consentimiento, el tema, los íconos y los widgets base |
| `apps/api` | API HTTP (Node, Hono, Drizzle, PostgreSQL) que sirve `/v1/*` |
| `apps/mcp` | Servidor MCP de solo lectura sobre la API pública |
| `apps/imports` | Importadores en Python de los datos abiertos (datos.gov.co, capas ArcGIS, OpenStreetMap) |
| `apps/prices` | Importadores en Python de precios de Corabastos y del SIPSA |
| `apps/otp` | Imagen de OpenTripPlanner con el GTFS de TransMilenio, para horarios, rutas y llegadas en vivo |
| `apps/relay` | Relé HTTP para dos fuentes de Bogotá que no responden desde algunos países |

## Correr el servidor

Necesitas Node 26, pnpm y Docker.

```sh
pnpm install
docker compose up -d db
cp apps/api/env.example apps/api/.env
pnpm --filter @mirador/api db:migrate
pnpm --filter @mirador/api dev
curl localhost:3000/healthz
```

La base de datos escucha en `127.0.0.1:5433`; cambia el puerto con `MIRADOR_DB_PORT` y ajusta `DATABASE_URL` en `apps/api/.env`.

Pruebas:

```sh
pnpm --filter @mirador/api test
pnpm --filter @mirador/mcp test
pnpm --filter @mirador/relay test
```

Los importadores en Python usan [uv](https://docs.astral.sh/uv/):

```sh
cd apps/imports
DATABASE_URL=postgres://mirador@localhost:5433/mirador uv run python -m imports
uv run pytest
```

## Correr la app

Necesitas Flutter estable (3.47 o más reciente).

```sh
cd app
flutter pub get
flutter run
flutter analyze
flutter test
```

La app consulta la API pública en `https://api-mirador.cerkya.com`.

### Firebase es opcional

El repositorio no trae la configuración de Firebase del proyecto oficial. Sin ella la app compila y funciona; solo queda sin reporte de fallos (Crashlytics). En Android los plugins de Gradle de Firebase se aplican solo cuando existe `app/android/app/google-services.json`.

Para usar tu propio proyecto de Firebase:

1. Crea un proyecto en la consola de Firebase y registra la app Android con el id `com.cerkya.mirador` (o cambia `applicationId`).
2. Descarga `google-services.json` a `app/android/app/`.
3. En iOS, descarga `GoogleService-Info.plist` a `app/ios/Runner/`. El proyecto de Xcode ya lo referencia, así que un build de iOS lo necesita.

Esos archivos están en `.gitignore`; no los subas.

### Builds de release

Un build de debug no necesita nada más. Un build de release necesita tu propia llave de firma: crea `app/android/key.properties` con `storeFile`, `storePassword`, `keyAlias` y `keyPassword`. Sin ese archivo, `flutter build apk --release` se detiene con un mensaje que lo explica.

La analítica (PostHog) y Crashlytics solo funcionan en builds de release y solo si la persona lo acepta en la app. La analítica además necesita `--dart-define=POSTHOG_KEY=<clave>`; un build sin esa clave no envía eventos.

### Publicar una versión

`.github/workflows/release.yml` compila el APK firmado y lo publica en Releases cuando se sube una etiqueta `vX.Y.Z` igual a la versión de `app/pubspec.yaml`. Necesita, en el entorno `release` del repositorio, la llave de firma en base64 y sus datos: `ANDROID_SIGNING_KEY_BASE64`, `ANDROID_SIGNING_STORE_PASSWORD`, `ANDROID_SIGNING_KEY_ALIAS` y `ANDROID_SIGNING_KEY_PASSWORD`.

## Fuentes de datos

Mirador muestra la fuente y la licencia de cada dato. `GET /v1/fuentes` lista los conjuntos que el servidor importa, con su licencia y su última importación; los GTFS de TransMilenio y la lista DIVIPOLA no están en esa respuesta, así que esta tabla los incluye.

| Fuente | Entidad | Licencia |
|---|---|---|
| Paraderos zonales del SITP y estaciones troncales | TRANSMILENIO S.A. | CC BY 4.0 |
| GTFS estáticos y GTFS-RT (horarios, llegadas en vivo, buses, novedades) | TRANSMILENIO S.A. | Atribución a TRANSMILENIO S.A. |
| Red Biciusuarios de Bogotá D.C. (ciclorrutas) | Instituto de Desarrollo Urbano (IDU) | CC BY 4.0 |
| Zonas WiFi de Bogotá | Secretaría General de la Alcaldía Mayor de Bogotá | CC BY 4.0 |
| Zonas WiFi de Pereira, Bucaramanga, Zipaquirá, Acacías, Itagüí, Ibagué, Puerto Gaitán, Valle del Cauca, Risaralda y Casanare | Cada alcaldía o gobernación, en datos.gov.co | CC BY-SA 4.0 |
| Zonas WiFi de Cali | Alcaldía de Santiago de Cali | Sin licencia clara |
| RUES (empresas y matrículas) | Confecámaras | CC BY-SA 4.0 |
| Entidades vigiladas, TRM y tasas de interés y de usura | Superintendencia Financiera de Colombia | CC BY-SA 4.0 |
| Entidades del sector solidario | Superintendencia de la Economía Solidaria | CC BY-SA 4.0 |
| Cooperativas inscritas | Fogacoop | CC BY-SA 4.0 |
| Entidades inscritas | Fogafín | CC BY-SA 4.0 |
| Sanciones de protección al consumidor | Superintendencia de Industria y Comercio | CC BY-SA 4.0 |
| Código Único de Medicamentos (CUM), vigentes y vencidos | INVIMA | CC BY-SA 4.0 |
| SECOP II, contratos y multas | Colombia Compra Eficiente | CC BY-SA 4.0 |
| REPS, sedes de prestadores de salud | Ministerio de Salud y Protección Social | CC BY-SA 4.0 |
| Calidad del aire (RMCAB) | Secretaría Distrital de Ambiente | Sin licencia declarada |
| Boletín diario de precios mayoristas | Corabastos | Sin licencia declarada |
| SIPSA, precios mayoristas de alimentos | DANE | Sin licencia declarada |
| DIVIPOLA, códigos de municipios (`apps/imports/src/imports/data/divipola_gdxc-w37w.csv`, `app/assets/municipios.json`) | DANE, en datos.gov.co | CC BY-SA 4.0 |
| Lugares de Bogotá y Soacha, y mapas | © colaboradores de OpenStreetMap | ODbL 1.0 |

Si reutilizas los datos, cita a la entidad y respeta su licencia.

## Fuentes oficiales y advertencia

Mirador no es una app del gobierno ni habla en nombre de ninguna entidad. Copia datos públicos y puede tener errores o retrasos. Antes de una decisión importante (un pago, un trámite, una denuncia, un viaje con hora fija), confirma en la fuente oficial: la entidad que aparece junto a cada dato.

Mirador es gratis y no tiene anuncios. Si alguien te cobra por descargar la app o por "activar" funciones, no es Mirador.

## Seguridad

Para reportar una vulnerabilidad, lee [SECURITY.md](SECURITY.md). No abras un issue público.

## Contribuir

Lee [CONTRIBUTING.md](CONTRIBUTING.md).

## Licencia

[MIT](LICENSE). Los datos conservan la licencia de su fuente (ver la tabla).

Créditos de terceros incluidos en el repositorio:

- Íconos: la fuente `CkIcons` sale de los íconos gratuitos de Hugeicons (MIT); ver `packages/core_ui/assets/fonts/CkIcons-LICENSE.txt`.
- Tipografías: Plus Jakarta Sans y Poppins (SIL Open Font License 1.1, en `packages/core_ui/assets/fonts/`) y Geist (SIL Open Font License 1.1, en `app/assets/fonts/Geist-OFL.txt`).

---

## English

Mirador is a free, ad-free, open-source app for Colombia's open public data: live TransMilenio arrivals, timetables and routes, Bogotá's bike lanes, air quality, free WiFi zones, pico y placa, wholesale food prices, company, medicine and health-provider lookups, and public contracts. It needs no account; it searches downloaded catalogs on the phone, and for live arrivals it sends only the stop code.

- Install on Android from [Releases](https://github.com/cerkya/mirador-abierto/releases/latest) or with Obtainium (add `https://github.com/cerkya/mirador-abierto`). Each release has a `.sha256` file to check the APK.
- `app/` holds the Flutter app; `packages/` its shared Flutter packages; `apps/` the server (Node API, MCP server, Python importers, OpenTripPlanner image and an HTTP relay).
- Server: `pnpm install`, `docker compose up -d db`, then `pnpm --filter @mirador/api dev`. Tests: `pnpm --filter @mirador/api test`.
- App: `cd app && flutter pub get && flutter run`. Firebase is optional: the app builds without `google-services.json`, and the Firebase Gradle plugins apply only when that file exists. A release build needs your own signing key in `app/android/key.properties`; analytics need `--dart-define=POSTHOG_KEY=<key>`.
- Every data point comes from a public source listed above with its licence. Mirador is not an official government app; check the official source before acting on the data.
- Security issues: see [SECURITY.md](SECURITY.md). Contributions: see [CONTRIBUTING.md](CONTRIBUTING.md). Licence: MIT; the icons come from Hugeicons free (MIT) and the fonts are under the SIL Open Font License.
