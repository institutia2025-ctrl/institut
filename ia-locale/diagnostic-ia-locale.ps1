# =====================================================================
#  diagnostic-ia-locale.ps1  -  Zoran / Institut IA
#  LECTURE SEULE : ce script n'installe rien, ne supprime rien et ne
#  change aucun reglage. Il regarde ce qui est deja sur le PC, puis
#  compare avec les dernieres versions publiees sur GitHub.
#  Resultat : diagnostic-ia-locale.txt sur le Bureau.
# =====================================================================

$ErrorActionPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$out = New-Object System.Collections.Generic.List[string]
function W([string]$s) { $out.Add($s); Write-Host $s }
function Section([string]$t) { W ''; W ('=== ' + $t + ' ===') }
function Ver($s) {
  $m = [regex]::Match([string]$s, '\d+(\.\d+){1,3}')
  if ($m.Success) { return [version]$m.Value } else { return $null }
}
function Latest([string]$repo) {
  try {
    $r = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'diagnostic-ia-locale' } -TimeoutSec 20
    return [string]$r.tag_name
  } catch { return '' }
}
function Statut([string]$nom, [string]$installe, [string]$derniere) {
  $d = if ($derniere) { $derniere } else { 'inconnue (pas d internet ?)' }
  if (-not $installe) { W ("{0,-12} : PAS INSTALLE  - derniere version : {1}" -f $nom, $d); return }
  $a = Ver $installe
  $b = Ver $derniere
  if ($a -and $b) {
    if ($a -ge $b) { W ("{0,-12} : A JOUR ({1})" -f $nom, $a) }
    else { W ("{0,-12} : A METTRE A JOUR   {1}  ->  {2}" -f $nom, $a, $b) }
  } else { W ("{0,-12} : installe ({1}) - derniere : {2} - a comparer a la main" -f $nom, $installe, $d) }
}

W ('Diagnostic IA locale du ' + (Get-Date -Format 'yyyy-MM-dd HH:mm'))

# --------------------------------------------------------------- MACHINE
Section 'MACHINE'
$cs  = Get-CimInstance Win32_ComputerSystem
$os  = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
W ("Fabricant / modele : {0} {1}" -f $cs.Manufacturer, $cs.Model)
W ("Windows            : {0} (build {1})" -f $os.Caption, $os.BuildNumber)
W ("Processeur         : {0} ({1} coeurs / {2} threads)" -f ([string]$cpu.Name).Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors)
W ("Memoire vive (RAM) : {0} Go" -f $ramGB)

# ------------------------------------------------------- CARTE GRAPHIQUE
Section 'CARTE(S) GRAPHIQUE(S)'
$vramMax = 0
$regBase = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
$regGpus = @(Get-ChildItem $regBase | Where-Object { $_.PSChildName -match '^\d{4}$' } | ForEach-Object { Get-ItemProperty $_.PSPath })
foreach ($g in @(Get-CimInstance Win32_VideoController)) {
  $mem = 0
  $reg = $regGpus | Where-Object { $_.DriverDesc -eq $g.Name } | Select-Object -First 1
  if ($reg -and $reg.'HardwareInformation.qwMemorySize') { $mem = [double]$reg.'HardwareInformation.qwMemorySize' }
  elseif ($g.AdapterRAM) { $mem = [double][uint32]$g.AdapterRAM }
  $memGB = [math]::Round($mem / 1GB, 1)
  $dediee = ($g.Name -match 'NVIDIA|GeForce|RTX|GTX|Radeon RX|Radeon Pro|Arc A|Arc B')
  $type = if ($dediee) { 'DEDIEE' } else { 'integree (partage la RAM)' }
  W ("{0} | {1} | memoire video : {2} Go | pilote {3}" -f $g.Name, $type, $memGB, $g.DriverVersion)
  if ($dediee -and $memGB -gt $vramMax) { $vramMax = $memGB }
}
$smi = $null
$c = Get-Command nvidia-smi -ErrorAction SilentlyContinue | Select-Object -First 1
if ($c) { $smi = $c.Source } elseif (Test-Path "$env:SystemRoot\System32\nvidia-smi.exe") { $smi = "$env:SystemRoot\System32\nvidia-smi.exe" }
if ($smi) {
  $q = @(& $smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>$null)
  foreach ($l in $q) {
    W ("nvidia-smi : " + $l)
    $p = $l -split ','
    if ($p.Count -ge 2) {
      $mib = [double](([string]$p[1]) -replace '[^\d]', '')
      $gb = [math]::Round($mib / 1024, 1)
      if ($gb -gt $vramMax) { $vramMax = $gb }
    }
  }
  $cuda = [regex]::Match(((& $smi 2>$null) | Out-String), 'CUDA Version:\s*([\d.]+)')
  if ($cuda.Success) { W ("Version CUDA geree par le pilote NVIDIA : " + $cuda.Groups[1].Value) }
} else { W 'nvidia-smi absent (pas de carte NVIDIA, ou pilote NVIDIA non installe).' }

