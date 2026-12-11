# =====================================================================
#  installer-ia-locale.ps1  -  Zoran / Institut IA
#  Installe TOUT, sans question, pour un PC sans carte graphique dediee
#  (Acer Aspire Go 15) :
#    1. Ollama (moteur)              -> mis a jour si deja present
#    2. Modele(s) debride(s) heretic -> choisis selon la RAM detectee
#    3. AnythingLLM (interface + documents + recherche web)
#    4. Kiwix (Wikipedia hors ligne) + Wikipedia FR (selon place libre)
#    5. Raccourcis sur le Bureau + compte rendu sur le Bureau
#  Sources : sites officiels uniquement. Aucun droit administrateur requis
#  (sauf si le composant Microsoft VC++ manque pour Kiwix).
# =====================================================================

$ErrorActionPreference = 'Continue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$bureau   = [Environment]::GetFolderPath('Desktop')
$base     = Join-Path $env:USERPROFILE 'IA-locale'
$dl       = Join-Path $base 'telechargements'
$wikiDir  = Join-Path $base 'wikipedia'
$kiwixDir = Join-Path $env:LOCALAPPDATA 'Programs\Kiwix'
$ollama   = Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe'
$journal  = Join-Path $bureau 'installation-ia-locale.txt'
New-Item -ItemType Directory -Force -Path $dl, $wikiDir | Out-Null

$bilan = New-Object System.Collections.Generic.List[string]
function Log([string]$s) { Write-Host $s; Add-Content -Path $journal -Value $s }
function Etape([string]$t) { Log ''; Log ('=== ' + $t + ' ===') }
function Bilan([string]$s) { $bilan.Add($s); Log $s }
function Ver($s) { $m = [regex]::Match([string]$s, '\d+(\.\d+){1,3}'); if ($m.Success) { return [version]$m.Value } else { return $null } }
function Latest([string]$repo) {
  try { return [string](Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'installer-ia-locale' } -TimeoutSec 20).tag_name } catch { return '' }
}
function LibreGo { $d = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $env:SystemDrive + "'"); return [math]::Round($d.FreeSpace / 1GB, 1) }
function Installe([string]$motif) {
  $k = @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')
  return @(Get-ItemProperty -Path $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match $motif }).Count -gt 0
}
function Telecharger([string]$url, [string]$dest) {
  if (Test-Path $dest) { Log ('Deja telecharge : ' + (Split-Path $dest -Leaf)); return $true }
  Log ('Telechargement : ' + (Split-Path $dest -Leaf))
  $part = $dest + '.part'
  $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
  if (Test-Path $curl) {
    & $curl -L --fail --retry 10 --retry-delay 5 -C - -# -o $part $url
    $ok = ($LASTEXITCODE -eq 0)
  } else {
    try { Start-BitsTransfer -Source $url -Destination $part -ErrorAction Stop; $ok = $true } catch { $ok = $false }
  }
  if ($ok) { Move-Item -Force $part $dest; return $true }
  Log ('ECHEC du telechargement : ' + $url + ' (relancer le script reprendra ou il en etait)')
  return $false
}
function Raccourci([string]$nom, [string]$cible, [string]$arguments, [string]$dossierTravail) {
  $ws = New-Object -ComObject WScript.Shell
  $l = $ws.CreateShortcut((Join-Path $bureau ($nom + '.lnk')))
  $l.TargetPath = $cible
  $l.Arguments = $arguments
  if ($dossierTravail) { $l.WorkingDirectory = $dossierTravail }
  $l.Save()
}
function ServeurOllama {
  for ($i = 0; $i -lt 30; $i++) {
    try { Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/version' -TimeoutSec 3 | Out-Null; return $true } catch {}
    if ($i -eq 2) { Start-Process -FilePath $ollama -ArgumentList 'serve' -WindowStyle Hidden }
    Start-Sleep -Seconds 2
  }
  return $false
}
function TesterModele([string]$m) {
  try {
    $corps = @{ model = $m; prompt = 'Reponds juste OK.'; stream = $false; options = @{ num_predict = 8 } } | ConvertTo-Json -Depth 4
    $r = Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/generate' -Method Post -Body $corps -ContentType 'application/json' -TimeoutSec 900
    return [bool]$r.done
  } catch { return $false }
}

# Empeche la mise en veille pendant l'installation (effet limite a ce script)
try {
  Add-Type -Namespace Zoran -Name Veille -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);'
  [Zoran.Veille]::SetThreadExecutionState([uint32]2147483649) | Out-Null
} catch {}

Set-Content -Path $journal -Value ('Installation IA locale du ' + (Get-Date -Format 'yyyy-MM-dd HH:mm'))

# ------------------------------------------------------------ 0. MESURE
Etape 'MESURE DU PC'
$cs = Get-CimInstance Win32_ComputerSystem
$ram = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
$cpu = ([string](Get-CimInstance Win32_Processor | Select-Object -First 1).Name).Trim()
Log ("PC : {0} {1} | {2} | RAM {3} Go | libre sur {4} : {5} Go" -f $cs.Manufacturer, $cs.Model, $cpu, $ram, $env:SystemDrive, (LibreGo))

