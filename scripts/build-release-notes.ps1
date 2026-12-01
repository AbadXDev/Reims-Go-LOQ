#Requires -Version 7.0
<#
.SYNOPSIS
    Build GitHub Release notes for a Reims-Go app release (stable, alpha, or dev).

.DESCRIPTION
    - stable: extracts the matching `## <Tag>` section from CHANGELOG.md and fails
      fast if the entry is missing or empty.
    - alpha: uses `## <Tag>` from CHANGELOG.md when present, otherwise summarizes
      git commits since the latest stable tag and marks the release as temporary.
    - dev: generates rolling development release notes with version, commit SHA,
      UTC build time, and git commits since the latest stable tag.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Tag,
    [ValidateSet('auto', 'stable', 'alpha', 'dev')]
    [string]$Channel = 'auto',
    [string]$ChangelogPath = 'CHANGELOG.md',
    [string]$OutFile = '',
    [string]$Repo = 'Nwflower/Reims-Go',
    [string]$PrevTag = '',
    [string]$Commit = '',
    [string]$StableRuntimeTag = '',
    [string]$StableRuntimeTitle = '',
    [string]$Summary = ''
)

$ErrorActionPreference = 'Stop'

if ($Tag -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?$') {
    throw "Invalid release tag '$Tag' (expected semantic version starting with 'v', e.g. v0.2.9, v0.2.9-alpha.1, or v0.2.9-dev-66da194)."
}

$resolvedChannel = $Channel
if ($resolvedChannel -eq 'auto') {
    if ($Tag -match '^v[0-9]+\.[0-9]+\.[0-9]+$') {
        $resolvedChannel = 'stable'
    } elseif ($Tag -match '^v[0-9]+\.[0-9]+\.[0-9]+-dev(?:[.-][0-9A-Za-z.-]+)?$') {
        $resolvedChannel = 'dev'
    } else {
        $resolvedChannel = 'alpha'
    }
}

$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Find-LatestStableGitTag {
    param([string]$ExcludeTag = '')
    try {
        $tags = @(git tag --list 'v*' 2>$null)
        if ($LASTEXITCODE -ne 0 -or $tags.Count -eq 0) {
            return ''
        }
        $parsed = foreach ($t in $tags) {
            $trimmed = $t.Trim()
            if ($trimmed -eq $ExcludeTag) { continue }
            if ($trimmed -match '^v([0-9]+)\.([0-9]+)\.([0-9]+)$') {
                [PSCustomObject]@{
                    Tag   = $trimmed
                    Major = [int]$Matches[1]
                    Minor = [int]$Matches[2]
                    Patch = [int]$Matches[3]
                }
            }
        }
        $best = $parsed | Sort-Object Major, Minor, Patch -Descending | Select-Object -First 1
        if ($best) { return $best.Tag }
    } catch {
        return ''
    }
    return ''
}

function Get-GitCommitBullets {
    param(
        [string]$BaseTag,
        [int]$MaxItems = 50
    )
    $prevEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = $utf8NoBom
        $range = if (-not [string]::IsNullOrWhiteSpace($BaseTag)) { "$BaseTag..HEAD" } else { 'HEAD' }
        $args = @('-c', 'i18n.logOutputEncoding=utf-8', 'log', $range, '--no-merges', '--pretty=format:- `%h` %s')
        if ([string]::IsNullOrWhiteSpace($BaseTag)) {
            $args += @('-n', "$MaxItems")
        }
        $rawLines = @(git @args 2>$null)
        if ($LASTEXITCODE -ne 0) {
            return @()
        }
        $lines = @($rawLines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        if ($lines.Count -gt $MaxItems) {
            $omitted = $lines.Count - $MaxItems
            $lines = @($lines[0..($MaxItems - 1)]) + @("- …(hay $omitted commits más; ver la comparación completa de commits al final)")
        }
        return $lines
    } catch {
        return @()
    } finally {
        [Console]::OutputEncoding = $prevEncoding
    }
}