# ---------------------------------------------------------------- DISQUES
Section 'DISQUES'
$disques = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')
foreach ($d in $disques) {
  W ("{0}  libre : {1} Go sur {2} Go" -f $d.DeviceID, [math]::Round($d.FreeSpace / 1GB, 1), [math]::Round($d.Size / 1GB, 1))
}

# -------------------------------------------------- LOGICIELS INSTALLES
Section 'LOGICIELS IA / OUTILS DEJA INSTALLES'
$keys = @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
          'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
          'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')
$apps = @(Get-ItemProperty -Path $keys | Where-Object { $_.DisplayName })
$motif = 'Ollama|LM Studio|AnythingLLM|Kiwix|Docker Desktop|^Jan( |$)|GPT4All|Open WebUI|Msty|KoboldCpp|^Python 3|^Git( |$)|Node\.js|NVIDIA Graphics Driver|NVIDIA App|GeForce Experience|NVIDIA CUDA|AMD Software|^Claude'
$trouves = @($apps | Where-Object { $_.DisplayName -match $motif } | Sort-Object DisplayName -Unique)
if ($trouves.Count -eq 0) { W 'Aucun logiciel IA reconnu dans la liste des programmes.' }
foreach ($app in $trouves) { W ("- {0}  (version {1})" -f $app.DisplayName, $app.DisplayVersion) }
$appx = @(Get-AppxPackage | Where-Object { $_.Name -match 'Kiwix|Ubuntu|Docker|Ollama|LMStudio|Claude' })
foreach ($p in $appx) { W ("- [Microsoft Store] {0}  (version {1})" -f $p.Name, $p.Version) }
function AppVer([string]$m) {
  $x = $apps | Where-Object { $_.DisplayName -match $m } | Select-Object -First 1
  if ($x) { return [string]$x.DisplayVersion } else { return '' }
}

# --------------------------------------------- OUTILS EN LIGNE DE COMMANDE
Section 'OUTILS EN LIGNE DE COMMANDE'
function Outil([string]$nom, [string]$arg) {
  $c = Get-Command $nom -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $c) { W ("{0,-8} : absent" -f $nom); return '' }
  if ($c.Source -match 'WindowsApps\\python') { W ("{0,-8} : raccourci Microsoft Store seulement (pas vraiment installe)" -f $nom); return '' }
  $v = ((& $c.Source $arg 2>&1) | Out-String) -replace "`0", ''
  $ligne = [string]($v -split "`r?`n" | Where-Object { $_ -match '\d' } | Select-Object -Last 1)
  W ("{0,-8} : {1}   [{2}]" -f $nom, $ligne.Trim(), $c.Source)
  return $ligne.Trim()
}
$vOllama = Outil 'ollama' '--version'
$vDocker = Outil 'docker' '--version'
$vPython = Outil 'python' '--version'
$null    = Outil 'py' '--version'
$null    = Outil 'git' '--version'
$null    = Outil 'node' '--version'
$null    = Outil 'uv' '--version'
if (Get-Command wsl -ErrorAction SilentlyContinue) {
  $s = ((& wsl.exe -l -v 2>&1) | Out-String) -replace "`0", ''
  W ('WSL      : ' + (($s.Trim()) -replace "`r?`n", ' | '))
}

