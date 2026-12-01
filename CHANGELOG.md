# Registro de cambios

Este archivo solo registra los cambios de la aplicación de escritorio Reims-Go. Las versiones del runtime portable (`runtime-*`) se consultan en [Releases](https://github.com/Nwflower/Reims-Go/releases).

## v0.2.10 — 2026-11-30

### Novedades

- El índice por defecto del mercado de plugins cambia al repositorio de la organización `reims-go/plugins` y se añade un espejo CDN alternativo de jsDelivr con retroceso automático; se añade el mecanismo integrado de verificación de firmas con anillo de claves públicas `ed25519` (`internal/plugin/keyring.go`) y el comando de empaquetado y firma `reims-go plugin pack` (ejecuta automáticamente el control estático de admisión y genera `SHA256SUMS` y el opcional `SHA256SUMS.sig`).

### Mejoras y correcciones

- Se corrige el problema de caracteres repetidos o desordenados ocasionales al escribir con el teclado de la máquina virtual (por ejemplo, `ABC` se convertía en `ABCC`/`ABCAC`/`ABCAB`) y la repetición de la primera letra del pinyin chino (por ejemplo, al pulsar `h` aparecían dos `h` y se convertía en `h好的`) ([#14](https://github.com/Nwflower/Reims-Go/issues/14)): en el parche del runtime se usa el código de escaneo de hardware de `WM_CHAR` para distinguir caracteres físicos de no físicos, y en el cliente se controla por capacidad `REIMS_GO_INPUT_URL` (también gobernado por el interruptor del plugin «Servicio de entrada del anfitrión y puente IME»), de modo que los usuarios con `runtime-3731afd-p3` ya instalado lo recuperan directamente al actualizar la aplicación.
- Se corrige el parpadeo al cambiar de menú en la barra de título y la competencia de avisos de foco en las capas flotantes ([#16](https://github.com/Nwflower/Reims-Go/pull/16)).
- La etiqueta de idioma chino tradicional (`zh-TW`) de la interfaz se ajusta a una expresión más neutra.

## v0.2.9 — 2026-11-30

### Novedades

- Nueva arquitectura multilingüe y de localización (i18n / L10n v2, procedente de [#10](https://github.com/Nwflower/Reims-Go/pull/10)): se reestructuran los catálogos de idioma de 7 dominios, un motor ICU de plurales y formatos sin dependencias y la cadena de retroceso regional; admite seguir automáticamente el idioma del sistema y el protocolo completo de plugins de paquetes de idioma de terceros (se añade la cadena de herramientas `reims-go plugin locale init|check`); se localizan por completo la bandeja del sistema, el selector de archivos y la guía de instalación flotante con HiDPI, y los mensajes de error incorporan códigos de error y detalles de diagnóstico anonimizados automáticamente.
- La actualización dentro de la aplicación añade cambio de canal: la página «Acerca de» permite elegir el canal de actualización `stable` (versión formal), `alpha` (versión de prueba) o `dev` (compilación de desarrollo); al actualizar por un canal de prueba se conserva automáticamente una copia de la versión anterior para poder revertir en cualquier momento.
- Se perfeccionan la admisión estática de seguridad de plugins y las capacidades del mercado de plugins:
  - Se añade un escaneo estático de seguridad unificado con puerta de bloqueo estricto (`internal/plugin/scanner.go`): bloquea que los plugins L1/L4 incluyan ejecutables o scripts del sistema, binarios no declarados en plugins L3, contenido activo `<script>`/`on*`/`javascript:` en SVG, escapes del anfitrión en temas y scripts interactivos (`window.go`/`window.runtime`/`eval`/`Function`) y llamadas de red no declaradas; para los programas nativos Sidecar L3 se declaran con veracidad los permisos completos de la cuenta de Windows y se muestran el SHA-256 del ejecutable y una explicación de capacidades en lenguaje sencillo.
  - Se añade un cliente perezoso del mercado de plugins (`internal/plugin/market.go`): admite obtener el `index.json` remoto estático (espejo personalizado o modo sin conexión mediante la variable de entorno `REIMS_GO_PLUGIN_MARKET_URL`), caché de dos niveles en memoria y disco con respaldo sin conexión integrado, bloqueo por retirada suave (`withdrawn`) con aviso de sustitución, comprobación previa de compatibilidad de `engines`/`platforms` antes de descargar y verificación estricta SHA-256.
  - La CLI añade `reims-go plugin search`, `reims-go plugin update`, `reims-go plugin install <id>` y `reims-go plugin doctor` con informe de seguridad en tres niveles compatible con `.zip`/`--json`; la página «Plugins» de la interfaz añade la pestaña «Mercado de plugins», una ventana emergente con el informe estático de seguridad antes de importar paquetes locales y un acceso al escaneo de seguridad de los plugins instalados.
- Se admite limpiar runtimes portables antiguos no activados: tanto en la página «Motor» como en la línea de comandos se pueden eliminar con un clic los runtimes históricos que ya no se usan para liberar espacio en disco.
- Se añade una revisión en el anfitrión de la profundidad de la cadena de respaldo CoW (sin necesidad de elevación): cuando la cadena de derivación CoW del disco del sistema virtual tiene una profundidad ≥ 2 niveles o falta la imagen padre, se muestra un aviso de forma coherente en `reims-go doctor`, en la revisión del anfitrión y en las páginas de detalle y ajustes de almacenamiento de la máquina virtual.
- La página «Acerca de» añade un visor de licencias de código abierto de terceros, con los textos completos integrados en la aplicación.
- Se añade un conjunto de herramientas de referencia y muestreo de E/S de archivos pequeños en tres capas para el disco del sistema (`scripts/io-bench/`: referencia en la máquina virtual `darwin/amd64`, muestreo QMP `query-blockstats` / histograma de latencia y recopilación de contadores `PhysicalDisk` de Windows independiente del idioma); `internal/qmp` incorpora el método genérico `Query` y la consulta de estadísticas de la capa de bloques.

### Mejoras y correcciones

- La fase de arranque de OpenCore añade soporte para la entrada de ratón y teclado numérico en la interfaz previa al arranque de FileVault ([#6](https://github.com/Nwflower/Reims-Go/pull/6)).
- Se corrige la falta de sincronización del progreso al descargar el instalador de macOS en el asistente de nueva máquina virtual respecto a la página «Instaladores» ([#13](https://github.com/Nwflower/Reims-Go/pull/13)).
- Se corrige el flujo de reinicio de la máquina virtual: antes de reiniciar se espera a que el proceso QEMU salga por completo y se recupera la memoria ya comprometida, para evitar que el uso de memoria se acumule o que el arranque falle en reinicios consecutivos.
- Se unifica el origen de las opciones de creación de discos `qcow2`: la recuperación de espacio (`CompactDisk`) y la derivación CoW (`CreateCoWOverlay`) leen automáticamente `compat`, `cluster_size`, `lazy_refcounts`, `extended_l2`, `refcount_bits` y `compression_type` de la imagen de origen y los transmiten tal cual; la conversión al importar usa de forma unificada las opciones por defecto coherentes con upstream.
- Se retiran la sincronización del espejo del runtime en GitCode ya desactivada y su fuente de descarga, y se refuerzan los límites de confianza de los plugins multilingües, la anonimización de información sensible, el contraste WCAG y el diseño en ventanas estrechas.

## v0.2.8 — 2026-11-29

### Mejoras y correcciones

- Se corrige el fallo al descargar en línea o importar paquetes de runtime locales `.tar.zst` porque el `tar.exe` incluido en el sistema carecía de descompresor `zstd` en entornos como Windows 10 22H2 ([#5](https://github.com/Nwflower/Reims-Go/issues/5)); ahora se descomprime `.tar.zst` con Go puro integrado.
- Se añade detección real de capacidades Vulkan 1.3 y clasificación de compatibilidad de GPU: el lanzador y `reims-go doctor` verifican directamente a través de `vulkan-1.dll` la versión de Vulkan, el ID PCI y las extensiones necesarias, marcan automáticamente las GPU antiguas que no alcanzan el umbral y las AMD Vega/Polaris ([#4](https://github.com/Nwflower/Reims-Go/issues/4)) y RX 6600 XT con riesgo de pantalla negra o pérdida de dispositivo en upstream bajo Windows, y en el asistente y la página de ajustes se admite cambiar con un clic a `VMware SVGA`.
- Se corrige la identificación en `ClassifyGPU` de las GPU integradas AMD (`AMD Radeon Graphics` / `680M/780M/890M` / `Vega`) y de las GPU Arc integradas de Intel Core Ultra, y se filtran las rutas ICD del registro ya inválidas; la GPU por defecto de las máquinas virtuales nuevas pasa a ser `auto`, para evitar que la configuración deje de ser válida cuando cambia la ruta de `DriverStore` tras actualizar el controlador de la GPU.
- Antes de arrancar la máquina virtual se comprueba por adelantado el estado de la plataforma de virtualización WHPX; si la virtualización no está activada se ofrece una guía clara en chino/inglés, y ya no se informa por error de falta de espacio en disco cuando QEMU devuelve `-ENOSPC`; además se reconocen `ERROR_DEVICE_LOST` y el rechazo por umbral de Vulkan en el registro de arranque y se anota la conclusión del diagnóstico de GPU en el paquete de diagnóstico.

## v0.2.7 — 2026-11-29

### Novedades

- Se lanza el nuevo sistema de plugins: se añaden la página independiente «Plugins» y la herramienta de línea de comandos `reims-go plugin`, con activación y desactivación en tiempo real de las extensiones integradas, importación de paquetes de plugins locales, recarga en caliente de directorios de desarrollo y recuperación en modo seguro (`--safe-mode`).
- Se añade el plugin integrado opcional «Guía de instalación en la ventana de la máquina virtual» (`builtin.install-guide`, procedente de [#3](https://github.com/Nwflower/Reims-Go/pull/3)): muestra flotando junto a la ventana de la máquina virtual la guía paso a paso de instalación sin conexión, recuperación en línea y recuperación integrada; admite escribir comandos con un clic, salir del modo de recuperación y reanudar tras el reinicio, plegarse y seguir el tema claro/oscuro; al desactivarlo no deja residuos y se vuelve a la tarjeta de recuperación integrada en la interfaz principal.
- Se añaden la actualización automática dentro de la aplicación y la página independiente «Acerca de»: comprueba automáticamente las actualizaciones de la versión formal y admite descargar, reanudar, verificar estrictamente con `SHA256SUMS.txt` y sustituir y reiniciar con un clic desde la tarjeta de actualización de la barra lateral o desde la página Acerca de; si el programa original conserva el nombre de archivo de publicación, se actualiza automáticamente al nombre de la nueva versión.
- Se admite la recarga en caliente de plugins de tema, el editor de esquemas de color y la validación del contrato de UI, y se admite ampliar paquetes de idioma multilingües mediante plugins.
- El primer arranque sigue automáticamente el idioma del sistema, se añade el README en inglés y el menú de la barra de título incorpora el acceso al grupo de la comunidad.

### Mejoras y correcciones

- El núcleo integrado se consolida como `builtin.core` siempre activo (conserva los interruptores de diagnóstico de degradación WHPX y reinicio en frío de Win10); el servicio de transporte de Guest Tools, la sincronización del portapapeles, el servicio de entrada del anfitrión y la guía de instalación en ventana se pueden activar y desactivar por separado, y al desactivarlos se detienen por completo la escucha y los ganchos en segundo plano.
- Se corrige una fuga de devoluciones de llamada de Windows, se añaden un watchdog de salud de la interfaz WebView2 y avisos de recuperación tras cierres, y se refuerza la lógica de procesamiento interno de plugins y del runtime.
- Se localizan la validación de configuración y los avisos de error de la CLI, y se limpia la estructura de la documentación y los borradores residuales.

## v0.2.6 — 2026-11-29

### Novedades

- Se pueden asignar núcleos de CPU concretos a cada máquina virtual (automático, todos los núcleos, núcleos de rendimiento, evitar los núcleos de bajo consumo o personalizado); los cambios durante la ejecución surten efecto de inmediato.
- Con la máquina virtual apagada se pueden crear, revertir y eliminar puntos de recuperación.
- Se añaden operaciones rápidas de SSH: recuerda el nombre de usuario y abre la terminal con un clic, escribe en `~/.ssh/config` o se conecta en remoto con VS Code.
- Durante la ejecución se puede traer la ventana de la máquina virtual al frente con un clic, o copiar la captura actual a resolución completa en el portapapeles.
- Arrastrar un archivo a la ventana de la aplicación lo transfiere directamente a la carpeta compartida de la máquina virtual.
- Se puede dar un nombre visible a la máquina virtual directamente en el título; el directorio subyacente y el nombre de comando no cambian; en ventanas anchas la vista previa y la información de configuración se muestran lado a lado.
- Se añaden el menú de la barra de título y el plegado de la barra lateral (`Ctrl+B`); las máquinas virtuales de la barra lateral admiten menú contextual, y la barra de estado inferior es más sencilla.
- Se rediseña el menú de la bandeja del sistema: cada máquina virtual tiene su propio submenú y punto de estado, sigue el tema claro/oscuro de Windows, y al hacer capturas o producirse errores en segundo plano se muestran notificaciones del sistema.
- La barra lateral y la vista previa sin captura muestran el icono correspondiente según la versión mayor de macOS; la página «Instaladores» agrupa por versión mayor y pliega las versiones antiguas, y si la carga falla se puede reintentar directamente.

### Mejoras

- La página de la máquina virtual destaca la acción principal según el estado, y reúne la carga en tiempo real, el disco y el estado de Guest Tools en la zona de resumen.
- El consumo de memoria al generar vistas previas de pantalla 4K baja mucho, y tras eliminar una máquina virtual o una ejecución prolongada se limpian a tiempo los recursos en segundo plano y las tareas caducadas.
- Las páginas y ventanas emergentes de la interfaz se cargan bajo demanda, para reducir refrescos innecesarios y gasto de GPU.
- Se corrige la estadística de distribución de espacio, que ahora cuenta correctamente los archivos de las máquinas virtuales y el resto de datos del directorio de datos.
- La licencia de código abierto del propio Reims-Go pasa de MIT a Apache-2.0; al publicar se ofrecen a la vez el paquete comprimido `.zip` y el `.exe` independiente.

## v0.2.5 — 2026-11-29

### Novedades

- La descarga del runtime y la comprobación de actualizaciones añaden la fuente espejo nacional GitCode; por defecto se prefiere automáticamente GitHub y, si no es accesible, se cambia automáticamente a GitCode.
- Se renuevan el aspecto visual y la interacción de la carcasa de escritorio: la página principal de la máquina virtual se simplifica a la vista previa Studio Display, tarjetas de especificaciones con iconos 2×3, un grupo de conexión de una sola línea e información técnica copiable con un clic; se admite arrastrar la parte superior del cajón de registros para ajustar su altura.
- «Anfitrión y runtime» de la barra lateral pasa a llamarse «Motor», y la configuración de la aplicación se separa en una pestaña independiente «Ajustes» (se añade el cambio de apariencia claro / oscuro / seguir el sistema).
- La barra de estado inferior muestra en tiempo real, cuando está inactiva, el porcentaje de uso de memoria del anfitrión, la memoria disponible, el espacio libre del disco de datos y el número de máquinas virtuales en ejecución.

### Mejoras y correcciones

- Se integra la fuente de código abierto Inter Variable y se asigna explícitamente una pila de fuentes chinas de varios pesos según las características de DirectWrite de Windows, corrigiendo el peso por defecto demasiado ligero y la falta de continuidad en la mezcla de chino e inglés.
- Se corrige el problema de que la API de GitCode devolvía las prereleases alpha del runtime como `prerelease=false`, lo que hacía que el canal estable informara por error de una versión nueva.
- Se sigue la configuración de proxy del sistema de Windows y, cuando la API de GitHub activa el límite de velocidad, se retrocede automáticamente al análisis de la página web; si la comprobación de descarga falla, se ofrece reintentar con un clic.
- Los avisos de atajos de la ventana de la máquina virtual se muestran con precisión según el backend gráfico real (`reims-vgpu` / `vmware-svga`).

## v0.2.4 — 2026-11-29

### Novedades

- Las opciones de resolución añaden «Pantalla completa», y el interruptor de pantalla completa que estaba separado se integra en ellas.
- Las resoluciones HiDPI indican el tamaño real mostrado, por ejemplo «Se ve como 1280 × 800».
- La página del anfitrión muestra el plan de procesador de Windows (programas en primer plano o servicios en segundo plano) y permite abrir los ajustes como administrador con un clic.

### Mejoras

- La recomendación de resolución se juzga según las condiciones reales en que macOS entra en HiDPI, y solo enumera los tamaños que caben en la pantalla; cuando no se puede entrar en HiDPI, explica qué hacer.
- Cuando la máquina virtual se apaga o sale por sí misma, la interfaz muestra de inmediato que está detenida, sin esperar hasta 5 segundos.
- La página de ajustes lee correctamente la resolución guardada, el número de pantallas, el backend de GPU VMware SVGA y la espera de apagado sin límite.
- Tras cambiar el número de pantallas a varias, se puede volver a 1.

## v0.2.3 — 2026-11-28

### Novedades

- La línea de comandos se integra en `reims-go.exe`: con doble clic se abre la interfaz, y con subcomandos se ejecuta en la terminal; ya no se ofrece una versión de línea de comandos separada.
- Las máquinas virtuales arrancadas desde la línea de comandos pasan a estar gestionadas por la interfaz de Reims-Go; si la interfaz no está abierta, se ejecuta automáticamente en segundo plano en la bandeja, con el mismo portapapeles, directorio compartido y reinicio en frío automático de Win10.
- Solo se ejecuta un Reims-Go a la vez; un nuevo doble clic trae al frente la ventana ya abierta.
- Se pueden compartir discos locales de Windows con macOS en solo lectura, activable por máquina virtual y desactivado por defecto.

### Mejoras

- El número de consultas de estado de la máquina virtual en segundo plano desde la página de la máquina virtual se reduce en torno a un 80 %.
- Las miniaturas de pantalla se generan más rápido y pasan a refrescarse cada 15 segundos; cuando la ventana de la máquina virtual está en primer plano se pausan las capturas, para molestar menos a la máquina virtual.
- Cuando el arranque desde la línea de comandos falla, se muestra directamente el motivo.

## v0.2.2 — 2026-11-28

### Novedades

- Guest Tools 2.0: admite portapapeles de imágenes y el directorio compartido se puede montar directamente en macOS.
- Se puede enviar chino y emoji a la máquina virtual, y el método de entrada del anfitrión también puede escribir directamente en la máquina virtual.
- Residencia en la bandeja del sistema: al cerrar la ventana se minimiza a la bandeja, y desde la bandeja se pueden arrancar y detener máquinas virtuales.
- Interruptor de un clic para mantener despierto macOS.
- La página de detalle muestra en tiempo real el uso de CPU, memoria y disco de la máquina virtual y su tiempo de actividad.
- La página de detalle muestra la miniatura de la pantalla de la máquina virtual.
- Se recomienda la resolución HiDPI según la resolución y la escala de la pantalla.
- Se puede predefinir el idioma del sistema macOS; el modo de recuperación y el Asistente de configuración ya no están siempre en inglés.
- El disco virtual admite ampliación con la máquina apagada y recuperación del espacio no usado.
- Se puede cambiar el backend de audio y comprobar los dispositivos de reproducción y grabación del anfitrión.
- El panel de ajustes se rediseña al estilo de los Ajustes del Sistema de macOS, y los cambios se pueden deshacer uno a uno.
- El canal candidato del runtime pasa a llamarse alpha y se compila automáticamente cada día desde upstream.

### Mejoras

- La captura de miniaturas usa un formato más rápido, y la ralentización de la máquina virtual al capturar se reduce mucho.
- La identificación del estado de las máquinas virtuales en ejecución es más precisa, y los avisos y protecciones relacionados vuelven a funcionar.

## v0.2.1 — 2026-11-28

### Novedades

- El disco auxiliar de instalación sin conexión completa automáticamente los comandos de borrado e instalación; ya no hay que escribir comandos largos a mano.
- Entrar o salir del modo de recuperación con un clic; se puede montar una imagen sin conexión o descargar la imagen de recuperación en línea.
- Guest Tools: portapapeles bidireccional y carpeta compartida entre el anfitrión y macOS.
- Una máquina virtual apagada se puede derivar en segundos a una copia independiente.
- Al crear una máquina virtual se pueden importar discos VMDK o RAW.
- Exportación con un clic del paquete de registros de diagnóstico anonimizado.
- La página del anfitrión muestra la versión actual y comprueba actualizaciones.

### Mejoras

- Las máquinas virtuales nuevas usan por defecto disco NVMe, y las antiguas se pueden actualizar con un clic.
- La fijación de núcleos admite tres niveles de núcleos grandes/pequeños; cuando las CPU virtuales superan los núcleos de rendimiento, se evitan automáticamente los núcleos de bajo consumo.
- El canal de control usado para el reinicio en frío de Win10 solo es visible en la máquina local; dentro de la máquina virtual no se puede acceder a él.
- Se avisa cuando el directorio de datos está en un disco externo o de red, o cuando la carga de memoria es demasiado alta.
- Todos los archivos temporales se guardan en el directorio de datos, sin escribir ya en la unidad C.

## v0.2.0 — 2026-11-28

### Novedades

- Por defecto se instala con el paquete de instalación sin conexión, y la guía de instalación se simplifica a tres pasos.
- Se añade la página «Instaladores», para descargar, pausar, reanudar y eliminar instaladores sin conexión.
- El tamaño de memoria se recomienda según la memoria realmente disponible en Windows, y se comprueba al crear, modificar y antes de arrancar.
- En el primer arranque se comprueban primero WHPX, la GPU y la memoria, y después se instala el runtime.
- El asistente de creación añade una página de confirmación, y la creación se realiza en segundo plano.

### Mejoras

- La página del anfitrión elimina la información duplicada y el runtime se fusiona en una sola lista.
- Al crear, si el nombre de la máquina virtual se repite, se avisa por adelantado.
- La lista de versiones del runtime se guarda en caché 10 minutos, para evitar activar el límite de accesos de GitHub.

## v0.1.0 — 2026-11-28

### Novedades

- Primera versión: aplicación de escritorio de un solo archivo que ejecuta en Windows x64 una máquina virtual macOS con aceleración GPU, sin necesidad de compilar nada.
- Lista de máquinas virtuales, arranque y apagado, panel de ajustes por categorías y asistente de creación paso a paso.
- Descarga de instaladores sin conexión, con pausa y reanudación.
- Instalación en línea del runtime, en dos canales: versión estable y versión candidata.
- Revisión del anfitrión, con fijación automática a los núcleos de rendimiento tras arrancar la máquina virtual.
- Reinicio en frío automático cuando la máquina virtual se reinicia internamente en Win10.
