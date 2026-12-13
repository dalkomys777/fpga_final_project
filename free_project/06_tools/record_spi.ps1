param([string]$Port, [int]$Seconds=55, [string]$FromCsv)
$ErrorActionPreference='Stop'
$outDir=Join-Path $PSScriptRoot '..\evidence\serial'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
if (!$FromCsv) {
    $ports=@([IO.Ports.SerialPort]::GetPortNames() | Sort-Object)
    Write-Host ('Available ports: ' + ($ports -join ', '))
    if (!$Port) { $Port=Read-Host 'Enter STM ST-LINK COM port (example COM5)' }
    if ($Port -notin $ports) { throw 'Selected COM port is not present.' }
    $serial=[IO.Ports.SerialPort]::new($Port,115200,[IO.Ports.Parity]::None,8,[IO.Ports.StopBits]::One)
    $serial.ReadTimeout=500
    $serial.NewLine="`n"
    $serial.DtrEnable=$false
    $serial.RtsEnable=$false
    $stamp=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
    $csv=Join-Path $outDir ($stamp+'.csv')
    $raw=Join-Path $outDir ($stamp+'_raw.txt')
    $writer=$null; $rawWriter=$null
    $started=$false; $count=0; $lastRecord=-1; $gaps=0
    try {
        $serial.Open()
        $writer=[IO.StreamWriter]::new($csv,$false,[Text.UTF8Encoding]::new($false))
        $rawWriter=[IO.StreamWriter]::new($raw,$false,[Text.UTF8Encoding]::new($false))
        $writer.WriteLine('record,elapsed_ms,phase,tx_sample,hal_status,tx_ok,tx_errors')
        Write-Host 'READY: press STM RESET now, then FPGA SW1 within 10 seconds.'
        Write-Host 'Keep this window open. Capture stops at 55 seconds by default.'
        $watch=[Diagnostics.Stopwatch]::StartNew()
        while ($watch.Elapsed.TotalSeconds -lt ($Seconds+120)) {
            try { $line=$serial.ReadLine().Trim() } catch [TimeoutException] { continue }
            $rawWriter.WriteLine($line)
            if ($line -eq '#SPI_LOG_V1') {
                if ($started) { throw 'STM restarted during capture. Run capture again.' }
                $started=$true
                Write-Host 'New STM run detected. Recording...'
                continue
            }
            if (!$started -or $line -notmatch '^\d+,\d+,\d+,\d+,\d+,\d+,\d+$') { continue }
            $v=$line.Split(',')
            if ([long]$v[0] -ne ($lastRecord+1)) { $gaps++ }
            $lastRecord=[long]$v[0]
            $writer.WriteLine($line); $writer.Flush(); $count++
            if ([long]$v[1] -ge ($Seconds*1000)) { break }
        }
        if (!$started -or $count -eq 0) { throw 'No new CSV run received. Check port, firmware, Continue and STM RESET.' }
        if ([long]$v[1] -lt ($Seconds*1000)) { throw 'Capture timed out; partial CSV retained.' }
        Write-Host "Saved $count records. Record discontinuities: $gaps"
    } finally {
        if ($writer) { $writer.Dispose() }; if ($rawWriter) { $rawWriter.Dispose() }
        $serial.Dispose()
    }
} else { $csv=(Resolve-Path -LiteralPath $FromCsv).Path }
$rows=@(Import-Csv -LiteralPath $csv)
if ($rows.Count -eq 0) { throw 'CSV contains no data.' }
$maxMs=[double]($rows | Measure-Object elapsed_ms -Maximum).Maximum
if ($maxMs -le 0) { throw 'Invalid timestamps.' }
$ci=[Globalization.CultureInfo]::InvariantCulture
$points=foreach($r in $rows) {
    $x=60+900*[double]$r.elapsed_ms/$maxMs
    $y=340-300*[double]$r.tx_sample/4095
    $x.ToString('F2',$ci)+','+$y.ToString('F2',$ci)
}
$errors=@($rows | Where-Object { [int]$_.hal_status -ne 0 }).Count
$duration=($maxMs/1000).ToString('F2',$ci)
$html=[IO.Path]::ChangeExtension($csv,'.html')
$content=@"
<!doctype html><html lang="en"><meta charset="utf-8"><title>STM SPI transmit log</title>
<body style="font-family:Arial;max-width:1100px;margin:30px auto">
<h1>STM SPI transmitted test values</h1>
<p>Recorded from STM UART. Not FPGA received/filtered values; endpoint detection is not recorded.</p>
<p>Duration: $duration s; rows: $($rows.Count); HAL transmit failures: $errors.</p>
<svg viewBox="0 0 1000 400" role="img" aria-label="STM transmitted value versus elapsed time">
<path d="M60 35V340H960" fill="none" stroke="black"/>
<text x="5" y="40">4095</text><text x="35" y="345">0</text>
<text x="60" y="365">0 s</text><text x="890" y="365">$duration s</text>
<text x="360" y="395">Elapsed time since STM initialization</text>
<polyline points="$($points -join ' ')" fill="none" stroke="#1769aa" stroke-width="1.4"/>
</svg><p>Phases: 0 startup low; 1 high; 2 short dip; 3 recovery; 4 noise;
5 high; 6 falling ramp; 7 low; 8 high recovery; 9 final low.</p></body></html>
"@
[IO.File]::WriteAllText($html,$content,[Text.UTF8Encoding]::new($false))
Write-Host "CSV: $csv"
Write-Host "Graph: $html"