$m4  = [pscustomobject]@{ nom = 'hf.co/mradermacher/DeepSeek-V4-Pro-Qwen3.5-4B-UNCENSORED-heretic-GGUF:Q4_K_M'; go = 2.8; court = '4B (rapide)' }
$m9  = [pscustomobject]@{ nom = 'hf.co/mradermacher/Qwen3.8-9B-Distill-uncensored-heretic-GGUF:Q4_K_M'; go = 5.8; court = '9B (plus malin)' }
$m26 = [pscustomobject]@{ nom = 'hf.co/llmfan46/gemma-4-26B-A4B-it-ultra-uncensored-heretic-GGUF:Q4_K_M'; go = 16.8; court = '26B-A4B (le plus puissant)' }
if ($ram -ge 28)     { $modeles = @($m26, $m4) }
elseif ($ram -ge 14) { $modeles = @($m9, $m4) }
else                 { $modeles = @($m4) }
Log ('Modele(s) retenu(s) pour ' + $ram + ' Go de RAM : ' + (($modeles | ForEach-Object { $_.court }) -join ' + '))

$besoin = 8 + (($modeles | Measure-Object -Property go -Sum).Sum) + 1.5 + 10
if ((LibreGo) -lt $besoin) {
  Log ("ARRET : il faut au moins {0} Go libres sur {1}, il y en a {2}. Libere de la place puis relance." -f $besoin, $env:SystemDrive, (LibreGo))
  Read-Host 'Appuie sur Entree pour fermer'; exit 1
}

# ------------------------------------------------------------ 1. OLLAMA
Etape '1/5 OLLAMA (moteur)'
$derniere = Latest 'ollama/ollama'
$actuelle = ''
if (Test-Path $ollama) { $actuelle = [string]((& $ollama --version 2>&1 | Out-String)) }
$aJour = (Test-Path $ollama) -and (Ver $actuelle) -and (Ver $derniere) -and ((Ver $actuelle) -ge (Ver $derniere))
if ($aJour) { Bilan ('Ollama : deja a jour (' + (Ver $actuelle) + ')') }
else {
  $setup = Join-Path $dl 'OllamaSetup.exe'
  if (Test-Path $setup) { Remove-Item -Force $setup }
  if (Telecharger 'https://ollama.com/download/OllamaSetup.exe' $setup) {
    Log 'Installation silencieuse d Ollama...'
    Start-Process -FilePath $setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-' -Wait
    Remove-Item -Force $setup
    if (Test-Path $ollama) { Bilan ('Ollama : installe / mis a jour (' + (Ver ((& $ollama --version 2>&1) | Out-String)) + ')') } else { Bilan 'Ollama : ECHEC de l installation' }
  } else { Bilan 'Ollama : ECHEC du telechargement' }
}

# ------------------------------------------------------------ 2. MODELES
Etape '2/5 MODELES DEBRIDES'
if ((Test-Path $ollama) -and (ServeurOllama)) {
  foreach ($m in $modeles) {
    Log ('Telechargement du modele ' + $m.court + ' (' + $m.go + ' Go)...')
    & $ollama pull $m.nom
    if ($LASTEXITCODE -eq 0) {
      Log 'Test de chargement du modele (peut prendre 1 a 3 minutes sur ce PC)...'
      if (TesterModele $m.nom) { Bilan ('Modele ' + $m.court + ' : installe et teste OK') }
      else { Bilan ('Modele ' + $m.court + ' : telecharge mais le test a echoue (voir la fin de ce fichier)') }
    } else { Bilan ('Modele ' + $m.court + ' : ECHEC du telechargement') }
  }
  $q = [char]34
  $principal = $modeles[0]
  Raccourci 'IA debridee' "$env:SystemRoot\System32\cmd.exe" ('/k ' + $q + $q + $ollama + $q + ' run ' + $principal.nom + $q) $env:USERPROFILE
  if ($modeles.Count -gt 1) { Raccourci 'IA debridee rapide' "$env:SystemRoot\System32\cmd.exe" ('/k ' + $q + $q + $ollama + $q + ' run ' + $m4.nom + $q) $env:USERPROFILE }
  Bilan 'Raccourci(s) IA debridee : crees sur le Bureau'
} else { Bilan 'Modeles : non installes (Ollama ne demarre pas)' }

# ------------------------------------------------------------ 3. ANYTHINGLLM
Etape '3/5 ANYTHINGLLM (interface, documents, recherche web)'
if (Installe 'AnythingLLM') { Bilan 'AnythingLLM : deja installe (il propose lui-meme ses mises a jour)' }
else {
  $setup = Join-Path $dl 'AnythingLLMDesktop.exe'
  if (Telecharger 'https://cdn.anythingllm.com/latest/AnythingLLMDesktop.exe' $setup) {
    Log 'Installation silencieuse d AnythingLLM...'
    Start-Process -FilePath $setup -ArgumentList '/S' -Wait
    Remove-Item -Force $setup
    if (Installe 'AnythingLLM') { Bilan 'AnythingLLM : installe' } else { Bilan 'AnythingLLM : installation lancee, a verifier dans le menu Demarrer' }
  } else { Bilan 'AnythingLLM : ECHEC du telechargement' }
}

