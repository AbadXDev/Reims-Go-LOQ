# Arquitectura del sistema de plugins (Plugin Architecture)

> Estado: **el núcleo central, las extensiones integradas, el motor de temas, la gestión de Sidecar y la administración por CLI/GUI ya están implementados**; el índice remoto del mercado y la capa de scripts L2 se iteran según necesidad.
> Documentos relacionados: [`architecture.md`](architecture.md) · [`design-guidelines.md`](design-guidelines.md) · [`portable-runtime-spec.md`](portable-runtime-spec.md)

---

## 1. Objetivos, restricciones y no objetivos

### 1.1 Tipos de plugin objetivo

| Tipo | Forma típica |
| :--- | :--- |
| **Temas y personalización** | El anfitrión **no ofrece paquetes de temas, solo la interfaz de extensión de temas**; la interfaz debe poder albergar temas complejos con múltiples esquemas de color, fuentes, estilos por componente, decoración guiada por estado y mejoras de interacción coexistiendo (con el tema DSH dsh-claude-style como referencia) |
| **Runtime** | Runtime `reims-vgpu` de compilación o fuente de imágenes personalizada, y otros tipos de runtime como el QEMU/OVMF de upstream |
| **Máquinas virtuales que no son macOS** | Controladores de plataforma invitada, representados por las máquinas virtuales Linux, reutilizando la revisión de salud, la comprobación previa de memoria, la afinidad de núcleos, QMP, las tareas y la bandeja |
| **Hook y automatización** | Intercepción y observación antes y después de la revisión de salud, la creación y el arranque/parada de la máquina virtual; comandos personalizados; recopiladores de diagnóstico; puentes y compensaciones de compatibilidad del lado del anfitrión |

### 1.2 Restricciones estrictas

| Restricción | Requisito |
| :--- | :--- |
| **El código de terceros no entra en el proceso principal** | Salvo las extensiones integradas en tiempo de compilación, ningún código de plugin se ejecuta dentro del proceso `reims-go.exe`; un plugin que se cierra, entra en bucle infinito o descontrola la memoria no debe tumbar la ventana principal ni las máquinas virtuales en ejecución |
| **Cero dependencias de runtime externas** | El usuario no necesita instalar Node.js / Bun / Python / MSYS2 para usar cualquier nivel oficial de plugin |
| **Aislamiento del directorio de datos** | Los paquetes de plugins, los datos privados, los registros y los runtimes de terceros viven todos bajo `<DataRoot>` |
| **Cortafuegos de licencias** | El núcleo Apache-2.0 y los componentes GPL/LGPL solo colaboran mediante subprocesos independientes + comunicación por protocolo; prohibido el enlace estático o el acoplamiento dentro del proceso |
| **Regla de oro de escritura de configuración** | Para las máquinas virtuales gestionadas por `reims-ctl`, los plugins solo pueden enviar «intenciones», que el anfitrión escribe de forma unificada mediante `reims-ctl set`; terminantemente prohibido modificar `vm.toml` directamente |
| **Línea roja de confirmación humana** | La elevación UAC, reiniciar Windows, el asistente gráfico de instalación de macOS, etc., no ofrecen ningún permiso a los plugins; estos solo pueden pedir al anfitrión que muestre una confirmación |
| **Cero fuga de campos sensibles** | El número de serie, MLB, UUID, ROM y MAC no entran en ninguna superficie de datos legible por plugins; el contenido de diagnóstico aportado por plugins debe pasar por la desensibilización del anfitrión |
| **GUI y CLI de la misma fuente** | La gestión de plugins, el enrutado de controladores y la canalización de Hook viven en `internal/`; el escritorio y `reims-go <subcommand>` se comportan igual |

### 1.3 No objetivos

- No se usa el paquete nativo `plugin` de Go (no admite Windows y acopla fuertemente el compilador y las versiones de dependencias), ni se cargan DLL de terceros dentro del proceso.
- No se descompone el núcleo en un microkernel totalmente dinámico de «todo es un plugin»: la revisión de salud, la bandeja de instancia única, la ventana Wails y el enrutado CLI se mantienen compilados de forma estática.
- No se sustituyen los parches del motor de upstream con plugins, inyección de DLL o API Hook (ver §5.5).
- No se publica ningún paquete oficial de temas: salvo el claro/oscuro integrado no se ofrece ningún tema, pero la interfaz de extensión de temas se conserva completa (§5.1).
- No se aloja ni distribuye ningún archivo propietario de Apple; el mercado de plugins rechaza ese tipo de paquetes.

---

## 2. Sistemas de referencia y decisiones

| Dimensión | Magpie (anfitrión Go + anfitrión de plugins Bun) | DSH (Cordis «todo es un plugin») | Decisión de Reims-Go |
| :--- | :--- | :--- | :--- |
| Núcleo | Registro de plugins integrados en tiempo de compilación (`Requires/Provides/Apply/OnDispose`) + gestor de plugins de la comunidad; ambos se encuentran en los puntos de extensión | Microkernel DI mínimo, todas las funciones son plugins; activación automática cuando las dependencias están listas, desinstalación en cascada si faltan | Se toma de Magpie el **registro único con dos orígenes**; se toman de DSH los **efectos secundarios reversibles** y la activación guiada por dependencias; no se hace un microkernel totalmente dinámico |
| Aislamiento de ejecución | Por niveles de capacidad: JS dentro del proceso (ruta caliente de µs, sin E/S, límite de tiempo estricto) / subproceso Bun compartido / iframe en sandbox | Todo dentro del proceso con los mismos permisos; `node:vm` y los iframe del mismo origen se declaran explícitamente no fronteras de seguridad | Reims-Go **no tiene ruta caliente de microsegundos**, el beneficio de los scripts dentro del proceso no compensa el riesgo → todo el código de plugins se ejecuta fuera del proceso, y **cada plugin en su propio proceso** |
| Estrategia ante fallos | Cada punto de extensión declara explícitamente fail-open / fail-closed | Si un plugin opcional falla se continúa, si falla la lista obligatoria se sale; límites de error en celdas de UI | El contrato del punto de extensión declara el modo de distribución y la estrategia ante fallos |
| UI | iframe con `sandbox=allow-scripts` + `connect-src 'none'` + bridge + segunda validación en el servidor + variables de tema | Slot tipados (declarar es ocupar) + tokens de tema + validación SVG; la instancia compartida de React se rompe fácil al actualizar el anfitrión | Principalmente contribuciones declarativas renderizadas de forma nativa por el anfitrión; los paneles iframe son la vía de escape; no se comparten dependencias del frontend |
| Distribución | npm/git/local + rama de distribución de respaldo con sha512; índice remoto + copia integrada | Instalación transaccional (reversión por instantánea, comprobación de nombre y versión del paquete, comprobación previa de compatibilidad antes de descargar), recuperación en modo seguro; sin firma | Instalación transaccional + comprobación previa antes de descargar + SHA-256 + niveles de firma + índice remoto con respaldo integrado |
| Lecciones conocidas | Escrituras concurrentes del gestor de paquetes en Windows que se pierden; procesos huérfanos (hay que terminar por árbol de procesos); `Origin: null` que salta CORS; guardar una lista vacía borra todos los plugins; motor integrado sin límite de memoria | Un plugin dentro del proceso con una excepción no capturada tumba el anfitrión; reemplazar la configuración entera es incómodo | No se introduce gestor de paquetes; Job Object; validación estricta de Origin; archivo de estado con «si la lectura falla, error»; límite de memoria por proceso |

---

## 3. Arquitectura general

### 3.1 Un registro + ejecución por niveles

