# Hoja de ruta (Roadmap)

> La planificación de Reims-Go parte de tareas reales del usuario: primero que el usuario instale hasta el escritorio sin fricción en Windows y lo use con estabilidad en el desarrollo diario, que un entorno estropeado se pueda revertir, y después completar según la necesidad los flujos avanzados de desarrollo.

## Aclaración de criterios

- **Implementado**: el código o el script ya está fusionado en la rama principal y se publica con la versión; no significa que cubra todas las combinaciones reales de versión de Windows, GPU y versión de macOS.
- **Aceptación en hardware real**: exige completar la verificación de tareas de extremo a extremo en una combinación registrada explícitamente de Windows, GPU, runtime y macOS; las pruebas unitarias y que CI compile no sustituyen la verificación en hardware real.

---

## Capacidades implementadas (hasta v0.2.6)

### 1. Sin compilación e inicialización del entorno
- **Sistema de runtime portátil**: se despoja de las dependencias de MSYS2 / Rust / repositorios de código fuente y admite descarga en línea desde GitHub Release (incluido el proxy del sistema), reanudación de descargas, verificación SHA-256, cambio atómico e importación local de `.tar.zst`.
- **Revisión y guía del anfitrión**: detección de WHPX sin elevación (con activación en un clic mediante UAC si falta), comprobación previa de la memoria física y de la memoria de confirmación disponible, identificación de GPU dedicada Vulkan, topología de núcleos grandes y pequeños (P/E/LP-E) y comprobación del plan de procesador, aviso de riesgo por tipo de bus del disco de datos.
- **Artefacto de publicación unificado**: la interfaz de escritorio y la línea de comandos comparten un único `reims-go.exe`, con apariencia clara/oscura e interfaz en chino, inglés y español.

### 2. Instalación y gestión de máquinas virtuales
- **Gestor de instaladores sin conexión**: el anfitrión se conecta directamente al catálogo de Apple para descargar el instalador completo de macOS, con reanudación de descargas, comprobación previa de espacio, reutilización de caché y limpieza visual.
- **Guía y automatización de la instalación**: disco auxiliar sin conexión que borra e instala automáticamente, escritura en un clic de comandos del terminal de Recuperación mediante QMP, ajuste previo del idioma de la interfaz de macOS fuera del sistema (`prev-lang:kbd`), «entrar/salir del modo de recuperación» simétrico, importación de discos VMDK / RAW.
- **Ajustes y operaciones**: configuración editable en ejecución con indicación del momento de efecto (inmediato o en el siguiente arranque), resumen de cambios pendientes de efecto y reinicio de la aplicación en un clic, ampliación con la máquina parada y recuperación de espacio, derivación CoW en segundos, puntos de recuperación con la máquina parada (crear/revertir/eliminar), exportación de paquetes de registros de diagnóstico anonimizados.

### 3. Uso diario e interconexión anfitrión–máquina virtual
- **Pantalla y rendimiento**: niveles HiDPI recomendados según la resolución y la escala de la pantalla, pantalla completa sin bordes, afinidad de CPU personalizada por VM (automática/todos/núcleos de rendimiento/evitar núcleos de bajo consumo/personalizada, con efecto inmediato en ejecución), vista previa de la pantalla de la VM y copia de capturas a resolución completa, ventana de la VM en primer plano.
- **Guest Tools**: portapapeles bidireccional de texto e imágenes con autenticación solo por bucle local, carpeta compartida montada por WebDAV (con entrega de archivos arrastrados y recursos compartidos de solo lectura de Windows activados por letra de unidad), guardián para mantener despierto el equipo, reenvío de entrada en chino y de emojis con el IME de Windows.
- **Residencia y conexión remota**: residencia en la bandeja del sistema con submenú independiente por cada VM, atajos SSH (recordar el nombre de usuario, abrir el terminal, escribir en `~/.ssh/config`, VS Code Remote-SSH).

---

## Prioridades a corto plazo (P0)

Pulir y verificar primero las capacidades existentes; no apilar subsistemas nuevos antes de que las tareas P0 sean estables.

