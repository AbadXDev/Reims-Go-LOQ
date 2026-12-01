# Revisión de atribución de cambios en PR

> Manda la implementación que produce el comportamiento. Primero se localiza en qué componente ocurre el cambio y después se decide el repositorio de envío y el alcance de la verificación. Que el escritorio o la CLI tengan un punto de entrada solo decide si el cliente también necesita cambios.

## 1. Confirmar la atribución

Manda la diferencia real entre la rama destino del PR y los commits. Se usa «Files changed» de GitHub o `git diff <base>...<head>` en local, comprobando a la vez los archivos fuente correspondientes a los archivos generados, los destinos de los parches, el bloqueo de dependencias y los cambios de CI. Primero se sigue la cadena de llamadas desde la entrada del usuario hasta la implementación del comportamiento y después se atribuye según la tabla siguiente.

| Categoría | Comportamiento o cambio | Atribución de la implementación |
| :--- | :--- | :--- |
| Cliente | GUI, CLI, orquestación del flujo de la máquina virtual, revisión del anfitrión e integración de ventanas, Guest Tools, descarga e instalación del runtime | `Reims-Go`. Las entradas y módulos principales están en [Arquitectura del sistema](architecture.md). |
| Adaptación del cliente al runtime | Construcción de comandos y entorno, llamada a las interfaces publicadas de CLI / QMP, análisis de resultados y tratamiento de versiones, capacidades o errores | `Reims-Go`. El comportamiento efectivo lo sigue implementando el componente llamado. |
| Núcleo de Reims vGPU y herramientas de control | Semántica de configuración, arranque y parámetros de `reims-ctl`, flujo de recuperación de `reims-restore`, gráficos del anfitrión de Reims, ventana nativa de la VM e implementación de entrada | [`steelbrain/reims-vgpu`](https://github.com/steelbrain/reims-vgpu). Los cambios usados por el runtime se rigen por el commit de compilación real del [fork de Reims vGPU](https://github.com/yxc0915/reims-vgpu). |
| Capa de virtualización QEMU | WHPX / TCG, modelo de máquina y dispositivos de la máquina virtual, lado del dispositivo PCI de `reims-graphics-pci`, implementación de comandos QMP, formato `qcow2` y mecanismo de migración | [`steelbrain/qemu-reims-vgpu`](https://github.com/steelbrain/qemu-reims-vgpu). Se comprueba el gitlink `vendor/qemu` del commit de compilación y su origen. |
| Herramienta independiente del upstream | Generación de recursos de arranque, tratamiento de imágenes de instalación y semántica de parámetros de la propia herramienta en `reims-util` | [`steelbrain/reims-util`](https://github.com/steelbrain/reims-util). Se localiza según el commit fijado por el runtime. |
| Dependencia gráfica independiente | Implementación de la conversión de comandos, recursos y shaders de Metal a Vulkan | [`steelbrain/metal2vulkan`](https://github.com/steelbrain/metal2vulkan). Se localiza según el commit fijado por el runtime. |
| Otros motores independientes | Ejecución, traducción e implementación de firmware del propio motor | El repositorio de código fuente del motor correspondiente. El registro de controladores, la adaptación de parámetros de arranque y la presentación de estado en el cliente siguen siendo de `Reims-Go`. |
| Integración y distribución del runtime | Selección de la versión del upstream, parches de dependencias, compilación del runtime, empaquetado, lista de capacidades y publicación de Preview | La canalización del runtime de [`yxc0915/reims-vgpu`](https://github.com/yxc0915/reims-vgpu). Las reglas de compilación y publicación están en [Especificación del runtime portátil](portable-runtime-spec.md). |

Una misma función puede abarcar varios repositorios. Cuando la guía de instalación en la ventana llama a capacidades ya existentes del runtime, la capa flotante, el progreso y la orquestación del flujo pertenecen al cliente. Si a la vez se ajusta la semántica de eventos de la ventana nativa de Reims, la implementación de la ventana pertenece a `reims-vgpu` y la llamada y la interacción se quedan en el cliente. Con la suspensión ocurre lo mismo: la GUI / CLI y el estado de la tarea pertenecen al cliente, y la migración o el estado de dispositivos de QEMU pertenecen a QEMU; el runtime se encarga después de elegir una versión con esa capacidad.

## 2. Revisar la independencia del cliente

- **Compilación y publicación**: el CI del cliente completa la compilación del frontend, las comprobaciones de Go y la compilación del artefacto de la aplicación solo a partir de la extracción del código fuente de `Reims-Go`. El código fuente del runtime, la cadena de herramientas de compilación y los artefactos de publicación del runtime los gestiona el repositorio del runtime. El cliente publica la aplicación por su cuenta y, antes de ejecutar la máquina virtual, descarga, verifica o importa un runtime independiente compatible.
- **Límite de interfaz**: el cliente llama al runtime por la interfaz de subproceso y el protocolo acordados. La escritura de configuración sigue usando [`reims-ctl set`](design-guidelines.md#2-primitivas-de-configuración). Cuando hace falta un comando, parámetro, campo o capacidad nuevos, se implementan en el componente responsable y en el cliente se adjunta la evidencia de interfaz correspondiente.
- **Compatibilidad del runtime**: el PR del cliente indica el runtime usado en la verificación y el requisito mínimo. Si depende de una capacidad nueva, se prefiere usar la capacidad o versión declarada explícitamente por el runtime, y en escenarios con versión antigua, sin runtime o sin esa capacidad se desactiva, se avisa o se conserva el flujo existente de forma explícita. La incorporación del cliente y la publicación del runtime se aceptan cada una por su propio proceso, y el usuario sigue por defecto en el canal `stable` compatible.
- **Entrega entre repositorios**: los PR se dividen por atribución. El PR del cliente enlaza el PR, el commit o la versión del runtime de la capa inferior, y enumera el orden de fusión y la ruta de compatibilidad. Los parches temporales de dependencias los registra el repositorio del runtime, indicando el repositorio destino, el commit aplicable y la condición de retirada. La localización entre repositorios se apoya en el código fuente, el bloqueo de dependencias y la lista de artefactos como evidencia.

## 3. Descripción del PR y comprobaciones de fusión

Quien envía el PR adjunta la siguiente información en la descripción. En cambios solo de documentación o solo del cliente, los campos no relacionados pueden marcarse como «no aplica».

```markdown
## Atribución del cambio

- Comportamiento visible para el usuario
- Ubicación del cambio y repositorio responsable
- Evidencia de origen (repositorio, commit, archivo y línea)
- Dependencias entre repositorios (PR relacionados, orden de fusión, requisitos de runtime)
- Comportamiento con un runtime antiguo o ausente

## Verificación

- Comprobaciones superadas y versión del runtime
- Escenarios por verificar y su impacto
```

Antes de fusionar, quien revisa comprueba lo siguiente.

- [ ] Los cambios de cliente, núcleo, dependencias independientes y distribución de la diferencia tienen su atribución indicada. La implementación entre repositorios está dividida y es rastreable.
- [ ] El cliente supera su CI de forma independiente. Los cambios de comportamiento se han verificado según su impacto en las entradas normales de GUI, CLI o ambas.
- [ ] Los cambios de la capa inferior o de empaquetado tienen evidencia de verificación del repositorio responsable. Si afectan a la publicación del runtime, se comprueban el commit de origen, los parches y la declaración de capacidades de `manifest.json`, así como los [requisitos de admisión `alpha` y de prueba de humo `stable`](portable-runtime-spec.md#5-canales-de-publicación-alpha--stable) correspondientes.
- [ ] El comportamiento del upstream está localizado en el commit y las líneas de código fuente correspondientes. Los escenarios con cobertura insuficiente en hardware real o compatibilidad se marcan como «pendiente de verificar», y antes de fusionar se deja claro su impacto en la publicación del cliente y en la apertura de capacidades.