```mermaid
flowchart TB
    subgraph Exe["reims-go.exe (núcleo confiable)"]
        Reg["Registro de puntos de extensión\nResolución de dependencias · Efectos secundarios reversibles · Reconcile"]
        Builtin["Extensiones integradas (registro en tiempo de compilación)\nNúcleo: controlador reims · Tema predeterminado · Preparación de arranque · Compensación de compatibilidad\nOpcionales: puente anfitrión/máquina virtual · Portapapeles · Servicio de entrada · Guía de instalación en ventana · Tipos de runtime reims-vgpu"]
        Mgr["Gestor de plugins\nValidación de manifiestos · Instalación transaccional · Estado · Modo seguro"]
        Broker["Proxy de la Host API\nComprobación de permisos · Ocultación de datos · Límites de uso · Auditoría"]
        Sup["Supervisor de procesos\nJob Object · Espera creciente al reiniciar · Comprobaciones de salud"]
        Asset["Enrutado de recursos de plugins\nCSP · Validación de rutas · Validación de Origin"]
    end
    subgraph L1["L1 Capa declarativa (solo datos)"]
        D1["Temas · Iconos · Idiomas · Plantillas de máquina virtual · Fuentes de runtime · Hooks de reglas"]
    end
    subgraph RT["Paquetes de runtime (binarios nativos)"]
        R1["Solo lo invoca el controlador como subproceso"]
    end
    subgraph L2["L2 Anfitrión de scripts (reservado)"]
        S1["Proceso de subcomando oculto de reims-go\nMotor JS integrado · Límites de memoria/CPU por proceso"]
    end
    subgraph L3["L3 Sidecar (exe en cualquier lenguaje)"]
        X1["Controlador Linux · Hooks de código · Comandos · Recopilación de diagnóstico"]
    end
    subgraph L4["L4 UI"]
        U1["Contribuciones declarativas (renderizado nativo) · Paneles iframe en sandbox (posterior)"]
    end
    Builtin --> Reg
    Mgr --> Reg
    L1 --> Mgr
    RT --> Mgr
    L2 & L3 <-->|"JSON-RPC 2.0 / stdio"| Sup --> Broker --> Reg
    L4 <-->|"bridge"| Asset --> Broker
```

| Nivel | Mecanismo de ejecución | Aislamiento | Restricciones que el anfitrión puede imponer | Plugins típicos |
| :--- | :--- | :--- | :--- | :--- |
| **Builtin** | Código Go, registrado en tiempo de compilación en el mismo registro | De confianza | Todas | Controlador reims, puente anfitrión–máquina virtual, compensaciones de compatibilidad, tema predeterminado |
| **L1 capa declarativa** | JSON + recursos estáticos, analizados por el anfitrión | Sin código | Todas (lista blanca de Schema) | Temas, iconos, idiomas, plantillas de máquina virtual, fuentes de runtime, Hook de reglas |
| **Paquete de runtime** | Binario nativo, **solo lo invoca el controlador como subproceso**, no registra puntos de extensión por sí mismo | A nivel de proceso | Origen, hash, firma | Variantes de `reims-vgpu`, QEMU/OVMF para Linux |
| **L2 anfitrión de scripts (reservado)** | Proceso independiente lanzado por `reims-go.exe` como subcomando oculto, con un motor JS puro en Go integrado que ejecuta scripts de un solo archivo; sin capacidad de archivos/red, solo la API inyectada por el anfitrión | A nivel de proceso + sandbox del motor | Todas; Job Object limita memoria y CPU | Hook ligeros, reglas de revisión de salud, alertas de registros |
| **L3 Sidecar** | exe independiente, un proceso por plugin, JSON-RPC 2.0 bidireccional | A nivel de proceso; **los permisos del sistema operativo son los del usuario actual** | Solo la superficie de acceso a la Host API | Controlador Linux, Hook de código, comandos CLI, recopilación de diagnóstico |
| **L4 UI** | Contribuciones declarativas renderizadas por los componentes nativos del anfitrión; la interacción compleja usa iframe en sandbox | Fuerte | Todas | Formularios propios del controlador, elementos de menú, tarjetas de estado, paneles personalizados |

**Posicionamiento de L2**: los Hook ocurren en el ciclo de vida de la máquina virtual, a escala de segundos; no existe una ruta caliente de microsegundos como la de Magpie, así que el motor de scripts no se integra en el proceso principal. Si surge la necesidad real de «baja confianza + necesita lógica», se reutiliza el mismo `reims-go.exe` lanzando el proceso anfitrión de scripts como subcomando oculto: no añade artefactos de distribución, no exige al usuario instalar un runtime, y obtiene aislamiento ante cierres a nivel de proceso y el límite de memoria de Job Object (el motor JS puro en Go no tiene límite de heap propio). Hasta entonces, los Hook de reglas L1 y los Sidecar L3 cubren la necesidad.

**Paquetes todo en uno**: un plugin puede declarar varias capacidades a la vez en `contributes`; por ejemplo, un plugin de Linux puede ofrecer a la vez un controlador L3, una fuente de runtime, Hook de reglas y el Schema del asistente de creación.

### 3.2 Primero se convierten en plugins las funciones integradas

Los puntos de extensión los usan primero las funciones integradas antes de abrirse al exterior. Las funciones integradas se dividen en dos clases; el criterio es si, cuando el usuario la apaga, «pierde una función» o «se rompe una función existente»:

- **Núcleo** `builtin.core`: la parte sin la cual Reims-Go no puede ejecutar máquinas virtuales macOS, incluido el controlador reims (el id del controlador sigue siendo `builtin.driver.reims-macos`), el tema predeterminado (el id del tema sigue siendo `builtin.theme.default`), la preparación de arranque (disco auxiliar sin conexión, conmutación de arranque a Recuperación, repetición del idioma de arranque) y las compensaciones de compatibilidad del anfitrión (degradación WHPX, reinicio en frío de Win10). Es un **plugin del sistema**: siempre activo, no se puede desactivar ni desinstalar, la página de plugins lo muestra como una fila «siempre activo» y no participa en la comprobación de «en uso». Las dos compensaciones de compatibilidad se mantienen como ajustes a nivel de aplicación del núcleo, solo para diagnóstico. La preparación de arranque se ejecuta en un orden fijo dentro del mismo manejador `vm.beforeStart`; la repetición del idioma de arranque debe ir después de la conmutación de Recuperación (que puede reconstruir OpenCore).
- **Extensiones integradas opcionales**: el servicio de transporte de Guest Tools, la sincronización del portapapeles, el servicio de entrada del anfitrión y la guía de instalación en la ventana de la máquina virtual. Se registran en el mismo registro, se pueden activar/desactivar de forma independiente, al desactivarse no dejan residuos y la desactivación detiene de verdad (ningún otro llamante las vuelve a arrancar). El primer ejemplo es la sincronización del portapapeles, activada por defecto (ver §5.4).

El núcleo proviene de la fusión de siete plugins integrados que antes estaban separados (`builtin.RetiredIDs`). Al arrancar se borran de `state.json` los registros de esos ID antiguos, y las compensaciones de compatibilidad que estuvieran apagadas se convierten en los ajustes del núcleo correspondientes; al arrancar una máquina virtual, los fragmentos del libro de atribución de parámetros que estaban a nombre de los ID antiguos se traspasan al núcleo y se siguen usando, en lugar de tratarse como residuos de un plugin desinstalado y eliminarse.

---

## 4. Mecanismos del núcleo

### 4.1 Registro y efectos secundarios reversibles

- Cada plugin activado (incluidos los integrados) tiene un ámbito; toda acción de registro (ofrecer un servicio, contribuir a un punto de extensión, suscribirse a eventos, servicios en segundo plano, hooks de Win32, monitores QMP) registra una función de liberación; al desactivar, desinstalar o actualizar se **libera en orden inverso**, y si la activación falla a mitad se revierte lo ya registrado.
- Los plugins declaran `requires` / `provides` (nombre del servicio + rango de versiones). Reconcile primero cierra y luego abre: primero libera los plugins que ya no se necesitan y los que dependen de sus servicios, y después activa hasta el punto fijo según las dependencias. Los estados son `off / pending / active / degraded / failed`.
- **En uso no se puede retirar**: un controlador al que aún pertenecen máquinas virtuales, o un runtime que aún usan máquinas virtuales, no se puede desactivar ni desinstalar; si la consulta de uso falla se trata como «en uso».
- Las extensiones integradas comprueban compatibilidad mediante la versión de `pluginApi`; un panic en la activación se convierte en `failed` y se revierte.