### 1. Primera instalación y ciclo de publicación
- Verificar en el [Preview CI](https://github.com/yxc0915/reims-vgpu/actions/workflows/runtime-preview.yml) del repositorio del runtime la coherencia del `manifest.json`, la cola de parches y el paquete de código fuente de los activos públicos.
- Ejecutar el flujo completo de puesta en marcha en varias combinaciones compatibles de Windows 10 / 11, GPU y macOS (directorio limpio → revisión → instalación del runtime → descarga del paquete sin conexión → instalación → salir del modo de recuperación).
- Perfeccionar la recuperación ante fallos en escenarios de interrupción y anomalía (reanudación tras corte de red, disco insuficiente, cancelación de UAC, runtime dañado), garantizando que tras un fallo se pueda reintentar con seguridad y no queden máquinas virtuales a medio configurar.

### 2. Experiencia principal diaria y seguimiento del rendimiento del upstream
- Seguir de forma continua las mejoras de gráficos y ventanas de Windows del upstream [`steelbrain/reims-vgpu`](https://github.com/steelbrain/reims-vgpu) (pantalla completa en caliente, escalado de ventana sin bordes negros, backend Vulkan nativo de Windows, optimización de la latencia del primer fotograma, asignación libre del puntero `Win → Command`), y tras incorporarlas promoverlas de `alpha` a `stable` mediante la prueba de humo. El detalle del seguimiento está en la [documentación de parches del runtime](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/patches/README.md).
- Impulsar la incorporación al upstream de los parches locales de compatibilidad actuales y reducir gradualmente a cero la cola de `patches/`.
- Completar en un anfitrión real la verificación con cargas largas de desarrollo (compilación, navegador, multitarea, portapapeles de texto e imágenes, montaje WebDAV, recursos compartidos de solo lectura por letra de unidad de Windows, audio/micrófono y recuperación tras suspensión y despertar).
- Corregir el defecto de validación de rutas por el que el directorio compartido WebDAV puede escapar mediante Junction, y unificar el directorio compartido y las unidades de solo lectura en una capa de seguridad de rutas basada en `os.Root`; después, según los resultados de medición, avanzar en la optimización de E/S de archivos pequeños.

### 3. Fiabilidad de los puntos de recuperación y de las operaciones de disco
- Completar pruebas de interrupción y de límites en hardware real para los puntos de recuperación con la máquina parada (crear/revertir/eliminar), el arranque de derivaciones CoW, la conversión de VMDK grandes y la ampliación/recuperación de espacio con la máquina parada, garantizando que la falta de espacio o una interrupción a mitad no dañe el disco original ni la cadena de backing file.
- Añadir la explicación de copia de seguridad sin conexión y migración del directorio de datos (dejando claro que una instantánea no equivale a una copia de seguridad entre discos).

---

## Próximos pasos (P1)

### Red para desarrolladores y mejoras del flujo de trabajo
- Admitir el reenvío personalizado de múltiples puertos TCP entre el anfitrión y la máquina virtual (con detección de conflictos de puertos), sin escribir `--extra-args` a mano.
- Ofrecer en Guest Tools un interruptor opcional de acceso rápido al proxy del anfitrión (activación explícita, borrado en un clic), para facilitar las descargas de Homebrew / Xcode / npm dentro de la máquina virtual.

---

## Evaluación según la necesidad

Las siguientes capacidades solo entran en la planificación de versiones cuando hay un escenario claro y una propuesta verificable:

- **Sistema de extensiones y plugins**: el borrador de arquitectura está en [docs/plugin-architecture.md](plugin-architecture.md); se evaluará por fases cuando la experiencia principal sea estable.
- **Paso directo de dispositivos USB de Windows**: depende de la sustitución de controladores WinUSB / UsbDk, con un riesgo alto de firma y estabilidad; solo se hará una evaluación de prototipo mínimo cuando exista una necesidad real de depuración en un iPhone físico o de claves de hardware.
- **Exportación/migración independiente y programación de copias de seguridad**: primero se verificará si la propuesta de copia de seguridad sin conexión del directorio de datos es suficiente y después se evaluará un formato de archivo independiente y la verificación de recuperación.

---

## Lo que no se hace

- **No mantener a largo plazo un fork del upstream**: los cambios en `reims-vgpu` / QEMU van solo por la cola temporal de parches; cuando el upstream los incorpora, se retiran.
- **No distribuir a los usuarios por defecto el commit más reciente del upstream sin verificar**: los artefactos de CI entran primero en la prerelease `alpha` y solo se promueven a `stable` tras la prueba de humo en hardware real y la confirmación manual.
- **De momento no se hace un instalador de TAP / controlador de tarjeta de red virtual**: el coste de mantenimiento y de firma del controlador es alto; se prioriza la red en modo usuario, el reenvío de puertos y Guest Tools.
- **De momento no se hacen instantáneas en caliente de la memoria en ejecución (`savevm`)**: antes de que la serialización de la memoria de vídeo y del estado de dispositivos de `reims-vgpu` esté verificada en el upstream, se trabaja con puntos de recuperación con la máquina parada y derivaciones CoW.
- **No se da compatibilidad a la pila gráfica antigua ya descartada**: no se introducen backends antiguos como `apple-gfx` ni se añade una interfaz compleja solo para apilar listas de parámetros.
