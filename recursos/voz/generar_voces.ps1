# Genera las grabaciones que trae la app (app-movil/assets/voz) con la voz en espanol de Windows.
# Se corre solo si cambian las frases:
#   powershell.exe -ExecutionPolicy Bypass -File recursos/voz/generar_voces.ps1
# Necesita la voz es-MX de Windows (Microsoft Sabina). Tambien se pueden reemplazar los .wav por
# grabaciones propias con los mismos nombres.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech

$frases = [ordered]@{
    'completo'                       = 'Equipo completo, puede pasar.'
    'falta_gorra'                    = 'Falta gorra.'
    'falta_cubrebocas'               = 'Falta cubrebocas.'
    'falta_mandil'                   = 'Falta mandil.'
    'falta_gorra_cubrebocas'         = 'Falta gorra y cubrebocas.'
    'falta_gorra_mandil'             = 'Falta gorra y mandil.'
    'falta_cubrebocas_mandil'        = 'Falta cubrebocas y mandil.'
    'falta_gorra_cubrebocas_mandil'  = 'Falta gorra, cubrebocas y mandil.'
    'error'                          = 'No se pudo verificar.'
}

$destino = (Resolve-Path (Join-Path $PSScriptRoot '..\..\app-movil\assets\voz')).Path
$formato = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(22050, 'Sixteen', 'Mono')
$voz = New-Object System.Speech.Synthesis.SpeechSynthesizer
$voz.SelectVoiceByHints('NotSet', 'NotSet', 0, [Globalization.CultureInfo]'es-MX')
if ($voz.Voice.Culture.TwoLetterISOLanguageName -ne 'es') { throw 'Windows no tiene una voz en espanol instalada.' }
foreach ($f in $frases.GetEnumerator()) {
    $voz.SetOutputToWaveFile((Join-Path $destino "$($f.Key).wav"), $formato)
    $voz.Speak($f.Value)
}
$voz.Dispose()