### 4.2 Catálogo de puntos de extensión

| Punto de extensión | Nivel de origen | Cardinalidad | Estrategia ante fallos |
| :--- | :--- | :--- | :--- |
| `themes` (tokens, esquemas de color, fuentes, iconos, fondos, sonidos de aviso, hojas de estilo, decoración por estado) | Builtin · L1 | Por id; solo un paquete de temas activo a la vez | Vuelve al tema predeterminado integrado |
| `uiScripts` (scripts de temas interactivos) | Script de confianza en la ventana principal | Con su paquete de temas | Si una función falla solo se desactiva esa función; si falla todo, vuelve al tema sin scripts |
| `locales` (paquete de idioma declarativo: `files` por dominio, fuente `.woff2` opcional dentro del paquete, `pluginOverrides` para sobrescribir traducciones entre plugins) | Builtin · L1 (JSON puro + WOFF2, sin permisos peligrosos) | Se fusiona por idioma BCP-47 y nivel de confianza, cubriendo GUI, capas flotantes Win32, bandeja y CLI | Las entradas ausentes vuelven a los idiomas integrados por la cadena `fallback` de saltos limitados; una plantilla defectuosa individual vuelve atrás automáticamente sin tumbar el anfitrión |
| `inputFilters` | Builtin · L1 (solo reglas declarativas) | Lista ordenada | Una regla no válida se ignora; si el servicio de entrada del anfitrión falla, se desinstala el hook y se deja pasar la entrada original |
| `vmTemplates` | Builtin · L1 | Lista | Se salta el elemento no válido |
| `runtimeSources` | Builtin · L1 | Lista | Se salta esa fuente y se vuelve a otras |
| `runtimeKinds` / `runtimes` | Builtin · paquete de runtime | Por tipo | No se activa; las máquinas virtuales relacionadas avisan de que el runtime no está disponible |
| `guestDrivers` | Builtin · L3 | Por id | Las máquinas virtuales de ese controlador se marcan «controlador no disponible»; las demás no se ven afectadas |
| `hooks` | Builtin · L1 · L2 · L3 | Lista ordenada | Según el modo del evento (§4.3) |
| `commands` | Builtin · L2 · L3 | Por id | Error y aviso |
| `menus` / `vmCards` / `settingsPages` / `statusItems` | Declarativo | Lista, con límite de cantidad | Se oculta ese elemento |
| `panels` | L4 iframe | Ranuras limitadas | Marcador de error + reintentar |
| `diagnostics` | Builtin · L3 | Lista | Se salta; la salida se desensibiliza obligatoriamente |

Las ranuras de UI usan «declarar es ocupar»: el anfitrión predefine `vm.toolbar`, `vm.card` y `settings.plugin`, y añadirá después según necesidades reales `sidebar.footer`, `statusbar.right` y `create.source`; los plugins solo pueden contribuir a ranuras ya declaradas.

### 4.3 Eventos Hook y modos de distribución

El modo de distribución y la estrategia ante fallos forman parte del contrato del evento:

| Evento | Dónde se dispara | Modo | Límite de tiempo | Estrategia ante fallos |
| :--- | :--- | :--- | :--- | :--- |
| `host.preflight` | Al terminar la revisión de salud | Recopilación: añade sugerencias de optimización/avisos | 500 ms | Se descarta el resultado de ese plugin |
| `vm.beforeCreate` | Tras pasar la validación, antes de crear | Intercepción: error de validación o parche de valores predeterminados | 2 s | El parche se descarta y se deja pasar |
| `vm.afterCreate` | Tras crear con éxito | Observación | Asíncrono 30 s | Solo se registra |
| `vm.beforeStart` | Fase de preparación de arranque | Intercepción: devuelve la intención de arranque (§4.4) | 2 s por plugin, 10 s la cadena | La intención se descarta y se deja pasar; solo pueden bloquear los guardianes que declaren `blocking` y el usuario haya activado |
| `vm.afterStart` | Tras obtener PID / QMP / puerto SSH | Observación: registra monitores en segundo plano, notificaciones | Asíncrono | Solo se registra |
| `vm.beforeStop` / `vm.afterStop` / `vm.deleted` | Antes/después de apagar/eliminar | Observación | Asíncrono | Solo se registra |
| `log.onLine` | Una línea de registro de la máquina virtual entra en el monitor | Observación: hitos, alertas, sugerencias de reparación | Entrega por lotes; al agotar el tiempo se descarta | Con contrapresión se descarta; nunca bloquea el registro |
| `command.invoke` | Clic en un menú o llamada CLI | Solicitud/respuesta | 30 s | Error |

Los manejadores de un mismo evento se ejecutan en orden «integrados → orden del usuario»; un plugin que agota el tiempo o lanza excepciones de forma continua hasta el umbral se degrada automáticamente a `degraded` y la página de plugins muestra el motivo, sin bloquear el arranque ni la parada de la máquina virtual.

### 4.4 Intención de arranque y libro de atribución de parámetros

Los manejadores de `vm.beforeStart` no pueden llamar directamente a `reims-ctl`; solo pueden devolver una intención de arranque:

| Elemento de la intención | Restricción |
| :--- | :--- |
| Fragmentos de parámetros QEMU | Con atribución (id del plugin); solo se permiten las familias de opciones de la lista blanca del anfitrión; si varias partes fijan la misma opción, se toma una por prioridad y se avisa |
| Variables de entorno del subproceso | Solo el prefijo del espacio de nombres del plugin, o variables de la lista blanca del anfitrión |
| Comprobaciones previas | Avisos en lenguaje humano o motivos de bloqueo |
| Acciones tras el arranque | Acciones controladas ejecutadas por el anfitrión (abrir redirección de puertos, registrar monitores, etc.) |

Tras fusionar todas las intenciones, el anfitrión escribe **una sola vez** mediante `reims-ctl set --extra-args` en las máquinas virtuales gestionadas por `reims-ctl`, y mantiene en el directorio de la máquina virtual un **libro de atribución de parámetros** que registra la atribución de cada fragmento. Al desactivar o desinstalar un plugin, sus fragmentos se retiran con precisión según el libro; el enfoque actual de escribir un par de funciones de fusión/retirada por función (disco auxiliar sin conexión, Guest Tools, `kernel-irqchip=off`, canal QMP de reinicio en frío de Win10) se migra de forma unificada sobre el libro. Los `--extra-args` escritos a mano por el usuario en «Avanzado» no pertenecen a ningún plugin y nunca se retiran automáticamente.

---

## 5. Diseño específico de las cuatro clases de plugins

### 5.1 Temas y personalización (el anfitrión solo ofrece la interfaz)

Salvo el claro/oscuro integrado, Reims-Go no publica paquetes de temas, pero la interfaz de extensión de temas está diseñada para albergar temas complejos del nivel de dsh-claude-style. La práctica de ese tema en DSH demuestra que, sin un contrato estable del anfitrión, un tema solo puede apoyarse en nombres de clase con hash, construir su propio bus de observación de página y su canalización de fotogramas, y escribir capas de sobrescritura según la estructura: al cambiar de versión el anfitrión deja de funcionar, y el rendimiento de coincidencia de estilos también se resiente. Reims-Go ofrece esos contratos activamente desde el anfitrión.

**Contrato de UI (`uiApi`, versionado junto a `pluginApi`; la compilación del frontend genera `ui-contract.json` para que los autores de temas lo validen)**

