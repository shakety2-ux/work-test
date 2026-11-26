# mimihome 공유기 느림 진단 (Windows PowerShell)
# 실행: PowerShell에서  powershell -ExecutionPolicy Bypass -File .\check-mimihome.ps1
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$issues = New-Object System.Collections.ArrayList
function Bad($m)  { [void]$issues.Add($m); Write-Host "  [문제] $m" -ForegroundColor Red }
function Warn($m) { [void]$issues.Add($m); Write-Host "  [주의] $m" -ForegroundColor Yellow }
function Ok($m)   { Write-Host "  [정상] $m" -ForegroundColor Green }
function Head($m) { Write-Host "`n== $m ==" -ForegroundColor Cyan }

function PingStats($target, $count) {
  $r = Test-Connection -ComputerName $target -Count $count -ErrorAction SilentlyContinue
  $ok = @($r).Count
  $times = @($r | ForEach-Object { if ($_.ResponseTime -ne $null) { $_.ResponseTime } else { $_.Latency } })
  $avg = if ($ok) { [math]::Round(($times | Measure-Object -Average).Average,1) } else { $null }
  $max = if ($ok) { ($times | Measure-Object -Maximum).Maximum } else { $null }
  $jit = 0; if ($ok -gt 1) { $d=@(); for($i=1;$i -lt $times.Count;$i++){ $d += [math]::Abs($times[$i]-$times[$i-1]) }; $jit=[math]::Round(($d|Measure-Object -Average).Average,1) }
  [pscustomobject]@{ Loss = [math]::Round(100*($count-$ok)/$count); Avg=$avg; Max=$max; Jitter=$jit }
}

Head "1. Wi-Fi 연결 상태"
$w = netsh wlan show interfaces | Out-String
if ($w -match 'SSID\s*:\s*(.+)') {
  $ssid = $Matches[1].Trim(); Write-Host "  SSID: $ssid"
  if ($ssid -notmatch 'mimihome') { Warn "지금 mimihome이 아닌 '$ssid'에 연결되어 있음" }
  $sig = if ($w -match '(?:신호|Signal)\s*:\s*(\d+)%') { [int]$Matches[1] } else { $null }
  $ch  = if ($w -match '(?:채널|Channel)\s*:\s*(\d+)') { [int]$Matches[1] } else { $null }
  $rx  = if ($w -match '(?:수신 속도|Receive rate).*?:\s*([\d\.]+)') { [double]$Matches[1] } else { $null }
  $rt  = if ($w -match '(?:무선 유형|Radio type)\s*:\s*(.+)') { $Matches[1].Trim() } else { '' }
  Write-Host "  신호 $sig% / 채널 $ch / 링크속도 $rx Mbps / $rt"
  if ($sig -ne $null) { if ($sig -lt 50) { Bad "와이파이 신호 약함($sig%) - 공유기와 거리/벽/위치 문제" } elseif ($sig -lt 70) { Warn "신호 보통($sig%)" } else { Ok "신호 양호($sig%)" } }
  if ($ch -ne $null -and $ch -le 14) { Warn "2.4GHz(채널 $ch)에 연결됨 - 느리고 간섭 많음. 5GHz(mimihome_5G 등)로 연결 권장" }
  if ($rx -ne $null -and $rx -lt 100) { Bad "무선 링크속도 ${rx}Mbps로 낮음" }
  Write-Host "`n  주변 같은 채널 와이파이 수:"
  $nets = netsh wlan show networks mode=bssid | Out-String
  $chs = [regex]::Matches($nets, '(?:채널|Channel)\s*:\s*(\d+)') | ForEach-Object { [int]$_.Groups[1].Value }
  $same = @($chs | Where-Object { $_ -eq $ch }).Count - 1
  Write-Host "  주변 AP $($chs.Count)개, 같은 채널($ch) $same개"
  if ($same -ge 3) { Warn "같은 채널에 다른 와이파이 $same개 - 공유기 설정에서 채널 변경 권장" }
} else { Write-Host "  유선 연결이거나 Wi-Fi 정보를 못 읽음" }

Head "2. 공유기까지 (내부망)"
$gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric | Select-Object -First 1).NextHop
Write-Host "  공유기 주소: $gw"
$g = PingStats $gw 30
Write-Host "  손실 $($g.Loss)% / 평균 $($g.Avg)ms / 최대 $($g.Max)ms / 지터 $($g.Jitter)ms"
if ($g.Loss -gt 0) { Bad "공유기까지 패킷 손실 $($g.Loss)% - 무선 품질 또는 공유기 과부하" }
if ($g.Avg -gt 10) { Bad "공유기까지 평균 $($g.Avg)ms (정상 1~5ms) - 무선 구간 문제" } elseif ($g.Max -gt 50) { Warn "공유기 응답이 가끔 튐(최대 $($g.Max)ms)" } else { Ok "공유기 응답 정상" }