$vOwu = ''
$vHer = ''
if ($vPython) {
  $pk = @(& python -m pip list --format=freeze 2>$null | Where-Object { $_ -match '^(open-webui|heretic-llm|torch|transformers|accelerate|bitsandbytes|llama_cpp_python|ollama)==' })
  if ($pk.Count -gt 0) { W ('Paquets Python utiles : ' + ($pk -join ', ')) } else { W 'Paquets Python utiles : aucun (ni Open WebUI, ni Heretic, ni PyTorch).' }
  foreach ($x in $pk) {
    if ($x -match '^open-webui==(.+)$') { $vOwu = $Matches[1] }
    if ($x -match '^heretic-llm==(.+)$') { $vHer = $Matches[1] }
  }
}
if ($vDocker) {
  $imgs = @(& docker images --format '{{.Repository}}:{{.Tag}}' 2>$null | Where-Object { $_ -match 'open-webui' })
  if ($imgs.Count -gt 0) { W ('Images Docker Open WebUI : ' + ($imgs -join ', ')); if (-not $vOwu) { $vOwu = 'docker ' + $imgs[0] } }
}

# ------------------------------------------------------------- MODELES
Section 'MODELES DEJA PRESENTS SUR LE PC'
$dossierOllama = if ($env:OLLAMA_MODELS) { $env:OLLAMA_MODELS } else { Join-Path $env:USERPROFILE '.ollama\models' }
if (Test-Path $dossierOllama) {
  $taille = (Get-ChildItem $dossierOllama -Recurse -File -Force | Measure-Object -Property Length -Sum).Sum
  W ("Dossier des modeles Ollama : {0}  ({1} Go)" -f $dossierOllama, [math]::Round($taille / 1GB, 1))
  $man = Join-Path $dossierOllama 'manifests'
  $manifs = @(Get-ChildItem $man -Recurse -File -Force)
  if ($manifs.Count -eq 0) { W 'Aucun modele telecharge dans Ollama.' }
  foreach ($m in $manifs) {
    $parts = $m.FullName.Substring($man.Length).TrimStart('\') -split '\\'
    if ($parts.Count -ge 3) {
      $nomM = (($parts[1..($parts.Count - 2)]) -join '/') + ':' + $parts[-1]
      if ($parts[0] -ne 'registry.ollama.ai') { $nomM = $parts[0] + '/' + $nomM }
      W ('- ' + $nomM)
    }
  }
} else { W 'Pas de dossier de modeles Ollama.' }

$racines = New-Object System.Collections.Generic.List[string]
Get-ChildItem $env:USERPROFILE -Directory -Force |
  Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $_.Name -notmatch '^(AppData|OneDrive|\.ollama)' } |
  ForEach-Object { $racines.Add($_.FullName) }
