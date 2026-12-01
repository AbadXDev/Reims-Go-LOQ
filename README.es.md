<p align="center">
  <a href="https://github.com/Nwflower/Reims-Go">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="./.github/readme/banner-dark.svg" />
      <img src="./.github/readme/banner-light.svg" width="440" alt="Reims-Go" />
    </picture>
  </a>
</p>

<p align="center">
  <strong>Una máquina virtual de macOS para Windows. Con aceleración gráfica y lista para usar.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-Tahoe%2026-16182e?logo=apple&logoColor=white" alt="macOS Tahoe 26" />
  <img src="https://img.shields.io/badge/host-Windows%2010%20%7C%2011-0078D4?logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0id2hpdGUiIGQ9Ik0wIDMuNCA5LjggMnY5LjRIMHptMTEtMS42TDI0IDB2MTEuM0gxMXpNMCAxMi42aDkuOFYyMkwwIDIwLjZ6bTExIDBoMTNWMjRsLTEzLTEuOHoiLz48L3N2Zz4=" alt="Windows 10 | 11" />
  <a href="https://github.com/Nwflower/Reims-Go/releases"><img src="https://img.shields.io/github/v/release/Nwflower/Reims-Go?label=release&color=3b8cff" alt="release" /></a>
  <a href="https://github.com/Nwflower/Reims-Go/stargazers"><img src="https://img.shields.io/github/stars/Nwflower/Reims-Go?style=flat&label=stars&logo=github&color=ffb86b" alt="GitHub stars" /></a>
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-ff7a9a" alt="license Apache-2.0" /></a>
  <!-- Go daily list: uncomment after making it; replace %23N with the rank
  <a href="https://github.com/trending/go?since=daily"><img src="https://img.shields.io/badge/Trending-%23N%20Go%20Repo%20of%20the%20Day-00ADD8?logo=go&logoColor=white" alt="GitHub Trending: Go Repo of the Day" /></a>
  -->
</p>

<!-- Official Trendshift badge: uncomment once https://trendshift.io/api/badge/repositories/385884 loads
<p align="center">
  <a href="https://trendshift.io/repositories/385884?utm_source=repository-badge&amp;utm_medium=badge&amp;utm_campaign=badge-repository-385884" target="_blank" rel="noopener noreferrer"><img src="https://trendshift.io/api/badge/repositories/385884" alt="Nwflower%2FReims-Go | Trendshift" width="250" height="55"/></a>
</p>
-->

<p align="center">
  <a href="https://github.com/Nwflower/Reims-Go/releases"><strong>Descargar</strong></a> ·
  <a href="#inicio-rápido">Inicio rápido</a> ·
  <a href="#capturas">Capturas</a> ·
  <a href="./docs/roadmap.md">Hoja de ruta</a>
</p>

<p align="center">
  <a href="./README.md">简体中文</a> · <a href="./README.en.md">English</a> · <strong>Español</strong>
</p>

<br />

<p align="center">
  <img src="./.github/readme/hero.webp" width="100%" alt="Ventana principal de Reims-Go con la página de máquinas virtuales en modo claro y la página Motor en modo oscuro" />
</p>

<br />

