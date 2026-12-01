# Entrada al arrancar con FileVault

En Windows x64, una máquina virtual Intel de macOS con FileVault entra primero en la pantalla de desbloqueo de arranque con soporte de OpenCore. La entrada en esa pantalla la gestiona el firmware. El script genera una imagen de arranque nueva para máquinas virtuales x86-64 de Reims que usan OpenCore 1.0.8. La aplicación sigue usando la tableta USB y el teclado de QEMU originales.

- El ratón se posiciona por las coordenadas absolutas de la tableta virtual, y puede mover el cursor y hacer clic.
- Los dígitos del teclado numérico se pueden introducir directamente al desbloquear FileVault. Se usa el `OpenUsbKbDxe.efi` de OpenCore y se desactiva el `KeySupport` genérico, para evitar que dos controladores de teclado procesen la entrada a la vez.

## Vista previa del desbloqueo de arranque

| Clic en el menú del método de entrada | Dígitos de prueba con el teclado numérico |
| --- | --- |
| ![Clic con el ratón para abrir el menú del método de entrada](screenshots/filevault-pointer.png) | ![Dígitos de prueba en el campo de contraseña](screenshots/filevault-keypad.png) |

## Generación y uso

Se necesita Python 3.11 o posterior en Windows, Clang, `lld-link` y el `qemu-img.exe` del runtime portable. Apaga la máquina virtual con normalidad. El ejemplo siguiente se ejecuta desde la raíz de este repositorio: `$vmDir` es el directorio de la máquina virtual, `$runtimeDir` es el directorio del runtime portable y `$depsDir` es el directorio donde se guardan las dependencias.

```powershell
python -m pip install pyfatfs==1.1.0
git clone --depth 1 --branch 1.0.8 https://github.com/acidanthera/OpenCorePkg.git "$depsDir\OpenCorePkg"
git clone --depth 1 --filter=blob:none --sparse --branch edk2-stable202608 https://github.com/tianocore/edk2.git "$depsDir\edk2"
git -C "$depsDir\edk2" sparse-checkout set MdePkg/Include
```

`$openCoreZip` apunta al `OpenCore-1.0.8-RELEASE.zip` de la caché, y también se puede descargar desde la [página de la versión 1.0.8 de OpenCore](https://github.com/acidanthera/OpenCorePkg/releases/tag/1.0.8). El comando siguiente conserva la imagen original y verifica la nueva.

```powershell
python scripts/filevault-input/build-image.py --image "$vmDir\opencore.qcow2" --output "$vmDir\opencore-filevault.qcow2" --qemu-img "$runtimeDir\qemu\bin\qemu-img.exe" --opencore-zip $openCoreZip --opencore-source "$depsDir\OpenCorePkg" --edk2 "$depsDir\edk2"
```

Con la máquina apagada, sustituye la imagen de arranque por la nueva y conserva el archivo de respaldo. Asegúrate de que el nombre de respaldo aún no esté en uso.

```powershell
[IO.File]::Replace("$vmDir\opencore-filevault.qcow2", "$vmDir\opencore.qcow2", "$vmDir\opencore-before-filevault.qcow2")
```

Para revertir, con la máquina apagada restaura el respaldo como `opencore.qcow2`. Después de usar «Reconstruir OpenCore» en la aplicación, hay que volver a ejecutar este script sobre la imagen reconstruida.
