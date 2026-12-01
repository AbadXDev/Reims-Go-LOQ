# Especificación del runtime portátil (Portable Runtime Spec)

> Este documento define la estructura de empaquetado del runtime portátil de Reims-Go para Windows x86-64, el aislamiento de directorios, la compilación automática en CI, los canales de publicación `alpha` → `stable` y las obligaciones de cumplimiento de código abierto.

---

## 1. Premisa de autocontención y acoplamiento con el upstream

El runtime de Windows de `reims-vgpu` puede funcionar de forma independiente a nivel binario, sin MSYS2, sin la cadena de herramientas de Rust y sin el árbol de código fuente:

- **Recursos de arranque y controladores integrados**: `reims-ctl.exe` ya lleva integrados en tiempo de compilación `ReimsGraphics.rom` y los Guest Kexts, y en tiempo de ejecución los extrae según el hash de contenido a `<XDG_DATA_HOME>/reims-ctl/prebuilt/`.
- **Redirección de rutas XDG**: al pasar `XDG_CONFIG_HOME`, `XDG_DATA_HOME` y `XDG_CACHE_HOME` en formato de ruta absoluta de Windows, tanto `reims-ctl` como `reims-util` respetan la redirección y no escriben en `%USERPROFILE%` (solo el socket de ruta corta usa `%TEMP%\reims-ctl`).
- **Prioridad de localización de QEMU**: `reims-ctl` usa preferentemente el `qemu-system-x86_64.exe` indicado por `REIMS_CTL_QEMU`, y localiza `qemu-img.exe` en el mismo directorio.
- **Restricción de acoplamiento fuerte de versiones**: `reims-ctl.exe`, `reims-util.exe` y `qemu/` deben provenir del mismo commit del upstream y se instalan y revierten de forma atómica como un único directorio de versión, para evitar desajustes de protocolo o de kext integrados.

---

## 2. Especificación del paquete de runtime y del directorio de usuario

### 2.1 Estructura del archivo comprimido del runtime (`reims-runtime-win-x64-<commit>.tar.zst`)

```text
reims-runtime-<commit>/
├── manifest.json       # Commits de cada repositorio de origen, lista de parches y hashes, canal de compilación, SHA-256 del ejecutable, índice del paquete de símbolos
├── NOTICE.md           # Origen y declaraciones de licencias de terceros
├── licenses/           # Textos completos de licencias como GPL-2.0 y LGPL-3.0
├── patches/            # Texto original de todos los parches aplicados (correspondencia uno a uno con manifest.json)
├── bin/
│   ├── reims-ctl.exe
│   └── reims-util.exe
└── qemu/
    ├── bin/
    │   ├── qemu-system-x86_64.exe
    │   ├── qemu-img.exe
    │   ├── reims-vgpu-compile.exe
    │   └── *.dll       # Bibliotecas autocontenidas CLANG64 y libva/vaon12
    └── share/          # Archivos de datos como pc-bios x64, edk2 y keymaps
```

### 2.2 Recorte y separación de símbolos de depuración

El script [`stage-runtime-binaries.ps1`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/scripts/stage-runtime-binaries.ps1) del repositorio del runtime realiza dos optimizaciones de tamaño que reducen el volumen de descarga sin perder la capacidad completa de depuración:

1. **Recorte de herramientas innecesarias y firmware de otras arquitecturas**: solo se eliminan `qemu-system-x86_64w.exe`, `elf2dmp.exe`, `qemu-edid.exe`, `qemu-io.exe`, `qemu-nbd.exe` y `qemu-storage-daemon.exe`, que el lanzador de Windows x64 no invoca, además del firmware EDK2 y los archivos de descripción de ARM64, RISC-V y LoongArch64; se conserva íntegro el firmware x64, la BIOS, las ROM, los keymaps, el controlador de vídeo `libva` de carga dinámica y todas las DLL.
2. **Publicación independiente de los símbolos de depuración**: con `llvm-objcopy` de MSYS2 CLANG64 se extraen los símbolos `.debug` de los 5 ejecutables principales (`reims-ctl.exe`, `reims-util.exe`, `qemu-system-x86_64.exe`, `qemu-img.exe`, `reims-vgpu-compile.exe`), se escribe el GNU debug link y se empaquetan en el mismo Release como `reims-runtime-symbols-<commit>.tar.zst` (el cliente no descarga el paquete de símbolos por defecto). `manifest.json` registra el SHA-256 de los ejecutables finales ya despojados.

