# ============================================================
#  Apostila de Língua Portuguesa — montagem e geração de PDFs
#  Uso:  powershell -ExecutionPolicy Bypass -File build.ps1
#  1) injeta as fontes nos arquivos-fonte (se ainda não tiverem)
#  2) monta a versão final integrada em HTML
#  3) gera o PDF integrado + um PDF por módulo
# ============================================================
$ErrorActionPreference = "Stop"
$dir = $PSScriptRoot

$modulos = @(
  @{ arq = 'capa-sumario.html';                pdf = 'M00_Capa_e_Sumario' },
  @{ arq = '01-estrategias-leitura.html';      pdf = 'M01_Estrategias_de_Leitura' },
  @{ arq = '02-tipos-generos.html';            pdf = 'M02_Tipos_e_Generos_Textuais' },
  @{ arq = '03-organizacao-coerencia-coesao.html'; pdf = 'M03_Organizacao_Coerencia_Coesao' },
  @{ arq = '04-estrategias-discursivas.html';  pdf = 'M04_Estrategias_Discursivas' },
  @{ arq = '05-variacao-linguistica.html';     pdf = 'M05_Variacao_Linguistica' },
  @{ arq = '06-texto-literario.html';          pdf = 'M06_Texto_Literario' },
  @{ arq = '07-analise-linguistica.html';      pdf = 'M07_Analise_Linguistica' },
  @{ arq = '08-revisao-geral.html';            pdf = 'M08_Revisao_Geral' },
  @{ arq = '09-simulado.html';                 pdf = 'M09_Simulado_Geral' }
)

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$fontLinks = @"
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Fraunces:opsz,wght@9..144,400;9..144,600;9..144,700;9..144,900&family=Inter:wght@300;400;500;600;700;800&display=swap" rel="stylesheet">
<link rel="stylesheet" href="apostila.css">
"@

# ---------- 1) garante as fontes em cada arquivo-fonte ----------
foreach ($m in $modulos) {
  $p = Join-Path $dir $m.arq
  if (-not (Test-Path $p)) { continue }
  $html = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
  if ($html -notmatch 'fonts\.googleapis\.com') {
    $html = $html -replace '<link rel="stylesheet" href="apostila.css">', $fontLinks.TrimEnd()
    [System.IO.File]::WriteAllText($p, $html, $utf8NoBom)
  }
}

# ---------- 2) versão integrada ----------
$body = ""
$falta = @()
foreach ($m in $modulos) {
  $p = Join-Path $dir $m.arq
  if (-not (Test-Path $p)) { $falta += $m.arq; continue }
  $html = [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8)
  $match = [regex]::Match($html, '(?s)<div class="livro">\s*(.*?)\s*</div>\s*</body>')
  if (-not $match.Success) { $falta += $m.arq; continue }
  $body += "`n<!-- ================= $($m.arq) ================= -->`n" + $match.Groups[1].Value.Trim() + "`n"
}
if ($falta.Count -gt 0) { Write-Host "ATENCAO - ausentes: $($falta -join ', ')" -ForegroundColor Yellow }

$out = @"
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Apostila de Língua Portuguesa — BNCC Ensino Médio (EM13LP) · Etapas 1, 2 e 3</title>
$fontLinks
</head>
<body>
<div class="livro">
$body
</div>
</body>
</html>
"@

$alvo = Join-Path $dir 'Apostila_Lingua_Portuguesa.html'
[System.IO.File]::WriteAllText($alvo, $out, $utf8NoBom)
Write-Host "HTML integrado: $alvo" -ForegroundColor Green

# ---------- 3) PDFs ----------
$edge = @(
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
  "$env:LOCALAPPDATA\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

if (-not $edge) {
  Write-Host "Edge nao encontrado - PDFs nao gerados." -ForegroundColor Yellow
  exit
}

function Gerar-PDF([string]$htmlPath, [string]$pdfPath) {
  if (Test-Path $pdfPath) { Remove-Item $pdfPath -Force }
  $uri = ([System.Uri]$htmlPath).AbsoluteUri
  & $edge --headless --disable-gpu --no-pdf-header-footer `
          --run-all-compositor-stages-before-draw --virtual-time-budget=25000 `
          --print-to-pdf="$pdfPath" $uri 2>$null | Out-Null
  Start-Sleep -Milliseconds 800
  if (Test-Path $pdfPath) {
    $mb = [math]::Round((Get-Item $pdfPath).Length / 1MB, 2)
    Write-Host ("  OK  {0}  ({1} MB)" -f (Split-Path $pdfPath -Leaf), $mb) -ForegroundColor Green
  } else {
    Write-Host ("  FALHA  {0}" -f (Split-Path $pdfPath -Leaf)) -ForegroundColor Red
  }
}

Write-Host "Gerando PDFs..." -ForegroundColor Cyan

# PDF integrado
Gerar-PDF $alvo (Join-Path $dir 'Apostila_Lingua_Portuguesa.pdf')

# PDF por módulo
$pasta = Join-Path $dir 'pdf-por-materia'
if (-not (Test-Path $pasta)) { New-Item -ItemType Directory -Path $pasta | Out-Null }
foreach ($m in $modulos) {
  $p = Join-Path $dir $m.arq
  if (Test-Path $p) { Gerar-PDF $p (Join-Path $pasta ($m.pdf + '.pdf')) }
}

Write-Host "Concluido." -ForegroundColor Cyan