| Contrato | Contenido |
| :--- | :--- |
| Tokens de diseño | Fuente única (los datos de tokens generan a la vez las variables CSS y las constantes del frontend), cubriendo color, tipografía, forma, sombra, duración y suavizado de animación, y niveles; el nivel de animación (incluido el «reducir movimiento» del sistema) se resuelve en un solo sitio como atributo del documento, y estilos y scripts leen el mismo valor |
| Componentes | Las zonas y controles clave llevan nombres de clase de componente estables (como `rg-p-sidebar`, `rg-p-vm-header`, `rg-p-statusbar`), un nombre de clase independiente por componente para facilitar que el navegador agrupe la coincidencia por clase; los selectores del tema solo pueden usar componentes, atributos de estado y tokens, sin depender de clases internas ni de textos de la interfaz |
| Atributos de estado | Estado de solo lectura en el documento y las zonas: apariencia, vista actual, estado visible de la máquina virtual, estado ocupado, si hay errores, barra lateral plegada |
| Anclas de ranura | Puntos de montaje para decoración y contenido de extensión (como la parte inferior de la barra lateral, las cuatro esquinas de la vista previa de la máquina virtual, la barra de estado, la zona de estado vacío) |

Renombrar o eliminar componentes, atributos de estado y tokens dentro del contrato es un cambio de versión mayor de `uiApi`; la compilación del frontend comprueba que cada componente del contrato sigue siendo emitido por algún componente.

**Tres niveles de capacidad de tema**

| Nivel | Capacidad | Capa y confianza | Necesidades típicas de un tema complejo |
| :--- | :--- | :--- | :--- |
| **Tema de tokens** | Conjunto de esquemas de color: unos pocos colores semilla + reglas declarativas de derivación (desplazamientos de luminosidad, croma y opacidad sobre la semilla según apariencia clara/oscura) generan toda la escala de superficies/textos/bordes; el usuario cambia la semilla en el editor que ofrece el anfitrión y crea/copia/renombra/elimina esquemas. Fuentes (fuentes del paquete o del directorio de fuentes del usuario), sustitución de iconos y marcas, fondos, sonidos de aviso configurables por evento | L1, validado por el anfitrión | Varios preajustes de color y gestión de esquemas, fuentes propias, marcas, sonidos de aviso |
| **Tema de estilos** | Hoja de estilos orientada al contrato de componentes (el anfitrión fija el orden de capas con `@layer`: base → tema → usuario); decoración declarativa por estado (cambia sprites/fotogramas de animación según expresiones de estado, anclada a ranuras, como una mascota que cambia con el arranque/parada de la máquina virtual y el progreso de las tareas) | L1, validado y limpiado por el anfitrión | Estilos de marco de ventana/barra lateral/tipografía, mascota animada por estado |
| **Tema interactivo** | Script de UI de confianza que se ejecuta en la ventana principal, solo a través del SDK de UI del anfitrión | Confianza alta (`ui:script`) | Mejoras de interacción como desplazamiento, plegado, vista previa al pasar el cursor |

**SDK de UI** (la única interfaz admitida para los temas interactivos):

- Ciclo de vida: el script del tema exporta una función de carga; todas las suscripciones, temporizadores y montajes registran funciones de liberación; al cambiar o desactivar el tema se desmonta en orden inverso, y si una función lanza un error no afecta a las demás.
- Suscripción de estado de solo lectura: resúmenes no sensibles de la máquina virtual, progreso de tareas, vista actual, apariencia; no ofrece rutas sin procesar ni campos sensibles.
- Bus de observación de página, canalización de lectura/escritura por fotograma y consulta por componente proporcionados por el anfitrión: el tema no construye observadores de nodos propios ni consulta el documento entero.
- Montaje en ranuras: montaje DOM independiente del framework, sin compartir la instancia de React del anfitrión, para evitar roturas al actualizar las dependencias del anfitrión.
- Acciones restringidas: solo acciones de interfaz no destructivas (plegar la barra lateral, abrir los ajustes, traer al frente la ventana de la máquina virtual, etc.); arrancar, parar, eliminar y escribir configuración no están en el SDK.
- Ajustes del tema: definidos por el Schema de `settings`; el anfitrión renderiza la página de ajustes.

**Límites**:

- Un script en el mismo entorno JS de la ventana principal no es una frontera de seguridad (puede manipular el DOM), así que los temas interactivos se tratan como de confianza alta: requieren el permiso `ui:script` y confirmación explícita, y el nivel `community` no puede activarlos por defecto; antes de cargar el script del tema, el anfitrión retira el objeto global enlazado por Wails, y el SDK es la única interfaz admitida.
- Limpieza de estilos: prohibidos `url()` externos e `@import` remotos; los recursos solo pueden referenciar archivos del manifiesto del paquete; los atributos de usabilidad como la zona de arrastre de la ventana, el anillo de foco y el área mínima de clic los conserva el anfitrión en una capa superior y el tema no los sobrescribe.
- Solo un paquete de temas activo a la vez; al cambiar, primero se desactiva el tema antiguo y luego se carga el nuevo; el modo seguro siempre vuelve al tema integrado.
- Antes del primer fotograma se insertan en línea los tokens del tema actual para evitar parpadeos; la barra de título de la ventana sin bordes la dibuja el frontend y puede cambiar con el tema.
- El tema solo cambia la presentación visual y de interacción; no cambia los textos, la jerarquía de la información ni los puntos de entrada de las acciones (las restricciones de acción principal y acción destructiva de [`design-guidelines.md`](design-guidelines.md) las garantiza el anfitrión).
- Los temas que necesiten leer/escribir archivos del usuario o un servicio residente se implementan con un Sidecar L3 en el mismo paquete.
- Soporte de desarrollo: `reims-go plugin link` enlaza un directorio local con recarga en caliente; `reims-go plugin doctor` valida que los estilos solo usen componentes, atributos de estado y tokens del contrato.

### 5.2 Runtime (tipos de runtime + paquetes de runtime)

- `internal/runtime` pasa de un único `reims-vgpu` a un **registro de tipos de runtime**: tipo integrado `reims-vgpu`; los plugins pueden ofrecer tipos nuevos (como QEMU + OVMF de upstream) o compilaciones de la comunidad del mismo tipo.
- El `manifest.json` del runtime añade sobre el schema 2: `kind`; `runtime_api` (versión del contrato de línea de comandos del que depende el controlador, incluidos el conjunto de subcomandos de `reims-ctl` y el formato de salida); `capabilities` (identificadores de parches y funciones, en sustitución de la comprobación por subcadenas en el nombre del parche).
- El controlador declara el tipo de runtime que necesita y el rango de `runtime_api`; si es incompatible se prohíbe el arranque y se muestra un aviso en lenguaje humano.
- La disposición existente `runtimes/<commit>/` se mantiene y se trata como el tipo `reims-vgpu`; los tipos nuevos se instalan en `runtimes/<kind>/<version>/`, evitando migrar los datos existentes.
- Se reutilizan la descarga existente, la reanudación, la validación estricta de `SHA256SUMS.txt`, la extracción atómica y el cambio entre versiones; los runtimes de terceros no entran en el canal oficial `stable`, y antes de instalar se muestran el origen, la licencia y la lista de parches, exigiendo el paquete de código fuente correspondiente (la obligación GPL la asume el distribuidor y la revisa el mercado).

### 5.3 Máquinas virtuales que no son macOS (controladores invitados, L3)

**Abstracción del controlador**: hoy `internal/app`, `internal/vmstart` e `internal/cli` dependen directamente de los tipos concretos de `internal/driver/reims`. Tras la abstracción:

| Capa | Contenido |
| :--- | :--- |
| Modelo genérico de máquina virtual | Id del controlador + nombre, estado (`stopped / running / broken` y estados de transición), resumen de CPU / memoria / disco, directorio, bits de capacidad |
| Datos propios del controlador | Campos de extensión opacos + el JSON Schema de creación/ajustes que ofrece el controlador (renderizado de forma nativa por el anfitrión, con indicación de cuándo surte efecto) |
| Bits de capacidad | `snapshot`, `cow_clone`, `resize`, `qmp`, `ssh`, `guest_tools`, `affinity`, `opencore`, `recovery`, `cloud_init`, `uefi_iso`, etc.; la UI y la CLI muestran u ocultan acciones según los bits de capacidad |
| Acciones del controlador | `List / Show / ValidateCreate / Create / ValidateSet / Set / Start / Stop / Delete`, y opcionalmente instantáneas, derivación, ampliación y el genérico `InvokeAction` |

