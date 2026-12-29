#requires -Version 5.1
# Testes da Copa em um projeto Godot com os recursos previamente importados.
# Sem -ComImagem, executa apenas testes sem renderização.
[CmdletBinding()]
param(
    [string]$Godot = "$HOME/AppData/Local/Programs/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe",
    [string]$Oculto = "$HOME/.codex/sem_janela.py",
    [ValidatePattern('^[a-zA-Z0-9_-]{1,48}$')]
    [string]$Rodada = (Get-Date -Format 'yyyyMMdd-HHmmss'),
    [ValidateSet('routes','rules','cup','modes','solo','ui','menus','transitions','visual')]
    [string[]]$Casos = @(),
    [switch]$ComImagem,
    [switch]$Diagnostico
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$raiz = (Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$projeto = Join-Path $raiz 'projeto'
$logs = Join-Path $raiz '.work/copa/qa'
$destino = if ($Diagnostico) { Join-Path $logs 'diagnosticos' } else { Join-Path $raiz 'relatorios/copa' }
$graficos = @('menus','transitions','visual')
if (-not $Casos) {
    $Casos = @('routes','rules','cup','modes','solo','ui')
    if ($ComImagem) { $Casos += $graficos }
}
$Casos = @($Casos | ForEach-Object { $_.ToLowerInvariant() } | Select-Object -Unique)
$comCaptura = @($Casos | Where-Object { $_ -in $graficos }).Count -gt 0
if ($comCaptura -and (-not $ComImagem -or -not (Test-Path -LiteralPath $Oculto -PathType Leaf))) {
    throw 'Os casos com captura requerem -ComImagem e o utilitario sem_janela.py.'
}
if (-not (Test-Path -LiteralPath "$projeto/.godot/imported" -PathType Container)) {
    throw 'Os recursos deste projeto precisam estar importados para rodar os testes.'
}
$motor = (Resolve-Path -LiteralPath $Godot).Path
$python = (Get-Command python -CommandType Application | Select-Object -First 1).Source
foreach ($caso in $Casos) {
    if (Test-Path -LiteralPath "$destino/$Rodada/$caso") {
        throw "Ja existe um resultado de $caso em $Rodada. Use outra rodada."
    }
}
New-Item -Path $logs -ItemType Directory -Force | Out-Null
foreach ($caso in $Casos) {
    $log = Join-Path $logs "qa_cup-$caso-$Rodada.log"
    $passo = switch ($caso) {
        'solo' { 60 }
        'transitions' { 30 }
        'visual' { 15 }
        'menus' { 15 }
        default { 20 }
    }
    $opcoes = @('--path',$projeto,'--audio-driver','Dummy','--fixed-fps',"$passo",'--log-file',$log)
    $opcoes += @('--script','res://tests/qa_cup.gd','--','--qa',"--suite=$caso","--round=$Rodada")
    if ($Diagnostico) { $opcoes += '--diagnose' }
    if ($caso -in @('rules','cup','modes')) { $opcoes += '--cup-profile-test' }
    Write-Output "Rodada $Rodada | $caso"
    if ($caso -in $graficos) {
        $opcoes += @('--disable-vsync','--transitions')
        & $python $Oculto --limite 300 $motor --resolution 1920x1080 --borderless --disable-vsync @opcoes > "$log.stdout" 2> "$log.stderr"
    } else {
        & $motor --headless --quit-after 90000 @opcoes > "$log.stdout" 2> "$log.stderr"
    }
    $codigo = $LASTEXITCODE
    $erros = Select-String -LiteralPath $log,"$log.stdout","$log.stderr" -Pattern 'SCRIPT ERROR|^ERROR:|Parse Error:|WARNING:.*leaked'
    $fim = Select-String -LiteralPath $log -Pattern "^COPA RESULT $caso .+passed$"
    if ($codigo -ne 0 -or $erros -or -not $fim) {
        Get-Content -LiteralPath "$log.stderr" -Tail 20
        throw "Falha em $caso (codigo $codigo). Consulte $log"
    }
    Write-Output $fim.Line
}
$auditoria = @('-X','utf8',"$PSScriptRoot/auditar.py",'--rodada',$Rodada,'--suites') + $Casos
if ($Diagnostico) { $auditoria += '--diagnose' }
& $python @auditoria
if ($LASTEXITCODE -ne 0) { throw 'A auditoria independente detectou divergencias.' }
