param([string]$Port, [int]$Seconds=55, [string]$FromCsv)
$ErrorActionPreference='Stop'
$outDir=Join-Path $PSScriptRoot '..\evidence\sensor'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
if (!$FromCsv) {
    $ports=@([IO.Ports.SerialPort]::GetPortNames() | Sort-Object)
    Write-Host ('Available ports: ' + ($ports -join ', '))
    if (!$Port) { $Port=Read-Host 'Enter STM ST-LINK COM port (example COM5)' }
    if ($Port -notin $ports) { throw 'Selected COM port is not present.' }
    $serial=[IO.Ports.SerialPort]::new($Port,115200,[IO.Ports.Parity]::None,8,[IO.Ports.StopBits]::One)
    $serial.ReadTimeout=500
    $serial.ReadBufferSize=65536
    $serial.NewLine="`n"
    $serial.DtrEnable=$false
    $serial.RtsEnable=$false
    $stamp=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
    $csv=Join-Path $outDir ($stamp+'.csv')
    $raw=Join-Path $outDir ($stamp+'_raw.txt')
    $writer=$null; $rawWriter=$null
    $captureWatch=$null; $segment=0; $firstMs=$null; $started=$false; $count=0; $lastRecord=-1; $gaps=0
    try {
        $serial.Open()
        $serial.DiscardInBuffer()
        # Discard the initial potentially partial line.
        try { [void]$serial.ReadLine() } catch [TimeoutException] {}
        $writer=[IO.StreamWriter]::new($csv,$false,[Text.UTF8Encoding]::new($false))
        $rawWriter=[IO.StreamWriter]::new($raw,$false,[Text.UTF8Encoding]::new($false))
        $writer.WriteLine('record,elapsed_ms,ambient,illuminated,difference,adc_ok,spi_status,clipped,adc_errors,spi_errors,endpoint,endpoint_ms,segment,pc_elapsed_ms')
        Write-Host 'READY: keep STM running. Recording starts with the next sensor row. Do not reset during capture.'
        Write-Host 'Keep this window open. Capture stops at 55 seconds by default.'
        $watch=[Diagnostics.Stopwatch]::StartNew()
        while ($watch.Elapsed.TotalSeconds -lt ($Seconds+120)) {
            try { $line=$serial.ReadLine().Trim() } catch [TimeoutException] { continue }
            $rawWriter.WriteLine($line)
            if ($line -in @('#SENSOR_LOG_V1','#SENSOR_LOG_V2')) {
                if ($started) { Write-Host 'WARNING: boot marker received; continuity will be checked.' }
                $started=$true
                Write-Host 'New STM run detected. Recording...'
                continue
            }
            if ($line -notmatch '^\d+(,\d+){9}((,[01]),\d+)?$') { continue }
            $v=$line.Split(',')
            if ($v.Count -eq 10) { $line += ',,' } # Legacy endpoint unknown
            if ($null -eq $firstMs) { $captureWatch=[Diagnostics.Stopwatch]::StartNew(); $firstMs=[long]$v[1]; $lastRecord=[long]$v[0]-1; $started=$true; Write-Host 'Sensor data received. Recording 55 seconds from now...' }
            if ([long]$v[0] -le $lastRecord) { $segment++; Write-Host ('WARNING: sequence moved backwards. New segment ' + $segment) }
            if ([long]$v[0] -ne ($lastRecord+1)) { $gaps++ }
            $lastRecord=[long]$v[0]
            $writer.WriteLine($line + ',' + $segment + ',' + $captureWatch.ElapsedMilliseconds); $count++
            if ($captureWatch.Elapsed.TotalSeconds -ge $Seconds) { break }
        }
        if (!$started -or $count -eq 0) { throw 'No new CSV run received. Check port, firmware, Continue and STM RESET.' }
        if ($captureWatch.Elapsed.TotalSeconds -lt $Seconds) { throw 'Capture timed out; partial CSV retained.' }
        Write-Host "Saved $count records. Record discontinuities: $gaps; backward segments: $segment (nonzero requires review)"
    } finally {
        if ($writer) { $writer.Dispose() }; if ($rawWriter) { $rawWriter.Dispose() }
        $serial.Dispose()
    }
} else { $csv=(Resolve-Path -LiteralPath $FromCsv).Path }
$rows=@(Import-Csv -LiteralPath $csv)
if ($rows.Count -eq 0) { throw 'CSV contains no data.' }
$timeField=if ($rows[0].PSObject.Properties.Name -contains 'pc_elapsed_ms') { 'pc_elapsed_ms' } else { 'elapsed_ms' }
$maxMs=[double]($rows | Measure-Object $timeField -Maximum).Maximum
if ($maxMs -le 0) { throw 'Invalid timestamps.' }
$ci=[Globalization.CultureInfo]::InvariantCulture
$points=foreach($r in $rows) {
    $x=60+900*[double]$r.$timeField/$maxMs
    $y=340-300*[double]$r.difference/4095
    $x.ToString('F2',$ci)+','+$y.ToString('F2',$ci)
}
$errors=@($rows | Where-Object { [int]$_.spi_status -ne 0 }).Count
$duration=($maxMs/1000).ToString('F2',$ci)
$html=[IO.Path]::ChangeExtension($csv,'.html')
$content=@"
<!doctype html><html lang="en"><meta charset="utf-8"><title>Optical sensor log</title>
<body style="font-family:Arial;max-width:1100px;margin:30px auto">
<h1>Optical sensor: LED-on minus LED-off</h1>
<p>Measured ADC difference (0..4095 counts). Not FPGA filtered data. adc_ok=0 means ADC failure; clipped=1 means saturation; spi_status=255 means not sent.</p>
<p>Duration: $duration s; rows: $($rows.Count); Non-transmitted or failed SPI rows: $errors.</p>
<svg viewBox="0 0 1000 400" role="img" aria-label="STM transmitted value versus elapsed time">
<path d="M60 35V340H960" fill="none" stroke="black"/>
<text x="5" y="40">4095</text><text x="35" y="345">0</text>
<text x="60" y="365">0 s</text><text x="890" y="365">$duration s</text>
<text x="360" y="395">Capture time (PC clock for new logs)</text>
<polyline points="$($points -join ' ')" fill="none" stroke="#1769aa" stroke-width="1.4"/>
</svg><p>CSV includes ambient, illuminated, difference and error flags.
Curve includes invalid pairs; review adc_ok, clipped and segment. A segment change means discontinuity, not a valid sensor transition.</p></body></html>
"@
[IO.File]::WriteAllText($html,$content,[Text.UTF8Encoding]::new($false))
Write-Host "CSV: $csv"
Write-Host "Graph: $html"