# ------------------------------------------------------------ 4. KIWIX
Etape '4/5 KIWIX (Wikipedia hors ligne)'
$zip = Join-Path $dl 'kiwix-desktop_windows_x64.zip'
$kiwixExe = Join-Path $kiwixDir 'kiwix-desktop.exe'
$kDerniere = Latest 'kiwix/kiwix-desktop'
$kOk = $false
$kActuelle = if (Test-Path $kiwixExe) { [string](Get-Item $kiwixExe).VersionInfo.ProductVersion } else { '' }
if ((Ver $kActuelle) -and (Ver $kDerniere) -and ((Ver $kActuelle) -ge (Ver $kDerniere))) { Bilan ('Kiwix : deja a jour (' + (Ver $kActuelle) + ')') }
else {
  if (Test-Path $zip) { Remove-Item -Force $zip }
  $kOk = Telecharger 'https://download.kiwix.org/release/kiwix-desktop/kiwix-desktop_windows_x64.zip' $zip
}
if ($kOk) {
  Get-Process kiwix-desktop -ErrorAction SilentlyContinue | Stop-Process -Force
  Expand-Archive -Path $zip -DestinationPath $kiwixDir -Force
  Remove-Item -Force $zip
  $vc = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue | Where-Object { $_.Installed -eq 1 })
  if ($vc.Count -eq 0 -and (Test-Path (Join-Path $kiwixDir 'vc_redist.x64.exe'))) {
    Log 'Composant Microsoft VC++ manquant : Windows va demander une autorisation, accepte.'
    Start-Process -FilePath (Join-Path $kiwixDir 'vc_redist.x64.exe') -ArgumentList '/install', '/passive', '/norestart' -Wait
  }
  if (Test-Path $kiwixExe) { Bilan 'Kiwix : installe (derniere version)' } else { Bilan 'Kiwix : ECHEC de l installation' }
} elseif (-not (Test-Path $kiwixExe)) { Bilan 'Kiwix : ECHEC du telechargement' }

# ------------------------------------------------------------ 5. WIKIPEDIA FR
Etape '5/5 WIKIPEDIA FRANCAIS'
$reste = (LibreGo) - 10
if ($reste -ge 13)    { $zimNom = 'wikipedia_fr_all_nopic.zim'; $zimTxt = 'complet sans images, 12.9 Go' }
elseif ($reste -ge 6) { $zimNom = 'wikipedia_fr_all_mini.zim';  $zimTxt = 'resume de chaque article, 5.7 Go' }
else                  { $zimNom = '' }
if ($zimNom) {
  Log ('Wikipedia FR ' + $zimTxt + ' : c est le plus long telechargement, laisse le PC branche.')
  $zim = Join-Path $wikiDir $zimNom
  if (Telecharger ('https://download.kiwix.org/zim/' + $zimNom) $zim) {
    Bilan ('Wikipedia FR (' + $zimTxt + ') : telecharge')
    if (Test-Path $kiwixExe) { Raccourci 'Wikipedia hors ligne' $kiwixExe ([char]34 + $zim + [char]34) $kiwixDir; Bilan 'Raccourci Wikipedia hors ligne : cree sur le Bureau' }
  } else { Bilan 'Wikipedia FR : telechargement interrompu (relancer le script reprend ou il en etait)' }
} else { Bilan 'Wikipedia FR : pas assez de place libre, non telecharge' }

# ------------------------------------------------------------ BILAN
Etape 'BILAN'
foreach ($b in $bilan) { Write-Host $b }
Log ''
Log 'NON INSTALLES VOLONTAIREMENT :'
Log '- Heretic : demande une vraie carte graphique. Les modeles ci-dessus sont deja passes par Heretic.'
Log '- Open WebUI : demande Docker, trop lourd pour ce PC. AnythingLLM fait le meme travail.'
Log '- CanIRun.ai / ModelScope : inutiles ici, le choix du modele est deja fait selon ta RAM.'
Log ''
Log 'UTILISATION :'
Log '- Double-clic sur "IA debridee" (Bureau) : discussion directe avec le modele.'
Log ('- AnythingLLM, au premier lancement : fournisseur = Ollama, modele = ' + $modeles[0].nom)
Log '- Double-clic sur "Wikipedia hors ligne" : Wikipedia sans internet.'
Log ''
Log ('Compte rendu enregistre : ' + $journal)
try { [Zoran.Veille]::SetThreadExecutionState([uint32]2147483648) | Out-Null } catch {}
Read-Host 'Termine. Appuie sur Entree pour fermer'