function Read-ChangelogSection {
    param(
        [string]$Path,
        [string]$TargetTag
    )
    $result = [PSCustomObject]@{
        Found           = $false
        HasContent      = $false
        LeadLines       = [Collections.Generic.List[string]]::new()
        BodyLines       = [Collections.Generic.List[string]]::new()
        DetectedPrevTag = ''
    }
    if (-not (Test-Path -LiteralPath $Path)) {
        return $result
    }
    $raw = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $Path).Path, $utf8NoBom)
    $lines = $raw -split "\r?\n"
    $headingPattern = '^##\s+(?<tag>v[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?)(?:\s|$|[—–\-\(])'

    $inSection = $false
    $sectionLines = [Collections.Generic.List[string]]::new()

    foreach ($line in $lines) {
        if ($line -match '^##\s+') {
            if ($inSection) {
                if ($line -match $headingPattern) {
                    $result.DetectedPrevTag = $Matches['tag']
                }
                break
            }
            if ($line -match $headingPattern -and $Matches['tag'] -eq $TargetTag) {
                $inSection = $true
                $result.Found = $true
                continue
            }
        } elseif ($inSection) {
            $sectionLines.Add($line)
        }
    }

    if (-not $result.Found) {
        return $result
    }

    while ($sectionLines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($sectionLines[0])) {
        $sectionLines.RemoveAt(0)
    }
    while ($sectionLines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($sectionLines[$sectionLines.Count - 1])) {
        $sectionLines.RemoveAt($sectionLines.Count - 1)
    }

    foreach ($l in $sectionLines) {
        $t = $l.Trim()
        if ($t -ne '' -and $t -notmatch '^#+\s+') {
            $result.HasContent = $true
            break
        }
    }
    if (-not $result.HasContent) {
        return $result
    }

    $seenSubheading = $false
    foreach ($l in $sectionLines) {
        if (-not $seenSubheading -and $l -match '^###\s+') {
            $seenSubheading = $true
        }
        if ($seenSubheading) {
            $result.BodyLines.Add($l)
        } else {
            $result.LeadLines.Add($l)
        }
    }

    if (-not $seenSubheading) {
        $result.BodyLines.Add('### Notas de cambios')
        $result.BodyLines.Add('')
        foreach ($l in $result.LeadLines) { $result.BodyLines.Add($l) }
        $result.LeadLines.Clear()
    } else {
        while ($result.LeadLines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($result.LeadLines[$result.LeadLines.Count - 1])) {
            $result.LeadLines.RemoveAt($result.LeadLines.Count - 1)
        }
    }

    return $result
}

$leadLines = [Collections.Generic.List[string]]::new()
$bodyLines = [Collections.Generic.List[string]]::new()
$detectedPrevTag = ''

if ($resolvedChannel -eq 'stable') {
    if (-not (Test-Path -LiteralPath $ChangelogPath)) {
        throw "Changelog file not found: $ChangelogPath"
    }
    $sec = Read-ChangelogSection -Path $ChangelogPath -TargetTag $Tag
    if (-not $sec.Found) {
        throw "CHANGELOG.md does not contain a '## $Tag' section. Add release notes for $Tag to $ChangelogPath before releasing."
    }
    if (-not $sec.HasContent) {
        throw "CHANGELOG.md section '## $Tag' has no release note entries."
    }
    $leadLines = $sec.LeadLines
    $bodyLines = $sec.BodyLines
    $detectedPrevTag = $sec.DetectedPrevTag
} elseif ($resolvedChannel -eq 'alpha') {
    $sec = Read-ChangelogSection -Path $ChangelogPath -TargetTag $Tag
    if ($sec.Found -and $sec.HasContent) {
        $leadLines = $sec.LeadLines
        $bodyLines = $sec.BodyLines
        $detectedPrevTag = $sec.DetectedPrevTag
    } else {
        if ([string]::IsNullOrWhiteSpace($PrevTag)) {
            $detectedPrevTag = Find-LatestStableGitTag -ExcludeTag $Tag
        }
        $base = if (-not [string]::IsNullOrWhiteSpace($PrevTag)) { $PrevTag } else { $detectedPrevTag }
        $commits = Get-GitCommitBullets -BaseTag $base
        $heading = if (-not [string]::IsNullOrWhiteSpace($base)) { "### Commits desde $base" } else { '### Commits recientes' }
        $bodyLines.Add($heading)
        $bodyLines.Add('')
        if ($commits.Count -gt 0) {
            foreach ($c in $commits) { $bodyLines.Add($c) }
        } elseif (-not [string]::IsNullOrWhiteSpace($base)) {
            $bodyLines.Add("- El commit actual coincide con $base; no hay commits nuevos.")
        } else {
            $bodyLines.Add('- Ver el historial de commits del repositorio.')
        }
    }
} else {
    # dev (rolling)
    if ([string]::IsNullOrWhiteSpace($Commit)) {
        try {
            $Commit = (git rev-parse --short=7 HEAD 2>$null | Out-String).Trim()
        } catch {
            $Commit = ''
        }
    }
    if ([string]::IsNullOrWhiteSpace($PrevTag)) {
        $detectedPrevTag = Find-LatestStableGitTag -ExcludeTag $Tag
    }
    $base = if (-not [string]::IsNullOrWhiteSpace($PrevTag)) { $PrevTag } else { $detectedPrevTag }
    $commits = Get-GitCommitBullets -BaseTag $base
    $heading = if (-not [string]::IsNullOrWhiteSpace($base)) { "### Commits desde $base" } else { '### Commits recientes' }
    $bodyLines.Add($heading)
    $bodyLines.Add('')
    if ($commits.Count -gt 0) {
        foreach ($c in $commits) { $bodyLines.Add($c) }
    } elseif (-not [string]::IsNullOrWhiteSpace($base)) {
        $bodyLines.Add("- El commit actual coincide con $base; no hay commits nuevos.")
    } else {
        $bodyLines.Add('- Ver el historial de commits del repositorio.')
    }
}