Head "3. 인터넷까지 (외부망)"
foreach ($t in '8.8.8.8','1.1.1.1') {
  $e = PingStats $t 30
  Write-Host "  $t : 손실 $($e.Loss)% / 평균 $($e.Avg)ms / 최대 $($e.Max)ms / 지터 $($e.Jitter)ms"
  if ($e.Loss -gt 1) { Bad "$t 패킷 손실 $($e.Loss)%" }
  if ($e.Avg -ne $null -and $g.Avg -ne $null -and ($e.Avg - $g.Avg) -gt 40) { Bad "공유기 이후 구간 지연 큼($t $($e.Avg)ms) - 통신사 회선/모뎀 쪽 의심" }
}

Head "4. DNS 응답 속도"
$dnsSrv = (Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses } | Select-Object -First 1).ServerAddresses[0]
foreach ($s in @($dnsSrv,'1.1.1.1','8.8.8.8')) {
  $ms = @(); foreach ($h in 'naver.com','google.com','youtube.com') { $ms += (Measure-Command { Resolve-DnsName $h -Server $s -DnsOnly -NoHostsFile -QuickTimeout | Out-Null }).TotalMilliseconds }
  $a = [math]::Round(($ms|Measure-Object -Average).Average)
  Write-Host "  $s : 평균 ${a}ms"
  if ($s -eq $dnsSrv) { $cur = $a }
}
if ($cur -gt 100) { Bad "현재 DNS($dnsSrv)가 느림(${cur}ms) - 공유기 DNS를 1.1.1.1/8.8.8.8로 변경 권장" } else { Ok "DNS 속도 정상" }

Head "5. 다운로드 속도 + 부하 시 지연(버퍼블로트)"
$job = Start-Job { Test-Connection 1.1.1.1 -Count 15 | ForEach-Object { if ($_.ResponseTime -ne $null) { $_.ResponseTime } else { $_.Latency } } }
$sw = [Diagnostics.Stopwatch]::StartNew()
$tmp = "$env:TEMP\mimi_speed.bin"
(New-Object Net.WebClient).DownloadFile('https://speed.cloudflare.com/__down?bytes=100000000', $tmp)
$sw.Stop(); $size = (Get-Item $tmp).Length; Remove-Item $tmp
$mbps = [math]::Round($size*8/$sw.Elapsed.TotalSeconds/1e6,1)
$load = Receive-Job -Wait $job; $lavg = [math]::Round(($load|Measure-Object -Average).Average,1)
Write-Host "  다운로드: $mbps Mbps   /   다운로드 중 핑: 평균 ${lavg}ms"
if ($mbps -lt 50) { Bad "다운로드 $mbps Mbps로 낮음 (가입 속도와 비교해보세요)" } else { Ok "다운로드 $mbps Mbps" }
if ($lavg -gt 100) { Bad "다운로드 중 지연 급증(${lavg}ms) - 버퍼블로트. 공유기 QoS/SQM 켜기 권장" }

Head "6. 기타"
$arp = @(arp -a | Select-String 'dynamic|동적').Count
Write-Host "  같은 망 장치 수(ARP): 약 $arp대"
if ($arp -gt 25) { Warn "연결 장치가 많음($arp대) - 대역폭 경쟁 가능" }
$hops = tracert -d -h 4 -w 800 8.8.8.8 | Select-String '^\s+\d' ; $hops | ForEach-Object { Write-Host "  $_" }
$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
Write-Host "  어댑터: $($nic.InterfaceDescription) / $($nic.LinkSpeed)"
if ($nic.LinkSpeed -eq '100 Mbps') { Bad "유선 링크가 100Mbps - 랜선(Cat5) 또는 포트 문제" }

Head "결과 요약"
if ($issues.Count -eq 0) { Write-Host "  발견된 문제 없음 (느린 원인이 특정 시간대/기기라면 그때 다시 실행)" -ForegroundColor Green }
else { $i=1; $issues | ForEach-Object { Write-Host "  $i. $_"; $i++ } }
$out = "$env:USERPROFILE\Desktop\mimihome-진단결과.txt"
"mimihome 진단 $(Get-Date)`r`n" + ($issues -join "`r`n") | Out-File $out -Encoding utf8
Write-Host "`n  요약 저장: $out"