$racines.Add((Join-Path $env:APPDATA 'anythingllm-desktop'))
foreach ($d in $disques) { if ($d.DeviceID -ne $env:SystemDrive) { $racines.Add($d.DeviceID + '\') } }
$fichiers = @(foreach ($r in $racines) {
  if (Test-Path $r) { Get-ChildItem -Path $r -Recurse -Depth 4 -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.gguf', '.zim') } }
})
$gguf = @($fichiers | Where-Object { $_.Extension -eq '.gguf' })
$zim  = @($fichiers | Where-Object { $_.Extension -eq '.zim' })
W ''
W ("Fichiers de modeles .gguf trouves (hors Ollama) : {0}" -f $gguf.Count)
foreach ($f in $gguf) { W ("- {0}  ({1} Go)" -f $f.FullName, [math]::Round($f.Length / 1GB, 1)) }
W ("Fichiers Wikipedia/Kiwix .zim trouves : {0}" -f $zim.Count)
foreach ($f in $zim) { W ("- {0}  ({1} Go)" -f $f.FullName, [math]::Round($f.Length / 1GB, 1)) }
$hf = Join-Path $env:USERPROFILE '.cache\huggingface'
if (Test-Path $hf) {
  $t = (Get-ChildItem $hf -Recurse -File -Force | Measure-Object -Property Length -Sum).Sum
  W ("Cache Hugging Face : {0} Go dans {1}" -f [math]::Round($t / 1GB, 1), $hf)
}

# ------------------------------------------------ A JOUR / A METTRE A JOUR
Section 'A JOUR OU A METTRE A JOUR ? (comparaison avec GitHub)'
$instOllama = if ($vOllama) { $vOllama } else { AppVer '^Ollama' }
$instKiwix = AppVer 'Kiwix'
if (-not $instKiwix) { $k = $appx | Where-Object { $_.Name -match 'Kiwix' } | Select-Object -First 1; if ($k) { $instKiwix = [string]$k.Version } }
Statut 'Ollama'      $instOllama            (Latest 'ollama/ollama')
Statut 'AnythingLLM' (AppVer 'AnythingLLM') (Latest 'Mintplex-Labs/anything-llm')
Statut 'Open WebUI'  $vOwu                  (Latest 'open-webui/open-webui')
Statut 'Kiwix'       $instKiwix             (Latest 'kiwix/kiwix-desktop')
Statut 'Heretic'     $vHer                  (Latest 'p-e-w/heretic')
try {
  $h = Invoke-RestMethod -Uri 'https://api.github.com/repos/p-e-w/heretic' -Headers @{ 'User-Agent' = 'diagnostic-ia-locale' } -TimeoutSec 20
  W ("Heretic archive par son auteur : " + $(if ($h.archived) { 'OUI (telechargeable, plus mis a jour)' } else { 'non' }))
} catch {}
W 'Pilote de carte graphique : a mettre a jour via NVIDIA App (NVIDIA), AMD Software (AMD) ou Windows Update (Intel).'

# ----------------------------------------------------------------- VERDICT
Section 'VERDICT : QUEL MODELE DEBRIDE POUR CE PC ?'
W ("Memoire video dediee : {0} Go | RAM : {1} Go" -f $vramMax, $ramGB)
if ($vramMax -ge 18)    { $choix = 'hf.co/llmfan46/gemma-4-26B-A4B-it-ultra-uncensored-heretic-GGUF:Q4_K_M'; $poids = '16.8 Go' }
elseif ($vramMax -ge 9) { $choix = 'hf.co/culturerevolt/gemma-4-12b-heretic-abliterated-GGUF:Q4_K_M'; $poids = '7.4 Go' }
elseif ($vramMax -ge 7) { $choix = 'hf.co/mradermacher/Qwen3.8-9B-Distill-uncensored-heretic-GGUF:Q4_K_M'; $poids = '5.8 Go' }
else                    { $choix = 'hf.co/mradermacher/DeepSeek-V4-Pro-Qwen3.5-4B-UNCENSORED-heretic-GGUF:Q4_K_M'; $poids = '2.8 Go' }
W ("Modele conseille (fichier de {0}) - commande a taper apres avoir installe Ollama :" -f $poids)
W ('   ollama run ' + $choix)
if ($vramMax -ge 9 -and $vramMax -lt 18 -and $ramGB -ge 32) {
  W 'Option plus forte (carte + RAM, plus lent) : ollama run hf.co/llmfan46/gemma-4-26B-A4B-it-ultra-uncensored-heretic-GGUF:Q4_K_M'
}
if ($vramMax -lt 4) { W 'Pas de carte graphique dediee : le modele tournera sur le processeur (lent, mais ca marche).' }
if ($ramGB -lt 8)   { W 'ATTENTION : moins de 8 Go de RAM, meme le plus petit modele sera difficile.' }
$sys = $disques | Where-Object { $_.DeviceID -eq $env:SystemDrive } | Select-Object -First 1
if ($sys -and ($sys.FreeSpace / 1GB) -lt 30) { W 'ATTENTION : moins de 30 Go libres sur le disque systeme. Liberer de la place avant de telecharger.' }

# ---------------------------------------------------------------- FICHIER
$bureau = [Environment]::GetFolderPath('Desktop')
$fichier = Join-Path $bureau 'diagnostic-ia-locale.txt'
$out | Out-File -FilePath $fichier -Encoding UTF8
Write-Host ''
Write-Host ("Rapport enregistre : " + $fichier) -ForegroundColor Green
Write-Host 'Copie-colle son contenu dans la conversation avec Claude.'
Read-Host 'Appuie sur Entree pour fermer'
