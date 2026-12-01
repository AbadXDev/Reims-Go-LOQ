# AGENTS.md（Reims-Go）

> Dirigido a los agentes de IA y colaboradores que trabajan en este repositorio.

## Posicionamiento del repositorio

**`reims-go`** es un lanzador de escritorio y entorno de trabajo para máquinas virtuales macOS con `reims-vgpu` en Windows x86-64, sin necesidad de compilar (Go + Wails; la GUI y la CLI comparten el núcleo).

División de trabajo con el proyecto upstream [`steelbrain/reims-vgpu`](https://github.com/steelbrain/reims-vgpu):
- **`reims-vgpu`**: motor de bajo nivel (fork de QEMU, `reims-graphics-pci`, `metal2vulkan`, `reims-ctl`, `reims-util`).
- **`reims-go`（este repositorio）**: aplicación de escritorio, envoltorio de línea de comandos y gestión de descarga del runtime; ofrece revisión del entorno lista para usar, instalación sin conexión, ajuste de hardware, Guest Tools, puntos de recuperación y derivación CoW.

## Límites de almacenamiento y artefactos

1. **Prohibido subir archivos grandes al repositorio**: los paquetes del runtime portable, los instaladores de macOS, los discos `.qcow2` y las instantáneas se guardan siempre en el `<DataRoot>` designado localmente por el usuario o el desarrollador (se recomienda un disco que no sea el del sistema); no se envían al repositorio ni se colocan en `.debug/`.
2. **Prohibido usar el directorio temporal del sistema para artefactos intermedios de tareas**: los scripts temporales, capturas, registros, cachés de compilación/pruebas y artefactos de ejecución aislada generados al desarrollar y diagnosticar se escriben siempre en `.debug/` en la raíz del repositorio (ya está en `.gitignore`; prohibido enviarlo), sin leer ni escribir en el directorio temporal del sistema (`%TEMP%` / `/tmp`).
3. **Retiro oportuno de archivos temporales**: al terminar una tarea se limpian los borradores y directorios de sesión; las sondas que merecen conservarse a largo plazo se consolidan como pruebas unitarias formales (`*_test.go`) o como scripts de herramientas en `scripts/`, y no se dejan en `.debug/`.

## Disciplina del directorio de depuración y artefactos temporales (`.debug/`)

1. **Lista blanca de directorios de nivel superior**: en el nivel superior de `.debug/` solo se permiten los 5 subdirectorios declarados en [`scripts/debug/paths.mjs`](scripts/debug/paths.mjs); cualquier herramienta o script debe escribir en uno de ellos, y `node scripts/debug/check.mjs` rechazará cualquier otro elemento en el nivel superior:
   - `.debug/tmp/` — artefactos temporales de sesiones únicas, creados por `scripts/debug/tmp.mjs`, que registra el PID propietario y los retira.
   - `.debug/work/` — tickets de trabajo entre sesiones y material de entrega (incluye `refs/`, `shots/`, `tmp/` y `work.md`), gestionado por `scripts/debug/work.mjs`.
   - `.debug/cache/` — caché local de herramientas reconstruible desde el árbol de código fuente.
   - `.debug/runs/` — salida de ejecuciones locales (registros, capturas de tráfico, informes, trazas y directorios de ejecución aislada).
   - `.debug/worktrees/` — árboles de trabajo Git temporales, gestionados por `scripts/debug/worktree.mjs` (antes de eliminarlos hay que deshacer los Junction / enlaces simbólicos de Windows para no borrar por error el `frontend/node_modules` del árbol principal).
2. **Líneas rojas para scripts y línea de comandos**:
   - **Prohibido incrustar scripts largos de varias líneas en la línea de comandos**: cuando se necesite un script de varias líneas, primero se escribe en `.debug/tmp/` (o en el `tmp/` del ticket de trabajo correspondiente) y luego se ejecuta.
   - **Las modificaciones de autor se hacen con herramientas de edición**: la lógica nueva, los textos y los cambios de reglas se modifican directamente con herramientas de edición; las transformaciones mecánicas entre archivos (renombrados, cambios de rutas en lote, migraciones de sintaxis) pueden poner el script en `.debug/tmp/` para ejecutarlo, tras lo cual hay que leer el `git diff` completo y pasar todas las validaciones; el script no debe escribir lógica nueva.
3. **División entre directorios temporales únicos y tickets de trabajo**:
   - Los cambios pequeños de alcance claro que se pueden completar en la sesión actual, las comprobaciones de solo lectura y los experimentos únicos se hacen directamente, sin crear ticket de trabajo; si no hay artefactos intermedios, no se crea directorio temporal.
   - Solo cuando el usuario pide explícitamente un ticket de trabajo, o la tarea necesita recuperación entre sesiones, entrega entre varias personas o agentes, o acumulación continua de evidencia de aceptación, se crea o reutiliza un ticket de trabajo con `work.mjs`.
   - Los artefactos únicos se crean con `node scripts/debug/tmp.mjs new <label>` o `run <label> -- <command>` (inyecta `REIMS_TMP_DIR` en el proceso hijo): si terminan con normalidad (código de salida 0) el directorio se elimina automáticamente, y si fallan se conserva la evidencia para diagnóstico; los restos caducados (24 horas) cuyo proceso propietario ya salió se retiran con `gc --yes`, y los procesos vivos y los enlaces simbólicos/Junction están protegidos.
   - Los tickets de trabajo avanzan por `draft → active → review → close`; `close` elimina todo el directorio del ticket tras pasar la validación.
   - **Cero referencias en la documentación permanente**: `README.md`, `README.en.md`, `CHANGELOG.md`, `AGENTS.md` y `docs/` tienen prohibido referenciar IDs concretos de tickets de trabajo o rutas de sesiones de `.debug/tmp/`.

| Comando | Uso |
| :--- | :--- |
| `node scripts/debug/tmp.mjs new <label>` | Crea un directorio de sesión con registro de propietario en `.debug/tmp/` e imprime la ruta |
| `node scripts/debug/tmp.mjs run <label> -- <cmd>` | Inyecta `REIMS_TMP_DIR` y ejecuta el comando; si tiene éxito se elimina automáticamente, si falla se conserva la evidencia |
| `node scripts/debug/tmp.mjs list \| close <id> \| gc [--yes]` | Ver, cerrar o retirar sesiones temporales ya salidas y caducadas |
| `node scripts/debug/work.mjs new <slug> --title "…"` | Crea un ticket de trabajo en `.debug/work/` junto con `refs/`, `shots/` y `tmp/` |
| `node scripts/debug/work.mjs start \| verify \| review \| close <id>` | Avanza el estado del ticket de trabajo; `close` elimina el directorio tras validar |
| `node scripts/debug/work.mjs path <id> [tmp\|refs\|shots]` | Imprime la ruta absoluta del directorio de material del ticket; `paths <id>` imprime la lista de archivos declarada por el ticket |
| `node scripts/debug/worktree.mjs add\|remove <path> [ref]` | Crea o elimina con seguridad árboles de trabajo temporales en `.debug/worktrees/` |
| `node scripts/debug/check.mjs` | Valida la lista blanca de nivel superior de `.debug/`, las sesiones temporales, los tickets de trabajo y las referencias en la documentación permanente |

## Reglas de verificación de hechos y seguridad

1. **El comportamiento upstream se rige por el código fuente de primera mano**: al citar el comportamiento de `reims-ctl` / `reims-vgpu` hay que comprobar el commit upstream correspondiente y `archivo:línea`; lo no probado en real se marca explícitamente como «por verificar».
2. **Líneas rojas de confirmación humana**: habilitar WHPX con elevación UAC, reiniciar Windows, el asistente gráfico de instalación de macOS, enviar PR al upstream y promover el runtime a publicación formal `stable` deben ser activados con confirmación de una persona. Excepción automatizada: el flujo Preview del fork de Reims vGPU compila cada día y, tras pasar el control de admisión `alpha`, publica una prerelease de GitHub en el repositorio del runtime.
3. **Cero contenido sensible o propietario en el repositorio**: está prohibido enviar SMC OSK, números de serie reales de SMBIOS, direcciones MAC, cualquier IPSW / BaseSystem de Apple, firmware descifrado o binarios de código cerrado.
4. **Responsabilidad de compilación**: este repositorio compila y publica el cliente. La compilación del runtime portable, el empaquetado, los parches de dependencias y la publicación Preview son responsabilidad del [CI del fork de Reims vGPU](https://github.com/yxc0915/reims-vgpu/blob/master/.github/workflows/runtime-preview.yml).
5. **El paquete del runtime debe declarar su origen con veracidad**: `manifest.json` debe indicar los commits de cada repositorio upstream y todos los parches realmente aplicados; un paquete con parches no puede anunciarse como compilación upstream pura.
6. **Los usuarios por defecto solo reciben el canal `stable`**: los artefactos de CI entran primero en `alpha` y solo se promueven a `stable` tras una prueba de humo en un anfitrión real y confirmación humana (véase [`docs/portable-runtime-spec.md`](docs/portable-runtime-spec.md)).
7. **La configuración solo se escribe con `reims-ctl set`**: no se reescribe `vm.toml` directamente, para garantizar que la validación upstream y la reconstrucción de OpenCore surtan efecto (véase [`docs/design-guidelines.md`](docs/design-guidelines.md)).
8. **Disciplina de mantenimiento de la documentación**: `docs/` solo guarda documentación permanente vigente, con una única fuente de verdad; no se escriben rutas locales privadas, narrativa de parches por fecha, ni pseudocódigo o esquemas ASCII que caducan fácil; los diagnósticos únicos, revisiones y registros de planificación quedan en los Issues o PR.

## Límites de cumplimiento de código abierto

- El código propio de `reims-go` (backend en Go y carcasa del frontend) usa la licencia [Apache-2.0](LICENSE).
- Los componentes del runtime (QEMU, `reims-ctl` / `reims-vgpu` / `metal2vulkan` y las bibliotecas dinámicas CLANG64 / libva de MSYS2) se integran como subprocesos independientes y paquetes comprimidos independientes. Cuando el repositorio público distribuya el runtime mediante GitHub Release, cada Release del runtime **debe** incluir en el mismo lugar el paquete de código fuente correspondiente (con los parches locales y el código fuente copyleft de MSYS2) y el texto completo de las licencias ([`NOTICE.md`](NOTICE.md) / `licenses/`); véase [`docs/portable-runtime-spec.md`](docs/portable-runtime-spec.md).
- No se empaqueta ni se aloja ningún archivo de sistema de Apple; los instaladores de macOS y las imágenes de recuperación los obtiene el usuario directamente de los servidores de Apple o los importa localmente.

## Navegación de la documentación

- [`README.md`](README.md) / [`README.en.md`](README.en.md) — visión general del proyecto, características principales e inicio rápido (en español e inglés)
- [`CHANGELOG.md`](CHANGELOG.md) — registro de cambios de las versiones de la aplicación
- [`docs/roadmap.md`](docs/roadmap.md) — hoja de ruta pública y prioridades recientes
- [`docs/architecture.md`](docs/architecture.md) — arquitectura del sistema, responsabilidades de los módulos y límites de seguridad
- [`docs/design-guidelines.md`](docs/design-guidelines.md) — normas de diseño de producto e interfaz (primitivas de configuración, modelo de estado, aspecto visual y textos)
- [`docs/pr-review-guidelines.md`](docs/pr-review-guidelines.md) — revisión de atribución de cambios en PR, entrega entre repositorios e independencia del cliente
- [`docs/portable-runtime-spec.md`](docs/portable-runtime-spec.md) — normas de empaquetado del runtime portable, canales de publicación y cumplimiento
- [`docs/plugin-architecture.md`](docs/plugin-architecture.md) — arquitectura del sistema de plugins y normas de la interfaz de extensión
- [Parches del runtime y seguimiento upstream](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/patches/README.md) — entrada al código fuente del runtime y parches de dependencias
