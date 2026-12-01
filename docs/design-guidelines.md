# Normas de diseño de producto e interfaz (Design Guidelines)

> Este documento define las primitivas de interacción, el modelo de configuración, las reglas visuales y las restricciones de texto de la interfaz de escritorio de Reims-Go. Los valores concretos de los tokens de diseño se rigen por [`frontend/src/styles/tokens.css`](../frontend/src/styles/tokens.css); aquí solo se registran los principios de diseño permanentes.

---

## 1. Posicionamiento de diseño

La interfaz de escritorio de Reims-Go sigue el principio «**la estructura y el vocabulario de macOS, la artesanía de plataforma de Windows**»:

- **Estructura y conceptos alineados con macOS**: la clasificación y los nombres de la configuración toman como referencia `VZVirtualMachineConfiguration` de Apple [Virtualization.framework](https://developer.apple.com/documentation/virtualization) (plataforma, arranque, CPU, memoria, almacenamiento, red, gráficos y pantallas, audio, teclado y puntero, puerto serie); la estructura de interacción toma como referencia las normas de interfaz humana de macOS (barra lateral para elegir la instancia, detalle a la derecha, asistente de creación por pasos, panel de ajustes por páginas).
- **Renderizado y comportamiento del sistema alineados con Windows**: adaptación al renderizado de fuentes DirectWrite de Windows y a los distintos niveles de escala DPI (100 % / 125 % / 150 %), controles de ventana en la esquina superior derecha, compatibilidad con apariencia clara, oscura y según el sistema.
- **Frontera clara entre anfitrión y máquina virtual**: las capacidades exclusivas de Windows (activación de WHPX, planificación del procesador, ICD de Vulkan, canal de runtime y directorio de datos) se concentran en las páginas «Motor» y «Ajustes», sin mezclarse en el formulario de configuración de una máquina virtual concreta.

---

## 2. Primitivas de configuración

| Primitiva | Norma |
| :--- | :--- |
| **Configuración declarativa** | Cada máquina virtual corresponde a una configuración declarativa; la interfaz solo edita elementos de configuración, sin que el usuario tenga que montar directamente los parámetros de línea de comandos de QEMU. |
| **Validar primero, guardar después** | Antes de guardar se completa la validación previa en el lado Go (número de núcleos de CPU, límite de memoria confirmada disponible, existencia de la ruta del ICD de Vulkan, si se expulsó el disco de instalación antes de cambiar el controlador de disco); los valores no válidos se interceptan antes de enviarlos. |
| **Indicar cuándo surte efecto cada ajuste** | Los ajustes se pueden editar con la máquina virtual en ejecución o detenida. Cada ajuste indica claramente cuándo surte efecto. Al guardar en ejecución un cambio de «surte efecto en el próximo arranque», la página de detalle resume los elementos pendientes y ofrece «Reiniciar para aplicar». |

**Restricción de escritura**: todo elemento de configuración gestionado por el `reims-ctl` upstream se escribe siempre mediante `reims-ctl set`, sin reescribir directamente `vm.toml`, para garantizar que la validación upstream y la lógica de reconstrucción de OpenCore sigan funcionando con normalidad.

---

## 3. Clasificación de la configuración y momento de efecto

| Categoría | Elementos de configuración en la interfaz | Momento de efecto | Restricciones y notas |
| :--- | :--- | :--- | :--- |
| **Plataforma** | Modelo de Mac, número de serie, MLB, UUID, ROM | Solo lectura | La interfaz solo muestra si está configurado, sin mostrar los valores sensibles originales; los registros y paquetes de diagnóstico siempre van anonimizados |
| **Arranque** | Idioma del sistema (`prev-lang:kbd`), reconstruir OpenCore, cambio a modo de recuperación | Con la máquina detenida / próximo arranque | El idioma preestablecido se repite automáticamente al reconstruir OpenCore y antes de arrancar |
| **Origen del sistema** | Paquete de instalación sin conexión de Apple, instalador local, importar VMDK / RAW | Solo al crear | Al terminar la instalación se guía para expulsar el disco de instalación (`eject`) y restablecer la red |
| **CPU** | Número de núcleos, estrategia de afinidad de CPU (automática/todos/núcleos de rendimiento/evitar núcleos de bajo consumo/personalizada) | Número de núcleos en el próximo arranque; afinidad con efecto inmediato | La afinidad la vincula Reims-Go en tiempo real en el lado del anfitrión |
| **Memoria** | Tamaño de memoria de la máquina virtual | Próximo arranque | Se recomienda un nivel seguro según la memoria confirmada disponible del anfitrión y se intercepta el exceso de configuración antes de arrancar |
| **Almacenamiento** | Controlador de disco (NVMe / VirtIO / SATA), ampliación con la máquina detenida, recuperación de espacio, puntos de recuperación | Con la máquina detenida / próximo arranque | Antes de cambiar el controlador hay que expulsar el disco de instalación; la ampliación y la recuperación de espacio solo se ejecutan con la máquina detenida |
| **Red** | Interruptor de red, reenvío de puerto SSH, dirección MAC | Próximo arranque | La MAC es un campo sensible y se oculta por defecto |
| **Gráficos y pantallas** | Backend de gráficos, número de pantallas (1–4), resolución / HiDPI / pantalla completa, GPU del anfitrión | Próximo arranque (cambiar el backend requiere detener la máquina) | La lista de GPU filtra automáticamente los adaptadores de pantalla virtuales; se recomienda un nivel HiDPI nítido según la resolución y el DPI de la pantalla principal |
| **Audio** | Interruptor de audio, backend de audio | Próximo arranque | Se muestra el estado de disponibilidad de los dispositivos de reproducción/grabación del anfitrión |
| **Teclado y puntero** | Capturar teclado y ratón al hacer clic en la ventana | Próximo arranque | Se muestra la indicación de atajos exacta según el backend gráfico real |
| **Puerto serie y registros** | Interruptor y nivel de registro | Próximo arranque | La salida original y el registro serie se recogen de forma unificada en el cajón de registros inferior |
| **Avanzado** | Tiempo de espera de apagado, parámetros QEMU adicionales, variables de entorno | Próximo arranque | Los parámetros inyectados internamente por Reims-Go y el `--extra-args` personalizado del usuario se fusionan de forma aislada, sin sobrescribirse |
| **Colaboración anfitrión–máquina virtual** | Portapapeles de Guest Tools, carpetas compartidas, uso compartido de solo lectura de letras de unidad de Windows, mantener despierto | Efecto inmediato | Autenticación solo por loopback local; el uso compartido de letras de unidad está todo desactivado por defecto y la unidad del sistema muestra un aviso de privacidad |

---

## 4. Modelo de estados de la máquina virtual

Sobre los tres estados básicos de `reims-ctl list --json` upstream (`stopped`, `running`, `broken`), se añaden los estados de transición de las operaciones iniciadas por Reims-Go:

| Estado mostrado | Origen del disparo | Acción principal del encabezado (máximo 1 por vista) | Acciones secundarias permitidas |
| :--- | :--- | :--- | :--- |
| **Creando** | Flujo de creación en curso | Ninguna (se muestra el progreso por pasos) | Cancelar la creación |
| **Detenida** | `stopped` upstream | **Iniciar** | Ajustes, puntos de recuperación, Más (derivar copia, ampliar/recuperar, abrir carpeta, eliminar) |
| **Iniciando** | Desde que se inicia `start` hasta `running` | Iniciando (estado ocupado, desactivado) | Ajustes, apagado forzado |
| **En ejecución** | `running` upstream | **Mostrar ventana de la VM** | Suspender (requiere un motor compatible), apagar, captura de pantalla, ajustes, Más (reiniciar, apagado forzado, enviar texto, entrar/salir del modo de recuperación, exportar paquete de diagnóstico) |
| **Deteniendo** | Desde que se inicia `stop` hasta `stopped` | Deteniendo (estado ocupado, desactivado) | Apagado forzado |
| **Suspendiendo** | Guardando el estado de ejecución | Suspendiendo (estado ocupado, desactivado) | Apagado forzado |
| **Suspendida** | Estado de ejecución guardado en disco | **Reanudar** (requiere un motor compatible) | Más (descartar el estado suspendido, abrir carpeta) |
| **Reanudando** | Restaurando el estado de ejecución desde disco | Reanudando (estado ocupado, desactivado) | Apagado forzado |
| **Configuración dañada** | `broken` upstream | **Ver el problema** | Abrir carpeta, eliminar |

- En estado suspendido, solo después de reanudar o descartar el estado suspendido se puede modificar la configuración, gestionar discos e instalar o expulsar Guest Tools. Al cambiar a un motor que no admite suspensión, se desactiva la reanudación y se indica al usuario que cambie de motor. Descartar el estado suspendido debe confirmarse en el cuadro de confirmación de operaciones destructivas.
- Los botones desactivados no ocupan la posición de acción principal; al cambiar el estado se pasa directamente a la acción principal más adecuada en ese momento.

---

## 5. Diseño y jerarquía de la información

### 5.1 Marco de ventana
- **Barra lateral plegable** (`Ctrl+B`): muestra la lista de máquinas virtuales (icono según la versión mayor de macOS, con menú contextual y selección con flechas del teclado), la entrada de creación (`+` / `Ctrl+N`) y las entradas inferiores «Instaladores», «Motor» y «Ajustes».
- **Área de contenido principal**: el área de operaciones de la página de la máquina virtual está en el encabezado de la página de detalle y no en una barra superior global, para evitar que los botones salten al cambiar a páginas que no son de VM. La página sigue la jerarquía de arriba abajo «vista previa visual y nombre → resumen principal en una línea y acción principal → avisos contextuales (cambios pendientes de aplicar/guía de instalación) → grupos de conexión y recursos → información técnica plegada → nota al pie con atajos».
- **Barra de estado permanente + cajón de registros inferior**: el lado izquierdo de la barra de estado muestra el progreso de las tareas activas (en reposo muestra la memoria y el disco del anfitrión y el resumen de VM en ejecución), y el derecho muestra el distintivo de recuento de errores y el interruptor del cajón de registros (`Ctrl+L`).

### 5.2 Restricciones contra la acumulación
- **Cada hecho se dice una sola vez**: una misma especificación o estado no se muestra repetido en una página.
- **Cada operación tiene una sola salida**: no se colocan botones de la misma acción repetidos en la misma pantalla; las operaciones destructivas (eliminar, apagado forzado) solo aparecen en menús y cuadros de confirmación.
- **Bordes de una sola capa como máximo**: la jerarquía se expresa con contenedores de grupo o con espacio en blanco, una de las dos opciones, sin tarjetas dentro de tarjetas.
- **Uniformidad entre nativo y dibujado a medida**: los controles de selección de formularios usan de forma unificada el selector emergente dibujado a medida (`PopupSelect`), evitando mezclar el `<select>` nativo del sistema con un estilo disonante.

---

## 6. Línea base visual, de iconos y de accesibilidad

- **Estilos con tokens**: todos los colores, tamaños de fuente, espaciados (cuadrícula de 4 px), radios de esquina y sombras hacen referencia de forma unificada a las variables CSS de [`frontend/src/styles/tokens.css`](../frontend/src/styles/tokens.css); está prohibido escribir colores o tamaños de fuente fijos dentro de los componentes.
- **Fuentes y tipografía por región**: se incrusta la fuente abierta Inter Variable como fuente latina y, mediante `<html lang dir>` dinámico y selectores `:lang()`, se separan por región las pilas de fuentes de Asia oriental (simplificado, tradicional, japonés y coreano priorizan cada uno la fuente de interfaz del sistema correspondiente, evitando la mezcla de variantes de Han Unification); el cuerpo de texto en tradicional y japonés usa peso `400` y un interlineado más holgado para evitar que los trazos densos se emborronen, con espaciado automático entre caracteres chinos y occidentales activado; la superposición nativa Win32 de guía detecta fuentes GDI por niveles según el script y admite ancho de tarjeta adaptativo y botones largos apilados en vertical. Los plugins de paquetes de idioma pueden incluir fuentes `.woff2` validadas en sandbox para completar los anfitriones a los que les faltan glifos.
- **Jerarquía de botones**: máximo 1 botón principal sólido por vista; las operaciones frecuentes usan botones secundarios o botones de icono; las operaciones destructivas solo aparecen en texto rojo en menús y cuadros de confirmación.
- **Límites de los botones de solo icono**: solo se permite el icono solo cuando su significado es universal (iniciar, detener, ajustes, más, nuevo, copiar, cerrar, actualizar, registros) y no es ni la acción principal ni una operación destructiva; todos los botones de solo icono deben tener Tooltip al pasar el cursor (con el atajo), `aria-label` y un área de clic de ≥ 28×28 px. Las operaciones específicas del dominio (como «Expulsar disco de instalación», «Mostrar ventana de la VM» o «Reiniciar para aplicar») deben conservar el texto.
- **Teclado y escala**: todo elemento interactivo debe ser un `<button>` nativo o una pieza base de Radix con semántica ARIA completa, con anillo de foco `:focus-visible`; los atajos globales incluyen `Ctrl+N` (nuevo), `Ctrl+B` (plegar barra lateral), `Ctrl+,` (ajustes) y `Ctrl+L` (registros). El tamaño mínimo de ventana es 960×640 y no debe haber truncamiento de texto al 100 % / 125 % / 150 % de DPI.

---

## 7. Reglas de texto, lenguaje humano y retroalimentación

### 7.1 Humanización del contenido
La vista principal solo muestra información que el usuario puede entender directamente; las cadenas originales upstream, las rutas y los identificadores internos se recogen de forma unificada en el área plegada «Información técnica» con copia en un clic:

| Valor original | Se muestra en la vista principal | Destino del valor original |
| :--- | :--- | :--- |
| Ruta completa del ICD de Vulkan | Nombre de la tarjeta gráfica (p. ej., «NVIDIA GeForce RTX 4070 Ti») | Información técnica |
| `Skylake-Client-noTSX-IBRS` | No se muestra en la vista principal | Información técnica |
| `x86-64 macOS guest (q35 and OpenCore, WHPX)` | Descripción breve localizada (p. ej., «macOS · Intel · aceleración WHPX») | Información técnica |
| `user (MAC configured), ssh on 127.0.0.1:2222` | «NAT · SSH 2222» | Información técnica |
| Nombre de variable de entorno o de parámetro de bajo nivel (p. ej., `REIMS_VGPU_LOG`) | El título se nombra por su efecto, sin poner el nombre de la variable en el título | Descripción o información técnica |
| Texto original de un error interno | Explicación localizada en una frase + distintivo de código de error estable (p. ej., `[E_VM_CLONE_RUNNING]`) | El área de detalle plegada conserva la salida técnica original en inglés y permite copiar la información de diagnóstico completa en un clic |

La lógica de formato se concentra de forma unificada en [`frontend/src/lib/format.ts`](../frontend/src/lib/format.ts) (números, listas y tiempos relativos se formatean de forma unificada con la API nativa `Intl` según el idioma actual), sin concatenaciones dispersas en los componentes. Los avisos de guía de instalación entre el idioma del anfitrión y el de la máquina virtual (p. ej., operar en chino en el anfitrión un entorno de recuperación de macOS en inglés) adoptan automáticamente la doble etiqueta «nombre traducido del anfitrión (`Guest Term`)», y etiqueta simple cuando el idioma coincide. En modo de desarrollo se ofrece el idioma de pseudolocalización `en-XA` para detectar textos fijos y truncamientos de palabras largas.

### 7.2 Estilo del texto
- **Sobrio y directo**: los títulos usan sustantivos; los botones usan verbos de 2 a 5 caracteres; las descripciones se limitan a una frase clara; no se usan «por favor», «usted», «con éxito» ni signos de exclamación; los botones y los avisos cortos no llevan punto final.
- **Sin referencias internas**: en el texto orientado al usuario está prohibido que aparezcan rutas del repositorio, nombres de documentos internos, números de PR o terminología de desarrollo.
- **El inglés usa siempre mayúscula solo al inicio de la frase (Sentence case)**, evitando la mayúscula en cada palabra.
- **Sin títulos repetidos**: el título de la ventana de ajustes solo escribe el nombre de la instancia; el título del grupo y el título de la fila no comparten nombre y no se escriben títulos obvios (como «Resumen de configuración»).

### 7.3 Progreso, registros y retroalimentación de operaciones
- **El progreso va al progreso y los registros a los registros**: las tareas largas como descargas, creación de máquinas o ampliación se envían de forma unificada a la barra de estado mediante eventos de tarea estructurados; el cajón de registros está plegado por defecto y **nunca se abre automáticamente porque lleguen registros nuevos**, solo se avisa con un Toast cuando hay un error, con la entrada «Ver registros».
- **Retroalimentación inmediata**: cada clic en una operación entra de inmediato en estado ocupado para evitar activaciones repetidas; al tener éxito se muestra un Toast conciso («objeto + resultado», p. ej., «macos-tahoe se apagó») y al fallar se explica la causa y la acción de recuperación.
- **Confirmación destructiva**: las operaciones irreversibles como eliminar una máquina virtual usan siempre un cuadro de confirmación personalizado (con el alcance del impacto y la opción «Conservar los archivos de disco»), sin usar el `window.confirm` nativo del navegador.