- **Propiedad de la máquina virtual**: el archivo marcador `.reims-go-driver` dentro del directorio de la máquina virtual registra el id del controlador; las máquinas virtuales existentes sin marcador pertenecen a `builtin.driver.reims-macos`, y la migración de datos les añade el marcador ([architecture.md](architecture.md) §4.7). Una máquina virtual con marcador sigue apareciendo como «controlador no disponible» cuando su controlador está ausente. Cuando un controlador se traslada a otro plugin y su id cambia (los plugins del mercado no pueden usar el prefijo `builtin.`), se registra en `driver.RenamedDriverIDs` la correspondencia del id antiguo al nuevo; el archivo marcador no se reescribe, y tras una degradación la versión antigua sigue reconociéndolo. La CLI añade `vm create --driver <id>`; el resto de subcomandos `vm` se enrutan automáticamente según la propiedad.
- **Servicios compartidos del anfitrión** (el controlador los reutiliza mediante llamadas inversas): informe de revisión de salud, comprobación previa de memoria comprometida, afinidad de núcleos grandes/pequeños, captura de pantalla y escritura de teclas por QMP, miniaturas, registro en Guest Tools, supervisión de salida del proceso, progreso de tareas, canal de registros, menú de la bandeja.
- **El proceso de la máquina virtual lo gestiona el anfitrión**: el controlador no lanza QEMU directamente, sino que pide al anfitrión que lo arranque en su nombre y devuelva el PID. Así el proceso de la máquina virtual no se retira junto con el Job Object del proceso del controlador (un cierre o reinicio del controlador no mata la máquina virtual por error), y la afinidad de núcleos, la supervisión de salida y la compensación de reinicio en frío se implementan una sola vez en el anfitrión.
- **Escritura de configuración**: la regla de oro de `reims-ctl set` restringe las máquinas virtuales gestionadas por reims; el controlador Linux gestiona sus propios archivos de configuración, y tampoco se permite que la UI concatene líneas de comandos sin procesar.
- **Dificultades propias del controlador Linux**: reutilización del arranque directo con WHPX y de la compensación de reinicio en frío de Win10; ruta de visualización (ventana QEMU o virtio-gpu, aceleración 3D **por verificar**); generación de la semilla cloud-init; descarga y validación de imágenes de distribuciones; agente invitado (qemu-guest-agent o la versión Linux de Guest Tools). Si el `reims-ctl` de upstream admite invitados que no son macOS está **por verificar**; si en el futuro lo admite, el controlador Linux puede degradarse a una envoltura fina suya.
- El controlador oficial de Linux se entrega como plugin de primera parte en un repositorio independiente, para validar la abstracción del controlador; el programa principal no escribe código especial para él.

### 5.4 Hook y automatización

- **Hook de reglas L1**: reglas declarativas de condición + acción; las condiciones solo pueden referenciar hechos definidos por el anfitrión (versión de Windows, GPU, controlador, bits de capacidad, capacidades del runtime), y las acciones solo pueden producir las intenciones de §4.4 o acciones controladas; no es Turing completo. Cubre la mayoría de escenarios como «añadir parámetros bajo cierta condición del anfitrión» o «abrir un terminal SSH tras el arranque».
- **Hook de código L3**: el Sidecar se suscribe a eventos y surte efecto por el mismo canal de intenciones; `log.onLine` se entrega por lotes.
- **Hook de scripts L2**: reservado; condiciones de activación en §3.1.

#### Primeros plugins de ejemplo

| Ejemplo | Forma | Por defecto | Mecanismos que demuestra |
| :--- | :--- | :--- | :--- |
| **Sincronización del portapapeles** `builtin.bridge.clipboard` | Extensión Go integrada | Activado | Dependencias entre servicios (depende del servicio de transporte de Guest Tools), activación/desactivación en caliente y desmontaje completo, ajustes por máquina virtual con efecto inmediato, negociación de funciones entre anfitrión y máquina virtual, privacidad (el contenido no entra en los registros) |

**Sincronización del portapapeles**

- División de Guest Tools: la autenticación HTTP en loopback, el agente invitado, el disco auxiliar `REIMSTOOLS` y el registro de la máquina virtual forman el «servicio de transporte de Guest Tools» integrado, que ofrece registro de rutas y negociación de funciones con la máquina virtual; el portapapeles, la carpeta compartida, el recurso compartido de solo lectura por letra de unidad, mantener despierto y la entrada de texto son extensiones de función sobre él, y el portapapeles es la primera en salir.
- Al activarse registra la ruta del portapapeles en el servicio de transporte y arranca la supervisión del portapapeles del anfitrión; al desactivarse, ambas se liberan con el ámbito; el agente invitado, al saber por la interfaz de configuración que la función está apagada, deja de sondear, y las versiones antiguas del agente que pidan una ruta ya cerrada reciben una respuesta clara de «función desactivada» y retroceden.
- Ajustes: interruptor global + sobrescritura por máquina virtual; dirección (bidireccional / solo del anfitrión a la máquina virtual / solo de la máquina virtual al anfitrión); si se sincronizan imágenes y el límite de tamaño; todo con efecto inmediato.
- `vm.card` muestra el estado de la conexión; el paquete de diagnóstico solo registra conteos y errores, nunca el contenido del portapapeles.

#### Resto de extensiones integradas (migradas desde módulos existentes)

| Extensión integrada | Módulo existente correspondiente | Puntos de extensión que usa |
| :--- | :--- | :--- |
| `builtin.bridge.guest-tools` | `internal/guesttools`, `guesttools_flow.go` | Ofrece el servicio de transporte + `vm.beforeStart` (inyecta parámetros y variables de entorno del puente) + `vm.afterStart` + `vm.card`; la carpeta compartida, el recurso compartido por letra de unidad y mantener despierto se separan gradualmente como extensiones de función |
| `builtin.input` | `host/ime_hook_windows.go` | Ofrece el servicio de entrada e `inputFilters`; el puente IME es una función sobre él, y al desactivarse se desinstala el hilo del hook |
| `builtin.install-guide` | `internal/installguide`, `internal/app/install_guide.go` | Ofrece el servicio `ui.install-guide` + hooks de observación `vm.afterStop` / `vm.deleted`; muestra la guía de instalación y recuperación flotando sobre la ventana de la máquina virtual, y al desactivarse cierra de inmediato todas las capas flotantes y vuelve a la tarjeta de Recuperación de la interfaz principal |
| `builtin.core` (plugin del sistema) | `driver/reims_adapter.go`, los pasos de `vmstart.Prepare`, la supervisión de reinicio en frío de `app.go` | `guestDrivers` + `themes` + `host.preflight` + un `vm.beforeStart` que ejecuta en orden toda la preparación de arranque (disco auxiliar sin conexión → arranque a Recuperación → idioma de arranque → degradación WHPX → reinicio en frío de Win10) + `vm.afterStart` / `vm.afterStop` (supervisión de reinicio en frío); ajustes `whpx_fallback`, `win10_cold_reboot` |

### 5.5 Frontera con la cola de parches de upstream

