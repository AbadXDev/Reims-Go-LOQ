# Arquitectura del sistema (Architecture)

> Pila tecnológica: **Go + Wails (React / TypeScript)**, para Windows x86-64; la interfaz de escritorio y la línea de comandos comparten el mismo núcleo Go.

---

## 1. Principios de diseño

1. **Listo para usar sin compilar**: el usuario solo necesita un único `reims-go.exe`; la propia aplicación se encarga de la comprobación del anfitrión, la descarga del runtime portable, la obtención del paquete de instalación sin conexión y la gestión de máquinas virtuales.
2. **Envolver, no reescribir el motor**: se invoca mediante subprocesos controlados el `reims-ctl`, `reims-util` y `qemu-img` upstream, sin escribir a mano una lógica de montaje de parámetros de arranque de QEMU propensa a quedar obsoleta con la evolución upstream.
3. **GUI y CLI en un mismo archivo y con la misma fuente**: toda la lógica de negocio reside en `internal/`. Sin argumentos se inicia la ventana de escritorio de Wails; con subcomando (`reims-go <subcommand>`) se entra en modo de línea de comandos, para terminales, scripts y herramientas de automatización.
4. **Aislamiento del directorio de datos**: el runtime, la caché de descargas, los discos de las máquinas virtuales, las instantáneas y los archivos temporales residen todos bajo el `<DataRoot>` elegido por el usuario, sin contaminar la unidad del sistema.
5. **Multilingüismo isomorfo y ampliación con paquetes de idioma**: la única fuente de verdad, las tablas JSON por dominios (`locales/`), genera en tiempo de compilación diccionarios con seguridad de tipos para Go y TypeScript a la vez; el frontend y el backend comparten una sintaxis ligera de mensajes ICU y una cadena de respaldo regional de varios saltos; el programa principal integra `zh-CN`, `en-US` y `es-ES` (por defecto `auto` sigue al sistema y admite cambio en caliente), y los demás idiomas se amplían bajo demanda mediante plugins declarativos de paquetes de idioma L1 que cubren la interfaz de escritorio, la superposición nativa Win32, la bandeja del sistema y la línea de comandos.
6. **Amigable con el desarrollo multiplataforma**: todas las API nativas de Windows (WHPX, registro, topología del procesador, afinidad de procesos, proxy del sistema, bandeja) están estrictamente aisladas en `*_windows.go`, con implementaciones ficticias en `*_other.go`, para garantizar que también en entornos que no son Windows se pueda ejecutar `go build` y `go test ./...`.

---

## 2. Capas generales

```mermaid
flowchart TB
    subgraph UI["Capa de interacción"]
        GUI["Interfaz de escritorio Wails\n(frontend/src, React + Vite)"]
        CLI["Modo de línea de comandos\n(internal/cli, mismo exe que la GUI)"]
    end

    subgraph Core["Capa de servicios centrales en Go (internal/)"]
        Orchestration["app/ & vmstart/\nOrquestación, tareas, supervisión, preparación de arranque"]
        Host["host/ & netproxy/\nWHPX/memoria/GPU/revisión de núcleos híbridos, proxy"]
        Assets["runtime/ & installer/\nGestión del runtime portable y de instaladores sin conexión"]
        Engine["driver/reims/ & opencore/\nEnvoltura de reims-ctl/qemu-img y preajustes de arranque"]
        Bridge["qmp/ guesttools/ thumb/ tray/\nEntrada/captura/reinicio en frío, portapapeles/WebDAV, bandeja"]
    end

    subgraph External["Runtime en subproceso independiente (<DataRoot>/runtimes/)"]
        ReimsCtl["reims-ctl.exe + reims-util.exe"]
        QEMU["qemu-system-x86_64.exe + qemu-img.exe"]
    end

    GUI --> Orchestration
    CLI --> Orchestration & Host & Assets & Engine
    Orchestration --> Host & Assets & Engine & Bridge
    Assets --> ReimsCtl
    Engine --> ReimsCtl & QEMU
    Bridge --> QEMU
    ReimsCtl --> QEMU
```

---

## 3. Responsabilidades de módulos y directorios