### 2.3 Directorio de datos de usuario y entorno de los subprocesos

En el primer arranque, el usuario elige un directorio de datos `<DataRoot>` fuera del disco del sistema:

```text
<DataRoot>/
├── reims-go.json       # Configuración de la aplicación (directorio de datos, idioma, apariencia, proxy, canal, etc.)
├── runtimes/
│   ├── <commit>/       # Runtime portable descomprimido
│   └── current         # Apunta a la versión activa actual
├── config/             # Se inyecta como XDG_CONFIG_HOME (incluye reims-ctl/vms.toml)
├── data/               # Se inyecta como XDG_DATA_HOME (incluye reims-ctl/vms/, installers/, prebuilt/)
├── cache/              # Se inyecta como XDG_CACHE_HOME
├── shared/             # Directorio compartido de Guest Tools
├── reports/            # Paquete exportado de registros de diagnóstico con datos sensibles ocultos
└── tmp/                # Archivos temporales y estado de respuesta del arranque por CLI
```

Al invocar `reims-ctl.exe` / `reims-util.exe`, `internal/runtime` inyecta de forma unificada las variables de entorno de aislamiento:
- `XDG_CONFIG_HOME=<DataRoot>\config`
- `XDG_DATA_HOME=<DataRoot>\data`
- `XDG_CACHE_HOME=<DataRoot>\cache`
- `REIMS_CTL_QEMU=<DataRoot>\runtimes\<active>\qemu\bin\qemu-system-x86_64.exe`
- `PATH=<DataRoot>\runtimes\<active>\bin;<System32>...`

---

## 3. Empaquetado y compilación automática en CI

### 3.1 Adjuntos de la publicación del runtime
El script [`pack-runtime.ps1`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/scripts/pack-runtime.ps1) del repositorio del runtime produce los siguientes adjuntos de publicación.
1. `reims-runtime-win-x64-<commit>.tar.zst` (cuerpo principal del runtime)
2. `reims-runtime-symbols-<commit>.tar.zst` (paquete independiente de símbolos de depuración)
3. `reims-runtime-src-<commit>.tar.zst` (código fuente del runtime, parches de dependencias e instrucciones de reconstrucción)
4. `reims-runtime-msys2-src-<commit>.tar.zst` (paquete de código fuente de las DLL copyleft de MSYS2, generado por [`pack-msys2-sources.ps1`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/scripts/pack-msys2-sources.ps1))
5. `SHA256SUMS.txt` (lista unificada de verificación que cubre los archivos comprimidos anteriores)

Antes de empaquetar, el script comprueba que el `git diff` del directorio de compilación coincida byte a byte con los parches declarados; si hay modificaciones no declaradas o parches que no coinciden, se detiene de inmediato.