if ([string]::IsNullOrWhiteSpace($PrevTag)) {
    $PrevTag = $detectedPrevTag
}

$blocks = [Collections.Generic.List[string]]::new()

if ($resolvedChannel -eq 'alpha') {
    $blocks.Add(@"
> [!NOTE]
> Esta es una **versión de prueba (prelanzamiento Alpha)** para validación y comentarios antes de la versión estable; cuando salga la siguiente versión estable, todas las versiones de prueba publicadas se eliminarán automáticamente. Para uso diario se recomienda instalar la [última versión estable](https://github.com/$Repo/releases/latest).
"@.Trim())
} elseif ($resolvedChannel -eq 'dev') {
    $builtAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss') + ' UTC'
    $commitPart = if (-not [string]::IsNullOrWhiteSpace($Commit)) { ", commit ``$Commit``" } else { '' }
    $blocks.Add(@"
> [!WARNING]
> Esta es la **versión de desarrollo (Dev)**, que se actualiza automáticamente con cada commit en la rama ``main``; la compilación actual es ``$Tag``$commitPart (compilada el $builtAt). La versión de desarrollo puede contener cambios incompletos o incompatibles y es solo para desarrollo y pruebas; para uso diario descarga la [última versión estable](https://github.com/$Repo/releases/latest).
"@.Trim())
}

if (-not [string]::IsNullOrWhiteSpace($Summary)) {
    $blocks.Add("Reims-Go ${Tag}：$($Summary.Trim())")
} elseif ($leadLines.Count -gt 0) {
    $blocks.Add(($leadLines -join "`n").Trim())
}

$downloadLines = @(
    '### Descarga'
    ''
    "- ``reims-go-$Tag-windows-amd64.exe``: un solo archivo, sin instalación. Doble clic para abrir la interfaz; con subcomandos se ejecuta en la terminal (p. ej. ``reims-go vm list``);"
    "- ``reims-go-$Tag-windows-amd64.zip``: descarga más pequeña; al descomprimir se obtiene el mismo EXE."
    '- `SHA256SUMS.txt` contiene los SHA256 del EXE y del ZIP.'
)
if (-not [string]::IsNullOrWhiteSpace($StableRuntimeTag)) {
    $rtLabel = if (-not [string]::IsNullOrWhiteSpace($StableRuntimeTitle)) { $StableRuntimeTitle } else { $StableRuntimeTag }
    $downloadLines += ''
    $downloadLines += "El tiempo de ejecución estable actual es [$rtLabel](https://github.com/$Repo/releases/tag/$StableRuntimeTag); si ya lo tienes instalado no hace falta reinstalarlo."
}
$blocks.Add(($downloadLines -join "`n"))

$blocks.Add(($bodyLines -join "`n").Trim())

$blocks.Add(@"
### Limitaciones conocidas

- Sin firma de código: la primera vez Windows SmartScreen lo bloqueará; hay que pulsar «Más información» → «Ejecutar de todas formas».
"@.Trim())

$blocks.Add(@"
### Licencia

El código propio de Reims-Go usa la licencia Apache-2.0. Los componentes del tiempo de ejecución se distribuyen bajo sus respectivas licencias GPL/LGPL, con el código fuente y los textos de licencia incluidos en la Release del tiempo de ejecución.

Esta aplicación no contiene ni distribuye ningún archivo de sistema de Apple; el instalador de macOS se descarga directamente desde los servidores de Apple en tu equipo. La licencia de software de macOS solo permite ejecutar máquinas virtuales de macOS en hardware de Apple; verifica el cumplimiento por tu cuenta antes de usarla.
"@.Trim())

$compareRef = if ($resolvedChannel -eq 'dev' -and -not [string]::IsNullOrWhiteSpace($Commit)) { $Commit } else { $Tag }
if (-not [string]::IsNullOrWhiteSpace($PrevTag)) {
    $blocks.Add("Registro completo de cambios en [CHANGELOG.md](https://github.com/$Repo/blob/main/CHANGELOG.md) · Comparación completa de commits: [$PrevTag...$compareRef](https://github.com/$Repo/compare/$PrevTag...$compareRef).")
} else {
    $blocks.Add("Registro completo de cambios en [CHANGELOG.md](https://github.com/$Repo/blob/main/CHANGELOG.md).")
}

$output = ($blocks -join "`n`n") + "`n"

if (-not [string]::IsNullOrWhiteSpace($OutFile)) {
    $parent = Split-Path -Parent $OutFile
    if (-not [string]::IsNullOrWhiteSpace($parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    [IO.File]::WriteAllText($OutFile, $output, $utf8NoBom)
} else {
    [Console]::Out.Write($output)
}