| Ruta | Responsabilidad |
| :--- | :--- |
| `main.go`, `console_*.go` | Entrada unificada: sin argumentos inicia la GUI de Wails, con subcomando entra en `internal/cli`; gestiona la toma del identificador de la consola padre en el subsistema GUI |
| `internal/app` | Enlaces de Wails y orquestación de escritorio (arranque y parada, instalación, instantáneas, derivación CoW, ampliación/recuperación de disco, SSH, paquete de diagnóstico anonimizado, estado de tareas, supervisión en ejecución) |
| `internal/vmstart` | Preparación previa al arranque compartida por GUI y CLI: comprobación previa de memoria confirmada, disco auxiliar sin conexión, arranque en modo de recuperación, repetición del idioma de la máquina virtual, tratamiento de compatibilidad WHPX, vinculación de núcleos de CPU tras el arranque |
| `internal/cli` | Implementación de subcomandos de línea de comandos, análisis de parámetros de instancia única y traspaso de `vm start` al proceso de la interfaz |
| `internal/host` | Comprobación del anfitrión y ajuste de hardware: detección de WHPX y activación con UAC, comprobación previa de memoria confirmada, escaneo de ICD de Vulkan, topología híbrida de tres niveles y vinculación de núcleos en tiempo real, recomendación HiDPI de pantallas, sondeo de audio y bus de disco, traer la ventana al frente, gancho de texto IME |
| `internal/runtime` | Obtención del runtime portable (GitHub Releases), descompresión atómica, cambio entre varias versiones y construcción de las variables de entorno de los subprocesos |
| `internal/fetch` | Descarga de adjuntos de releases: reanudación con HTTP `Range` y verificación obligatoria según el `SHA256SUMS.txt` de la página de la release, compartido por la instalación del runtime y la actualización dentro de la aplicación |
| `internal/selfupdate` | Actualización dentro de la aplicación: sustituye el programa en ejecución por el nuevo `reims-go.exe` ya verificado, lo vuelve a lanzar y limpia los restos |
| `internal/installer` | Envuelve `reims-util --json` para implementar la consulta del paquete de instalación sin conexión de macOS, la descarga directa desde el anfitrión, la reanudación tras interrupción, la protección con bloqueo de exclusión mutua y la limpieza de caché |
| `internal/driver/reims` | Envoltura de subprocesos controlados de `reims-ctl` y `qemu-img`, análisis de salida, operaciones de instantánea/derivación/importación, anonimización de registros y configuración |
| `internal/qmp` | Cliente QMP: escritura con teclado, captura de pantalla y supervisión del reinicio en frío de Win10 |
| `internal/guesttools` | Servicio HTTP/WebDAV local con autenticación por loopback: portapapeles bidireccional de texto e imágenes, carpetas compartidas, uso compartido de solo lectura de letras de unidad de Windows, interruptor de mantener despierto y generación del disco auxiliar `REIMSTOOLS` |
| `internal/opencore` | Reescribe el `prev-lang:kbd` de la imagen de OpenCore para preestablecer el idioma de macOS fuera del sistema |
| `internal/netproxy` | Transporte HTTP unificado: prioriza el proxy de las variables de entorno y recurre a leer la configuración de proxy del sistema de Windows |
| `locales/`, `cmd/i18ngen` | Tablas JSON por dominios como única fuente de verdad (con el contexto para traductores `$comment` y el vocabulario oficial multilingüe de macOS de Apple) y generador de código de diccionarios de frontend y backend en tiempo de compilación |
| `internal/config`, `internal/i18n` | Persistencia de la configuración de la aplicación (`reims-go.json`), motor ligero de formato ICU, cadena de respaldo de idiomas de varios saltos y errores estructurados con códigos de diagnóstico estables (`CodedError`) |
| `internal/thumb`, `internal/tray`, `internal/version` | Vista previa con escalado por filas de capturas 4K, residencia en la bandeja del sistema de Windows, información de versión y comprobación de versiones nuevas |
| `frontend/src` | Interfaz de escritorio: `components/` (páginas y diálogos), `ui/` (envolturas de piezas base de Radix), `lib/` (formato, registros y tareas), `styles/` (tokens de diseño) |
| `scripts/` | Empaquetado del runtime portable, recorte de binarios y separación de símbolos, archivo de fuentes MSYS2, scripts de admisión y prueba de humo de `alpha`, y scripts de gestión y comprobación de higiene del directorio de depuración local `scripts/debug/` |

---

## 4. Mecanismos clave y límites de seguridad

### 4.1 Orquestación de arranque y traspaso de instancia única
- `internal/vmstart` aloja los pasos de arranque compartidos por GUI y CLI; las capacidades que solo un proceso residente puede mantener (puente de Guest Tools, supervisión del reinicio en frío de Win10) las alberga el proceso de la interfaz.
- Cuando la CLI ejecuta `vm start`, por defecto el arranque lo realiza el proceso de escritorio: si la interfaz ya está en ejecución, se envía un mensaje mediante el bloqueo de instancia única de Wails (`WM_COPYDATA`) para traerla al frente sin cuadros de diálogo; si no está en ejecución, se inicia con `--background` un proceso de interfaz en segundo plano oculto en la bandeja, y el resultado se devuelve mediante `<DataRoot>\tmp\cli-start-*.json` con código de salida.
- Solo cuando la CLI indica explícitamente `--data-root` arranca directamente el proceso de comandos, y en ese caso no se incluye el puente de Guest Tools ni la supervisión del reinicio en frío de Win10.
- `reims-go.exe` se compila como programa del subsistema GUI de Windows; en modo de línea de comandos conserva los identificadores de canalización/archivo del invocante y, si faltan, se adjunta a la consola padre mediante `AttachConsole`; en PowerShell/cmd interactivos, añadir `| Out-Host` permite esperar a que el comando termine.