| Categoría | Pertenece a | Principio |
| :--- | :--- | :--- |
| Reparaciones internas del motor y de la capa Hypervisor (compatibilidad WHPX, corrutinas, archivos de bloqueo de compilación, etc.) | [Código fuente del runtime y parches](https://github.com/yxc0915/reims-vgpu/blob/master/packaging/windows-runtime/patches/README.md) (tiempo de compilación) | Un plugin externo no puede sustituirlas de forma equivalente; la reparación la mantiene el repositorio del runtime |
| Intercepción del bucle de mensajes dentro de la ventana (como los mensajes de caracteres dentro de la ventana SDL) | `patches/`, con compensación parcial del lado del anfitrión | La intercepción entre procesos requiere inyección de DLL, con alto riesgo de falsos positivos de los antivirus; no se convierte en plugin |
| Soluciones alternativas, compensaciones de respaldo y puentes anfitrión–máquina virtual del lado del anfitrión | Extensiones integradas (§5.4) | Degradación suave cuando al runtime le falta el parche correspondiente; se decide según las `capabilities` del runtime |

---

## 6. Paquete y manifiesto del plugin

### 6.1 Formato del paquete y directorios

- El paquete del plugin es un archivo zip cuya raíz contiene `plugin.json`, `SHA256SUMS` y una firma opcional (ed25519, la firma cubre `SHA256SUMS`).

| Ruta (dentro de `<DataRoot>/plugins/`) | Uso |
| :--- | :--- |
| `state.json` | Estado de activación, fijación de versión, instantánea de permisos aprobados, preferencias ante conflictos; la escritura usa archivo temporal + rename + `.bak`; **si la lectura falla se informa del error, nunca se trata como tabla vacía** |
| `pkgs/<id>/<version>/` | Cuerpo del paquete extraído, de solo lectura; varias versiones coexisten y la reversión es un cambio de puntero |
| `data/<id>/` | Directorio privado escribible del plugin, que es también el directorio de trabajo del Sidecar |
| `logs/<id>.log` | stderr del plugin y registro de auditoría del anfitrión, con rotación limitada |
| `index-cache.json` | Caché del índice del mercado (además hay una copia de respaldo integrada) |

### 6.2 Campos del manifiesto (`plugin.json`)

| Campo | Descripción |
| :--- | :--- |
| `schema` | Versión del formato del manifiesto |
| `id` / `version` | Id en dominio inverso; SemVer |
| `name` / `description` | Texto localizado en varios idiomas (integrados `zh-CN` / `en-US` y cualquier clave de extensión BCP-47), **legible sin ejecutar código del plugin** |
| `l10n` | Directorio opcional de tablas de palabras privadas dentro del paquete (como `"locales"`), que guarda `<locale>.json` para la propia UI del plugin, los paneles iframe y el Sidecar; un paquete de idioma independiente puede, mediante `pluginOverrides`, complementar o sobrescribir desde fuera los campos del manifiesto y las entradas privadas de cualquier plugin de terceros |
| `publisher` / `license` / `homepage` | Origen y licencia, base de la revisión del mercado |
| `engines` | Rango de versiones de `reims-go` y rango de `pluginApi`, **comprobación previa antes de descargar** |
| `platforms` | Como `windows-x64` |
| `entry` | Ejecutable Sidecar, archivo de script, directorio raíz del HTML del panel; el nivel se deduce del contenido, no se confía en lo declarado |
| `contributes` | Contribuciones a cada punto de extensión (§4.2) |
| `requires` / `provides` | Dependencias de servicios y runtimes, servicios ofrecidos |
| `permissions` | Capacidades de la Host API (§7.1) |
| `activation` | `onStartup` / `onVMEvent` / `onCommand` / `onPanel`; activación perezosa por defecto |
| `settings` | JSON Schema; extensiones anotadas `x-secret` (no se muestra ni entra en registros), `x-effect` (efecto inmediato / efecto en el próximo arranque) y `x-scope` (`app` global / `vm` por máquina virtual; este último se renderiza en el grupo correspondiente de los ajustes de la máquina virtual) |
| `defaultEnabled` | Estado de activación por defecto al instalar o en el primer arranque; solo las extensiones integradas y los plugins que acompañan al programa principal pueden tener `true` |
| `provenance` | **Obligatorio en paquetes de runtime**: repositorio upstream y commit, lista de parches y hashes, nombre del archivo del paquete de código fuente |

---

## 7. Permisos, confianza y límites de seguridad

### 7.1 Niveles de permiso

| Nivel | Permisos | Aprobación |
| :--- | :--- | :--- |
| **Bajo** | `vm:read` (modelo genérico, sin campos sensibles), `ui:notify`, `task:progress`, `fs:plugin_data`, `log:read` | Al activar se muestra la descripción |
| **Medio** | `vm:intent`, `runtime:source`, `net:<origin>` (emitido a través del proxy del anfitrión), `ui:slot`, `input:filter` (declara reglas de filtrado de entrada) | Confirmación elemento a elemento en la primera activación |
| **Alto** | `driver:vm`, `runtime:provider`, `process:spawn`, `vm:control`, `qmp:write`, `fs:vm_dir`, `fs:shared`, `host:clipboard`, `ui:script` | Aviso fuerte (muestra la ruta del ejecutable o script, SHA-256, editor, licencia) y casilla explícita; al actualizar, si aparecen permisos peligrosos nuevos se pausa y se exige reaprobación |
| **Inexistente** | Lectura de campos sensibles, elevación UAC, reiniciar Windows, escritura directa de `vm.toml` | El plugin solo puede pedir al anfitrión que inicie el flujo de confirmación humana |

### 7.2 Límites de confianza declarados con veracidad

- Los permisos de L1, L2 y L4 los impone el anfitrión. **L3 es código nativo, sin restricción posible a nivel del sistema operativo**; los permisos solo limitan su acceso a la Host API; al instalar y activar un plugin L3 se informa claramente de que «este plugin puede ejecutar cualquier operación con la identidad de tu cuenta».
- Niveles de confianza: `official`, `verified`, `community`, `dev` (enlace local, requiere activar el modo de desarrollador). `official` / `verified` tienen dos orígenes: uno, que la firma ed25519 del paquete coincida con la clave integrada; otro, que el paquete se haya instalado desde el índice del mercado propio del proyecto, obtenido en esta sesión por HTTPS desde la dirección integrada (no una caché caducada), y que el SHA-256 del paquete coincida con la entrada del índice, en cuyo caso se hereda el nivel marcado en el índice. Un índice de terceros al que apunte `REIMS_GO_PLUGIN_MARKET_URL` no puede garantizar confianza, y sus entradas se muestran siempre como `community` en el mercado. En el resto de casos es `community` (solo hash).
- El nivel de confianza solo sirve para identificar el origen y no exime de ninguna comprobación: todos los paquetes instalados (incluidos los `official`) pasan por el mismo análisis estático de seguridad, la aprobación de permisos peligrosos y la confirmación del hash del ejecutable L3; solo los plugins integrados y los que acompañan al programa principal están preaprobados.
- Ejecutar el Sidecar con AppContainer o nivel de integridad bajo se evaluará como mejora posterior.

### 7.3 Seguridad de la UI y de las interfaces locales

- Los recursos del plugin se sirven por una ruta independiente del AssetServer de Wails, con un token generado aleatoriamente en cada ejecución en la ruta, validación contra el recorrido de directorios, y cabeceras `X-Content-Type-Options: nosniff` y CSP; en SVG se prohíben siempre los scripts.
- Paneles iframe (posteriores): `sandbox="allow-scripts"`, `connect-src 'none'`; el bridge solo responde a mensajes cuya ventana de origen sea su propio iframe, y toda lectura se vuelve a validar en el lado Go según `permissions` y se limita en frecuencia; los tokens de tema se entregan por el bridge.
- Las interfaces HTTP locales del anfitrión (como Guest Tools) rechazan `Origin: null`, las peticiones entre sitios y las peticiones con `Sec-Fetch-Dest: iframe`, para evitar que un iframe en sandbox o una página web externa las invoquen por la puerta de atrás.

---

## 8. Supervisión de procesos y protocolo de comunicación

- **Protocolo**: JSON-RPC 2.0 bidireccional por stdin/stdout, con tramas `Content-Length` (estilo LSP); el saludo intercambia la versión de `pluginApi`, las capacidades, el idioma vigente actual (`locale` / `fallbackChain`) y la tabla de palabras privadas del plugin ya fusionada (`l10nBundle`), y al cambiar el idioma de la interfaz en tiempo de ejecución se difunde a los Sidecar en marcha la notificación `plugin/localeChanged` (sin despertar procesos dormidos); stdout solo lleva tramas del protocolo y los registros van siempre por stderr, recopilados por el anfitrión. Los objetos grandes como capturas de pantalla o imágenes de disco no entran en JSON; se pasan por rutas de archivo dentro del directorio de datos del plugin.
- **Modelo de procesos**: cada plugin L3 tiene su propio proceso; todos se colocan en un Job Object con `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`, de modo que al salir o fallar el anfitrión se retira todo el árbol de procesos; el anfitrión de scripts L2 fija además límites de memoria y de tiempo de CPU por proceso.
- **Robustez**: una única corrutina de escritura + cola acotada proporcionan contrapresión; todas las solicitudes son cancelables; la retirada se basa en el identificador del proceso y no en el EOF de la tubería; los subprocesos no heredan las tuberías del protocolo y su directorio de trabajo es fijo, `data/<id>/`; tras un fallo se reinicia con retroceso exponencial y los fallos continuos cortan el circuito a `failed`; las actualizaciones y los cambios de configuración usan «primero arranca el proceso nuevo y el antiguo sale tras terminar las solicitudes en curso».
- **Pereza y retirada**: arranque perezoso según `activation`; retirada por tiempo de inactividad; en modo residente en bandeja solo se conservan los Sidecar con máquinas virtuales activas o servicios en segundo plano.
- **GUI / CLI**: el anfitrión de plugins vive en el paquete principal. Las capacidades que necesitan procesos residentes (Sidecar, servicios en segundo plano) las gestiona el proceso de la interfaz, igual que Guest Tools; la CLI pasa por el proceso de la interfaz mediante la entrega de instancia única existente, y el modo de conexión directa `--data-root` arranca temporalmente los Sidecar necesarios y los retira al terminar el comando.

### 8.1 Presupuesto de recursos (cero plugins externos, cero coste)

Sin ningún plugin externo instalado, el sistema de plugins no debe aumentar el consumo de forma apreciable. Tomando como base la versión anterior a la introducción del sistema de plugins y comparando en el mismo anfitrión:

| Indicador | Presupuesto |
| :--- | :--- |
| Memoria residente (en reposo, residente en bandeja) | Aumento ≤ 3 MB |
| Arranque en frío hasta que la ventana principal es interactiva | Aumento ≤ 20 ms |
| Procesos residentes, sondeo en segundo plano y hooks globales de entrada | Ninguno nuevo |
| Tamaño de `reims-go.exe` | Aumento ≤ 1.5 MB |
| Paquete principal del frontend | La página de gestión de plugins y el renderizador de formularios Schema se cargan bajo demanda y no cuentan en el paquete principal |
| Llamadas a `reims-ctl set` antes de arrancar la máquina virtual | No más que antes de la reforma (tras fusionar las intenciones, como máximo una) |

Disciplina de implementación para garantizar el presupuesto:

- Los eventos solo se distribuyen cuando hay suscriptores; sin suscriptores no se construyen objetos de evento (en especial `log.onLine`).
- No se introduce sondeo de estado: Reconcile solo lo disparan la instalación, la activación/desactivación y los cambios de ajustes; la vigilancia de archivos solo se activa en los enlaces locales del modo de desarrollador.
- Sin precalentamiento: los Sidecar, el anfitrión de scripts, los paneles iframe y el índice del mercado se crean o se obtienen en el primer uso.
- Con solo el tema integrado no se inyectan estilos adicionales, y el SDK de UI solo se carga al activar un tema interactivo.
- Las dependencias voluminosas (como un motor JS integrado) no se compilan por defecto en el programa principal; antes de introducirlas se evalúa aparte su coste en tamaño.

---

## 9. Distribución, actualizaciones y recuperación

- **Orígenes de instalación**: importación de paquetes locales (primera tanda), índice del mercado (posterior), enlace a directorio local en modo de desarrollador.
- **Plugins que acompañan al programa principal**: cuando hace falta, pueden integrarse en `reims-go.exe` como paquetes de plugin estándar, con nivel de confianza `official` y versión siguiendo al programa principal; se pueden activar/desactivar, pero no desinstalar.
- **Instalación transaccional y puerta estática de admisión**: descarga a `tmp` → validación de `SHA256SUMS` y de la firma → comprobación de que el `id` / `version` dentro del paquete coinciden con lo esperado (contra sustituciones) → comprobación previa de compatibilidad → puerta estática de seguridad (intercepta ejecutables o scripts del sistema camuflados en L1/L4, binarios no declarados en L3, scripts activos en SVG, escapes del anfitrión con `ui:script` o red no declarada, y las líneas rojas del mercado) → rename atómico a `pkgs/<id>/<version>` → confirmación de `state.json`. Si cualquier paso falla, el estado actual no cambia. Para los programas nativos L3 no se afirma «código analizado y seguro»; solo se comprueba la integridad del manifiesto y el SHA-256, y se muestra al usuario con veracidad la descripción completa de los permisos de la cuenta de Windows actual.
- **Índice del mercado y retirada suave**: un repositorio independiente publica un `index.json` estático ligero (los paquetes binarios se alojan en GitHub Releases, reutilizando la lógica de descarga y proxy del runtime; se puede configurar un espejo o `off` para forzar el modo sin conexión mediante `REIMS_GO_PLUGIN_MARKET_URL`), que incluye versión, `engines`, `platforms`, dirección de descarga, SHA-256, firmante y la lista de retirada suave (`withdrawn`, que bloquea instalaciones nuevas y muestra alternativas sugeridas a los usuarios existentes); se obtiene de forma perezosa la primera vez que se abre el mercado o se ejecuta un comando CLI del mercado; la única excepción es la página de ajustes del primer arranque: cuando el idioma del sistema no lo cubren los integrados zh-CN / en-US, se consulta una vez el índice según el idioma del sistema, y si hay un paquete de idioma coincidente, la página de ajustes ofrece la opción «instalar también» (marcada por defecto; tras elegir el directorio de datos se instala y se activa). Las entradas del índice pueden declarar explícitamente con `locales` los idiomas que ofrece un paquete de idioma; si no se declara, se deduce por la etiqueta y las traducciones del nombre. Se usa una caché doble en memoria + `<DataRoot>/plugins/index-cache.json` y una copia de respaldo integrada en el programa principal; un fallo de red no sobrescribe una caché válida.
- **Actualizaciones y reversión**: las versiones nueva y antigua coexisten y se cambia el puntero, conservando las últimas versiones; los plugins también distinguen los canales `alpha` / `stable`, y por defecto solo se toma `stable`.
- **Modo seguro**: `reims-go --safe-mode` salta todos los plugins de terceros, y la parte superior de la interfaz muestra una banda y la entrada a la gestión de plugins; un archivo centinela de arranque detecta si la fase de inicialización de plugins terminó de forma anómala la vez anterior, y en el siguiente arranque pregunta si se entra en modo seguro.
- **Líneas rojas del mercado**: se rechazan los paquetes con archivos propietarios de Apple, valores reales de SMBIOS o firmware de código cerrado; los paquetes de runtime deben incluir código fuente y licencia.

---

## 10. Integración en GUI y CLI

| Entrada | Contenido |
| :--- | :--- |
| CLI | `reims-go plugin list / search / install <zip\|id> / update [id] / pack <dir> / link <dir> / enable [--approve-high-risk] / disable / remove [--purge] / info / doctor [--json] [dir\|zip\|id] / locale <init\|check> / run <id> <command>`; `vm create --driver <id>` |
| Ajustes de la aplicación → Plugins | Ofrece la vista doble «instalados / mercado de plugins» (el índice del mercado se carga de forma perezosa): el núcleo fijado arriba, muestra «siempre activo» y sin interruptor; el resto muestra el origen y la etiqueta de confianza, el resumen de permisos, la entrada al informe de análisis de seguridad, el interruptor de activación, el estado de fallo y la entrada a los registros; antes de importar un paquete local se muestra primero el informe estático de seguridad en tres partes y se ejecuta la interceptación de puerta estricta |
| Página de ajustes del plugin | Renderizada desde el Schema de `settings`, reutilizando los controles de ajustes existentes, con indicación de cuándo surte efecto |
| Página de la máquina virtual | Muestra u oculta acciones según los bits de capacidad; los elementos de menú de `vm.toolbar` admiten condiciones `when`; `vm.card` muestra la información clave-valor que ofrecen el controlador o el plugin |
| Asistente de creación | Primero se elige el controlador y luego se renderiza el formulario propio según el `CreateSchema` del controlador |

Todos los textos de los plugins cumplen [`design-guidelines.md`](design-guidelines.md) §7, y los botones y menús aportados por plugins no pueden ocupar la posición de acción principal de la cabecera.

---

## 11. Dificultades técnicas

1. **Refactorización de la abstracción del controlador**: el modelo de detalle de la máquina virtual y el frontend (página de la máquina virtual, panel de ajustes, bandeja, CLI) están profundamente acoplados a los campos de macOS / reims; hay que separar el modelo genérico y los bits de capacidad sin regresiones en las funciones existentes, y es el paso de mayor volumen de trabajo.
2. **Fusión de intenciones y atribución de parámetros**: el arbitraje de conflictos entre las intenciones de varios plugins, la coherencia entre el libro y `reims-ctl set`, y la temporización de la repetición tras reconstruir OpenCore (como el idioma de la máquina virtual).
3. **Contrato de runtime frágil**: `reims-ctl show` hoy se analiza como texto, y si un runtime de terceros cambia la salida, el controlador se rompe; hay que versionar estrictamente con `runtime_api` e impulsar que upstream ofrezca salida estructurada.
4. **Gestión de procesos en Windows**: la separación entre Job Object y la propiedad del proceso de la máquina virtual, los procesos huérfanos, los Sidecar sin firmar interceptados por antivirus o SmartScreen, y las rutas con nombres de usuario no ASCII.
5. **Seguridad de los plugins nativos**: L3 no se puede poner en sandbox; solo se puede recurrir a la firma, la revisión, los niveles de confianza y la información transparente.
6. **Coherencia y libertad de la UI**: bajo unas normas de diseño estrictas predominan las contribuciones declarativas, y los paneles iframe deben sincronizar tokens de tema, DPI, foco y atajos de teclado.
7. **Mantenimiento del contrato de UI**: una vez que los nombres de clase de los componentes, los atributos de estado y los tokens se convierten en API pública, la refactorización del frontend debe evolucionar junto con la versión de `uiApi` y la comprobación del contrato; los scripts de temas interactivos se ejecutan dentro de la ventana principal y solo se pueden restringir con niveles de confianza y el SDK, sin aislamiento físico posible.
8. **Hook global de entrada**: un hook de ratón de bajo nivel afecta a la latencia de entrada de todo el sistema; la devolución de llamada debe ser muy breve e instalarse bajo demanda; el comportamiento en el modo de captura de SDL y los falsos positivos heurísticos de los antivirus necesitan verificación en hardware real.
9. **Estabilidad de la API pública**: el núcleo v0.x evoluciona rápido; los primeros puntos de extensión deben ser contenidos y estar versionados, manteniendo la ventana de compatibilidad con la versión mayor anterior de `pluginApi`.
10. **Gráficos e integración del invitado Linux**: en Windows falta una ruta de aceleración para Linux equivalente a `reims-vgpu`, y cloud-init y el agente invitado requieren trabajo adicional.
11. **Cumplimiento**: las obligaciones de código fuente de los runtimes de terceros, la declaración de licencias de los plugins y la desensibilización obligatoria del contenido de diagnóstico de los plugins.
12. **Consumo de recursos**: activación perezosa, retirada por inactividad y liberación de paneles, para respetar el presupuesto de recursos de §8.1 y las restricciones de memoria existentes.

---

## 12. Evolución por fases y criterios de aceptación

```mermaid
flowchart LR
    P0["Phase 0\nAbstracción interna\n(no pública)"] --> P1["Phase 1\nBase de plugins + L1\n(temas/plantillas/fuentes de runtime/hooks de reglas)"]
    P1 --> P2["Phase 2\nTipos de runtime"]
    P1 --> P3["Phase 3\nL3 Sidecar + Host API"]
    P3 --> P4["Phase 4\nControlador Linux oficial"]
    P3 --> P5["Phase 5\nEcosistema: firmas/mercado/iframe/L2"]
```

| Fase | Alcance | Criterios de aceptación |
| :--- | :--- | :--- |
| **Phase 0** | Registro y ámbitos reversibles; abstracción del controlador (reims como controlador integrado); la preparación de arranque y el puente anfitrión–máquina virtual migran a extensiones integradas; de Guest Tools se separan el servicio de transporte y el **ejemplo de sincronización del portapapeles**; servicio de entrada (el hook de teclado IME migra a él); libro de atribución de parámetros; contrato de UI v1 (fuente única de tokens, nombres de clase de componentes, atributos de estado) | `go test ./...` y la compilación del frontend pasan; las máquinas virtuales existentes no necesitan migración y el comportamiento no sufre regresiones; la sincronización del portapapeles se puede activar/desactivar con la máquina virtual en marcha y al apagarse no deja residuos (sin rutas ni supervisión del portapapeles residuales); las demás extensiones integradas opcionales también se pueden desactivar de forma independiente sin residuos, y el núcleo está siempre activo; se cumple el presupuesto de recursos de §8.1 |
| **Phase 1** | Paquetes y manifiestos de plugins, instalación transaccional, `state.json`, modo seguro; página de gestión de plugins y `reims-go plugin`; `inputFilters`; interfaces de tema de tokens y tema de estilos; iconos, plantillas de máquina virtual, fuentes de runtime, Hook de reglas | Con temas de prueba no publicados y plugins declarativos de ejemplo se verifican los esquemas de color, las fuentes, los estilos de componentes, la decoración por estado y la activación/desactivación sin residuos; los paquetes dañados e incompatibles se rechazan antes de escribirse en disco; se sigue cumpliendo el presupuesto de recursos de §8.1 |
| **Phase 2** | Registro de tipos de runtime, `runtime_api` y `capabilities`, presentación del origen | Un segundo runtime coexiste y se alterna con el runtime oficial; las combinaciones incompatibles se interceptan con un aviso |
| **Phase 3** | Protocolo JSON-RPC v1, supervisión de procesos, Host API inversa, aprobación de permisos, Hook de código, comandos de plugins, recopilación de diagnóstico, SDK ligero en Go | Un Sidecar de ejemplo en bucle infinito o que se cierra no afecta a la ventana principal ni a las máquinas virtuales en marcha; al salir o desactivarse no quedan procesos huérfanos |
| **Phase 4** | Controlador oficial de Linux en un repositorio independiente | Sin modificar el código fuente del programa principal, completar por GUI y CLI la creación de una máquina virtual Linux, el arranque con WHPX, la afinidad de núcleos, la captura de pantalla, SSH y las instantáneas; verificación en hardware real |
| **Phase 5** | Sistema de firmas e índice del mercado, paneles iframe, SDK de UI para temas interactivos, introducción bajo demanda del anfitrión de scripts L2 | Los plugins de terceros se publican tras revisión; los paneles iframe no pueden leer sin permiso ni conectarse a la red; se confirma elemento a elemento, contra la lista de funciones de dsh-claude-style, qué pueden cubrir los tres niveles de capacidad de tema o se enumeran las carencias |

---

## 13. Asuntos por decidir

1. **Si hace falta el anfitrión de scripts L2**: solo se introduce cuando aparezca una necesidad real que las reglas L1 no puedan expresar y para la que no convenga exigir al autor un exe nativo; entonces se elegirá entre un motor JS puro en Go y WASM.
2. **Forma del mercado y responsabilidad de revisión**: la primera tanda es solo importación de paquetes locales; quedan por definir el mantenedor del índice comunitario, el flujo de revisión y la custodia de las claves de firma.
3. **Sandbox nativo para Sidecar**: quedan por evaluar la compatibilidad y el coste de mantenimiento de AppContainer / nivel de integridad bajo.
4. **Salida estructurada de upstream**: si se propone a upstream `reims-ctl show --json`, y los planes de soporte de invitados que no son macOS, hay que contrastarlos con el progreso real de upstream (por verificar).