Reims-Go es una aplicación de escritorio para Windows basada en [reims-vgpu](https://github.com/steelbrain/reims-vgpu). Instalar el entorno de ejecución, descargar macOS, crear máquinas virtuales y usarlas a diario se hace todo desde una sola ventana.

> Desarrollo temprano. Las funciones y la interfaz seguirán cambiando.

## Lo más destacado

- **Aceleración gráfica**: los gráficos Metal de macOS se ejecutan en tu GPU de Windows a través de Vulkan.
- **Nada que compilar**: descarga un solo exe y ejecútalo. La aplicación instala el entorno de ejecución por ti, con compatibilidad con el proxy del sistema e importación de archivos locales.
- **Sin escribir comandos durante la instalación**: los instaladores vienen directamente de Apple. Un clic en Recuperación escribe el comando de instalación, que borra el disco y empieza a instalar.

Una vez que macOS está en marcha:

- El portapapeles (incluidas las imágenes) y las carpetas compartidas funcionan en ambos sentidos; suelta archivos sobre la ventana para enviarlos a macOS
- Escribe con los métodos de entrada y los emoji de Windows directamente
- Guarda un punto de recuperación antes de actualizar y vuelve atrás con un clic; clona una máquina virtual apagada en segundos
- Cierra la ventana y sigue en la bandeja del sistema, con el portapapeles y el uso compartido funcionando
- Redirección de puertos SSH y VS Code Remote-SSH; las tareas habituales también funcionan desde la línea de comandos

Para todo lo demás, consulta el [registro de cambios](./CHANGELOG.md).

## Capturas

<table>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="./.github/readme/host-dark.webp" />
        <img src="./.github/readme/host-light.webp" alt="Página Motor" />
      </picture>
      <p align="center"><sub>Motor</sub></p>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="./.github/readme/vm-dark.webp" />
        <img src="./.github/readme/vm-light.webp" alt="Página de la máquina virtual" />
      </picture>
      <p align="center"><sub>Máquina virtual</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="./.github/readme/settings-dark.webp" />
        <img src="./.github/readme/settings-light.webp" alt="Ajustes de la máquina virtual" />
      </picture>
      <p align="center"><sub>Ajustes de la máquina virtual</sub></p>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="./.github/readme/wizard-dark.webp" />
        <img src="./.github/readme/wizard-light.webp" alt="Asistente de nueva máquina virtual" />
      </picture>
      <p align="center"><sub>Nueva máquina virtual</sub></p>
    </td>
  </tr>
</table>

## Inicio rápido

### Requisitos

- Windows 10 / 11 (64 bits) con Intel VT-x o AMD-V activado en la BIOS
- Una GPU dedicada compatible con Vulkan; se recomienda la serie NVIDIA RTX
- 16 GB de RAM o más
- 150 GB de espacio libre en disco, 60 GB como mínimo, idealmente fuera de la unidad del sistema

### Instalación y configuración

Descarga `reims-go.exe` desde [Releases](https://github.com/Nwflower/Reims-Go/releases) y haz doble clic en él.

1. **Primer inicio**: elige una carpeta de datos, comprueba tu PC e instala el entorno de ejecución. Si la virtualización está desactivada, actívala con un clic y reinicia Windows.
2. **Crea una máquina virtual**: haz clic en **+** en la barra lateral, elige **Instalador sin conexión** y ajusta la CPU, la memoria y el tamaño del disco.
3. **Instala macOS**: inicia la máquina virtual y luego haz clic en el icono de teclado en Terminal de Recuperación para escribir el comando de instalación. Cuando aparezca el Asistente de configuración, haz clic en **Salir del modo de recuperación**.
4. **Instala Guest Tools**: en el escritorio de macOS, haz clic en **Instalar…** en la fila Guest Tools de la página de la máquina virtual y luego ejecuta el comando que muestra en Terminal de macOS. Después de eso funcionan el portapapeles, las carpetas compartidas y la entrada por método de entrada.

<details>
<summary>Línea de comandos</summary>

Ejecuta `reims-go.exe` sin argumentos para abrir la ventana, o con un subcomando para ejecutarlo en la terminal:

```powershell
reims-go doctor | Out-Host                    # Check your PC
reims-go runtime fetch | Out-Host             # Install the runtime
reims-go installer download tahoe | Out-Host  # Download an installer (resumable)
reims-go vm create macos-tahoe | Out-Host     # Create a VM
reims-go vm start macos-tahoe | Out-Host      # Start the VM
reims-go vm stop macos-tahoe | Out-Host       # Shut down the VM
```

En PowerShell o cmd, añade `| Out-Host` para que la terminal espere a que el comando termine. `reims-go help` enumera todos los subcomandos.

</details>

<details>
<summary>Compilar desde el código fuente</summary>

Requiere [Go](https://go.dev/dl/), [Node.js](https://nodejs.org), [pnpm](https://pnpm.io) y [Wails](https://wails.io/docs/gettingstarted/installation):

```powershell
git clone https://github.com/Nwflower/Reims-Go
cd Reims-Go
wails build
```

El binario se escribe en `build\bin\reims-go.exe`.

</details>

## Licencia y avisos

- Reims-Go está bajo la licencia [Apache-2.0](./LICENSE). Los componentes del entorno de ejecución, como QEMU, se distribuyen como programas separados; sus licencias están en [`NOTICE.md`](./NOTICE.md), y cada versión del entorno de ejecución incluye el código fuente correspondiente.
- Reims-Go no contiene archivos de sistema de Apple; los instaladores se descargan desde Apple en tu equipo. **La licencia de macOS solo permite la virtualización en hardware de Apple**, así que valora tu propio cumplimiento en otro hardware. Este proyecto no está afiliado a Apple Inc.; macOS es una marca registrada de Apple Inc.

## Enlaces

- [LINUX DO](https://linux.do/) — Foro de la comunidad

<br />

## Historial de estrellas

<a href="https://www.star-history.com/#Nwflower/Reims-Go&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=Nwflower/Reims-Go&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=Nwflower/Reims-Go&type=Date" />
    <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=Nwflower/Reims-Go&type=Date" />
  </picture>
</a>