### 4.2 Dos canales QMP aislados
- **Canal de control de conexión corta**: el `reims-ctl` upstream crea para cada VM un socket Winsock `AF_UNIX` `qmp.sock`. Como un único `-qmp` de QEMU solo atiende a un cliente a la vez, la escritura (`qmp.TypeIntoVM`) y la captura de pantalla (`qmp.Screendump`) reutilizan en serie la conexión corta por VM, y durante la escritura se pausa la captura.
- **Canal de supervisión del reinicio en frío de Win10**: Windows 10 19045 carece de `WHvResetPartition`, y un reinicio en caliente de la máquina virtual provoca una salida anómala de WHPX. En anfitriones Win10, al arrancar se añade `-no-reboot` y se abre otro canal QMP `AF_UNIX` independiente que escucha el evento de salida por reinicio y, tras una salida limpia, vuelve a lanzar la máquina automáticamente. Se usa `AF_UNIX` en lugar de TCP para evitar que la máquina virtual acceda a la interfaz de supervisión del anfitrión a través de `10.0.2.2` de SLIRP.

### 4.3 Guest Tools y límite de seguridad anfitrión–máquina virtual
- El servicio de Guest Tools solo escucha en `127.0.0.1` y a cada máquina virtual se le asigna un Token aleatorio independiente de 256 bits (autenticación Bearer / Basic).
- La carpeta compartida WebDAV (`/dav/<vm>/`) valida estrictamente las rutas contra el recorrido de directorios; el uso compartido de solo lectura de letras de unidad de Windows (`/dav/<vm>/drives/<letra>/`) está todo desactivado por defecto, y el servidor limita a la vez los métodos de escritura HTTP y las marcas de apertura de solo lectura, valida el GUID de volumen persistente contra la deriva de letras de unidad, limita `PROPFIND Depth` y comprueba que el destino resuelto de Junction/enlaces simbólicos siga dentro de la letra de unidad autorizada.

### 4.4 Comprobación del anfitrión y ajuste de hardware
- **Detección de WHPX sin elevación**: se determina el estado mediante `WinHvPlatform.dll` (`WHvGetCapability`) y la consulta de características del sistema; solo cuando falta y el usuario lo confirma se dispara la activación con UAC mediante `ShellExecuteW(..., "runas", ...)`.
- **Comprobación previa de memoria confirmada**: se comprueba la memoria confirmada disponible (`AvailPageFile`) mediante `GlobalMemoryStatusEx`, porque QEMU en Windows confirma de una vez todo el bloque de memoria de la máquina virtual; al crear la máquina se recomienda un nivel seguro y antes de arrancar se intercepta por adelantado si el margen es insuficiente.
- **GPU y núcleos híbridos**: se escanean los ICD de Vulkan del registro y se filtran los adaptadores de pantalla virtuales; se analiza `GetLogicalProcessorInformationEx` para identificar los tres niveles de núcleos híbridos P / E / LP-E, con compatibilidad para ajustar la afinidad de procesos por VM en tiempo real y evitar tirones por sobreventa.

