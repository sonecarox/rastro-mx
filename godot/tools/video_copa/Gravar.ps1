#requires -Version 5.1
# Uma copia de gravacao preserva as dimensoes e o perfil do jogador.
[CmdletBinding()]
param(
    [string]$Godot = "$HOME/AppData/Local/Programs/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe",
    [string]$Oculto = "$HOME/.codex/sem_janela.py",
    [ValidateRange(0,3)][int]$De = 0,
    [ValidateRange(0,3)][int]$Ate = 3
)
$ErrorActionPreference = 'Stop'
$motor = (Resolve-Path -LiteralPath $Godot).Path
$runner = (Resolve-Path -LiteralPath $Oculto).Path
$raiz = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$trabalho = Join-Path $raiz '.work/eleven'
$saida = Join-Path $trabalho 'filme'
$gravador = Join-Path $raiz 'tools/filmar_copa.gd'
$copia = Join-Path $trabalho ("captura-" + [Guid]::NewGuid().ToString("N"))
if ($De -gt $Ate) { throw 'Intervalo invalido.' }
if ($De -gt 0 -and -not (Test-Path -LiteralPath "$saida/etapa$($De-1).json")) {
    throw 'Falta a classificacao da etapa anterior.'
}
foreach ($i in $De..$Ate) {
    if ((Test-Path -LiteralPath "$saida/etapa$i.avi") -or (Test-Path -LiteralPath "$saida/etapa$i.json")) {
        throw "Ja existe uma tomada $i. Guarde os originais antes de repetir a gravacao."
    }
}
New-Item -Path $saida -ItemType Directory -Force | Out-Null
New-Item -Path $copia -ItemType Directory | Out-Null
Get-ChildItem -LiteralPath "$raiz/projeto" -Force |
    Where-Object { $_.Name -notin @('.godot','override.cfg','export_credentials.cfg') } |
    ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $copia -Recurse }
$config = @('[display]','window/size/window_width_override=1920',
    'window/size/window_height_override=1080','','[editor]',
    'movie_writer/mjpeg_quality=0.90','movie_writer/mix_rate=48000')
Set-Content -Encoding Ascii -LiteralPath "$copia/override.cfg" -Value $config
& $motor --headless --path $copia --log-file "$trabalho/import-filme.log" --import
if ($LASTEXITCODE -ne 0) { throw 'Falha ao importar a copia.' }
foreach ($i in $De..$Ate) {
    $opcoes = @('--audio-driver','Dummy','--path',$copia,'--borderless','--resolution','1920x1080',
        '--disable-vsync','--log-file',"$trabalho/filme-$i.log",'--fixed-fps','60',
        '--write-movie',"$saida/etapa$i.avi",'--quit-after','8640','--script',$gravador,
        '--','--qa','--transitions',"--output=$saida","--pista=$i")
    & python $runner --limite 1800 $motor @opcoes
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath "$saida/etapa$i.json")) {
        throw "Erro durante a captura da pista $i."
    }
}
Write-Output "Tomadas em $saida"
Write-Output "Copia de gravacao em $copia"