### 3.2 Compilación diaria en CI
El [flujo de trabajo Preview](https://github.com/yxc0915/reims-vgpu/blob/master/.github/workflows/runtime-preview.yml) del fork de Reims vGPU compila a diario y también admite especificar un commit manualmente. El flujo lee los scripts de empaquetado y los parches de dependencias del repositorio del runtime y ejecuta los siguientes pasos en `windows-latest` (MSYS2 CLANG64).
1. Lee la rama del runtime del fork de Reims vGPU y extrae el commit fijo del fork de QEMU que contiene. Si ese commit de Reims vGPU ya tiene un Release del runtime, se omite.
2. Aplica los parches a las versiones fijas de las dependencias en el orden de [`series.txt`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/patches/series.txt). Los parches ya incorporados al upstream se omiten y se reportan; ante un conflicto, la compilación se aborta.
3. Ejecuta `scripts/install-ctl.sh --yes` del código fuente de Reims vGPU para compilar y después llama al script de empaquetado del repositorio del runtime.
4. Ejecuta [`check-runtime-alpha.ps1`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/scripts/check-runtime-alpha.ps1) para verificar los hashes de los adjuntos, las licencias y la declaración de capacidad de suspensión, y valida la enumeración de dispositivos vGPU, la versión de la CLI y la creación y lectura de `qcow2` con un `PATH` sin MSYS2.
5. Si todo pasa, publica la Preview en los Releases del fork de Reims vGPU, marcada como prerelease de GitHub (`alpha`). En una compilación manual se puede usar `publish=false` para descargar solo los artefactos de CI y verificarlos.

> **Límites de CI**: el runner de Windows Server alojado por GitHub no ofrece WHPX ni puede reproducir los problemas de compatibilidad de Windows 10. CI solo verifica que compila y que el plano de control básico funciona; que el escritorio de macOS arranque de verdad debe pasar por la prueba de humo en hardware real de la sección 5.

### 3.3 Descarga e instalación en el cliente
`internal/runtime` busca `runtime-<commit>` en los GitHub Releases de `yxc0915/reims-vgpu`. Por defecto lista los runtimes oficiales; al activar el Alpha del núcleo también lista las Preview. La descarga reutiliza las variables de entorno y el proxy del sistema de Windows, y admite reanudación con HTTP `Range`, verificación obligatoria con `SHA256SUMS.txt`, descompresión atómica en un directorio temporal y cambio entre múltiples versiones.

---

## 4. Cola de parches

Las modificaciones de Reims vGPU y QEMU las mantiene cada fork por su cuenta. El [directorio de parches de dependencias](https://github.com/yxc0915/reims-vgpu/tree/master/packaging/windows-runtime/patches) del fork de Reims vGPU guarda los parches que se aplican al compilar y las notas de mantenimiento.

El `manifest.json` del paquete del runtime registra el repositorio de código fuente, el commit, las capacidades del runtime y los parches de dependencias aplicados al empaquetar, junto con sus hashes.

---

## 5. Canales de publicación (`alpha` → `stable`)

El upstream recibe commits con frecuencia y no tiene Releases estables, así que el usuario por defecto no puede quedar expuesto directamente a un `HEAD` del upstream sin verificar. El runtime usa dos niveles de canal:

| Canal | Forma del GitHub Release | Condición de admisión |
| :--- | :--- | :--- |
| **`alpha`** | Prerelease | Compilación automática en CI del runtime que supera la comprobación de admisión Alpha |
| **`stable`** | Release oficial | Promoción desde `alpha`. Se ejecuta [`smoke-runtime.ps1`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/scripts/smoke-runtime.ps1) en un anfitrión real con Windows 10/11, verificando el `doctor` en un directorio limpio, el arranque hasta el escritorio de macOS, la captura de pantalla y el apagado normal; tras la confirmación manual se promueve |

- El cliente obtiene por defecto solo el canal `stable`; para `alpha` el usuario debe activar «recibir la versión Alpha» en la interfaz o pasar `--alpha` en la CLI.
- Al promover a `stable`, en el repositorio del runtime la Preview que superó la prueba de humo se convierte en Release oficial y se retira la marca Alpha del título. Se conservan los activos originales, la lista de verificación y el canal de compilación de `manifest.json`.

---

## 6. Licencias y obligación de distribuir el código fuente

Reims-Go en sí (backend en Go y carcasa del frontend) usa la licencia [Apache-2.0](../LICENSE) y solo llama a los componentes del runtime mediante subprocesos independientes, sin enlace estático ni dinámico.

Como el runtime portátil incluye GPLv2 (QEMU), `GPL-2.0-or-later OR LGPL-3.0-or-later` (`reims-vgpu` / `reims-ctl` / `metal2vulkan`) y las bibliotecas dinámicas de MSYS2 CLANG64 / libva, cada Release público del runtime **debe incluir en el mismo lugar el código fuente completo correspondiente y los textos de las licencias**:

1. **Paquete de código fuente del upstream (`reims-runtime-src-<commit>.tar.zst`)**: exporta los árboles de código fuente de los cuatro repositorios del upstream en el commit utilizado, los subproyectos meson de QEMU necesarios para compilar, el texto completo de todos los parches de `patches/` y las instrucciones de reconstrucción.
2. **Paquete de código fuente copyleft de MSYS2 (`reims-runtime-msys2-src-<commit>.tar.zst`)**: [`pack-msys2-sources.ps1`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/scripts/pack-msys2-sources.ps1) selecciona automáticamente, a partir de los metadatos locales de pacman, todos los paquetes de dependencias GPL / LGPL / MPL sin alternativa permisiva, descarga los `.src.tar.zst` oficiales y verifica cada firma con `gpgv` y la clave de MSYS2, e incluye `MSYS2-PACKAGES.txt` con la atribución y la licencia de todas las DLL.
3. **Licencias y avisos**: la raíz del paquete del runtime incluye [`NOTICE.md`](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/NOTICE.md) y los textos completos en `licenses/`.
4. **Sin archivos propietarios de Apple**: ningún directorio de los repositorios ni ningún Release del runtime contiene instaladores de macOS, imágenes de recuperación, firmware descifrado ni claves SMC; los instaladores del sistema se obtienen siempre desde el lado del usuario directamente de los servidores de Apple.