### 4.5 Actualización dentro de la aplicación
- La interfaz comprueba una vez si hay versión nueva al arrancar y después cada 6 horas (caché del backend de 10 minutos); solo mira las versiones formales `vX.Y.Z` e ignora borradores y versiones preliminares. Cuando hay una versión nueva, en la parte superior de la barra lateral se muestra una tarjeta cápsula de actualización, y la página «Acerca de» ofrece la misma operación.
- La descarga se realiza como tarea `app-update`, queda en `<DataRoot>\downloads\app\` y admite reanudación tras cancelarla. Si la página de la release no tiene `SHA256SUMS.txt`, o el archivo no coincide con lo registrado en él, se rechaza la instalación; antes de instalar se verifica de nuevo para evitar alteraciones posteriores a la descarga.
- La instalación no depende de un programa de actualización independiente: Windows no permite sobrescribir un exe en ejecución, pero sí permite renombrarlo, así que el programa en ejecución se renombra a `<exe>.old`, el archivo nuevo se coloca en la ruta original (si falla, se revierte) y se lanza el programa nuevo con `--wait-pid=<PID del proceso anterior>` antes de salir. El proceso nuevo espera primero a que el antiguo salga para ocupar el bloqueo de instancia única y, al arrancar, limpia `.old` y los archivos descargados. Si el nombre del archivo del programa sigue siendo el nombre con versión de la release (`reims-go-vX.Y.Z-windows-amd64.exe`), tras la actualización pasa a ser el nombre de la versión nueva; otros nombres (como `reims-go.exe`) se mantienen sin cambios y los accesos directos que apuntan a él siguen siendo válidos.
- Las máquinas virtuales son procesos independientes y siguen en ejecución durante la actualización; el puente de Guest Tools y el puente de método de entrada se recuperan automáticamente al arrancar la interfaz nueva. La supervisión del reinicio en frío de Win10 no se reconecta a las máquinas virtuales ya en ejecución; esas máquinas virtuales deberán iniciarse manualmente tras el próximo reinicio de la máquina virtual, y el cuadro de confirmación lo advertirá.
- Las compilaciones de desarrollo (`wails dev`, etiqueta `dev`) y las plataformas que no son Windows no admiten la actualización dentro de la aplicación; cuando el directorio del programa no es escribible (p. ej., `Program Files` sin elevación) se indica pasar a la actualización manual.

### 4.6 Recuperación de recursos y límites de memoria
- El estado asignado por ciclo de vida de VM (bloqueo de miniaturas, registro de Guest Tools y handler WebDAV, muestreo de procesos, registro de vinculación de núcleos, cola de texto y workers) se recupera de inmediato al eliminar la VM o cuando el sondeo detecta una eliminación externa.
- El supervisor de registros fija un límite de memoria de **64 KiB** para la salida de una sola línea sin salto de línea (el archivo de registro original se conserva completo); las tareas terminadas se limpian del estado del frontend y del backend a los 10 minutos.
- La vista previa de pantalla 4K usa escalado en flujo por filas para reducir la asignación por fotograma; las capturas copiadas manualmente conservan la resolución completa. No se llama artificialmente a `debug.FreeOSMemory` en la ruta caliente.

### 4.7 Versión y migración del directorio de datos
- `<DataRoot>\.reims-go-data.json` registra la versión de diseño de datos `data_version` y la última versión de la aplicación que la elevó, `written_by`. No se guarda en `reims-go.json` porque la configuración se reescribe por completo según la estructura en cada guardado y las versiones antiguas perderían los campos que no conocen.
- Cada versión lleva consigo todos los pasos de migración desde el diseño antiguo hasta el suyo (`internal/datamigrate`); al arrancar la GUI y la CLI, antes de leer los datos, se ejecutan en orden por número de versión. Los pasos deben poder ejecutarse repetidamente; si un paso falla, el número de versión se detiene en el último paso correcto y en el próximo arranque se continúa desde ahí. El usuario puede actualizar directamente desde cualquier versión antigua a la nueva.
- Cuando la versión del directorio de datos es superior a la que conoce este programa (ejecución con degradación), no se hace ningún cambio y solo se registra una línea de registro.
- Solo tras eliminar pasos de migración muy antiguos hace falta la «versión mínima de migración»: la versión nueva juzga según `data_version` e indica instalar primero alguna versión intermedia. Este juicio mira los datos en sí, así que también surte efecto al descargar directamente la versión nueva y ejecutarla.
- Paso actual: v1 añade la marca de pertenencia de controlador a cada VM gestionada por reims-ctl (directorio con `vm.toml`), véase «Propiedad de la máquina virtual» en [plugin-architecture.md](plugin-architecture.md).

---

## 5. Límite con el upstream `reims-vgpu`

| Nivel | Pertenencia | Responsabilidad |
| :--- | :--- | :--- |
| **Motor de virtualización y núcleo** | Upstream [`steelbrain/reims-vgpu`](https://github.com/steelbrain/reims-vgpu) | Dispositivo vGPU, `metal2vulkan`, Guest Kexts, arranque OpenCore, parches WHPX de QEMU, CLI principal `reims-ctl` / `reims-util`. Los defectos de bajo nivel se registran como parches temporales y se prioriza enviar PR upstream. |
| **Producto de escritorio y distribución portable** | Este repositorio `reims-go` | Empaquetado del runtime portable sin compilación para Windows y filtrado de canales `alpha`→`stable`, aislamiento del directorio de datos, comprobación de hardware y ajuste automático, gestor de paquetes de instalación sin conexión, interfaz de escritorio y envoltura de línea de comandos, Guest Tools, puntos de recuperación y flujo de trabajo de ingeniería CoW. |

> Sobre la idea de evolución del sistema de plugins orientada a extensiones de terceros, véase el borrador [`docs/plugin-architecture.md`](plugin-architecture.md).
