#!/usr/bin/env bash
# mimihome 공유기 느림 진단 (macOS / Linux)   실행: bash check-mimihome.sh
issues=()
bad(){ issues+=("$1"); echo "  [문제] $1"; }
ok(){ echo "  [정상] $1"; }
head(){ echo; echo "== $1 =="; }
pingstat(){ # host count -> "loss avg max"
  out=$(ping -c "$2" -i 0.2 "$1" 2>/dev/null)
  loss=$(echo "$out" | grep -oE '[0-9.]+% packet loss' | grep -oE '^[0-9.]+' | cut -d. -f1)
  read -r avg max < <(echo "$out" | awk -F'/' '/min\/avg|round-trip|rtt/{print $5, $6}')
  echo "${loss:-100} ${avg:-0} ${max:-0}"
}
gt(){ awk "BEGIN{exit !($1 > $2)}"; }

head "1. Wi-Fi"
if [[ "$(uname)" == Darwin ]]; then
  system_profiler SPAirPortDataType 2>/dev/null | awk '/Current Network Information/{f=1} f&&/PHY Mode|Channel|Signal|Transmit Rate/{print "  "$0} /Other Local/{exit}'
  ch=$(system_profiler SPAirPortDataType 2>/dev/null | awk '/Current Network/{f=1} f&&/Channel/{print $2; exit}')
  gw=$(route -n get default | awk '/gateway/{print $2}')
else
  command -v iw >/dev/null && iw dev 2>/dev/null | awk '/Interface/{print $2}' | while read -r i; do iw dev "$i" link | sed 's/^/  /'; done
  ch=$(iw dev 2>/dev/null | awk '/channel/{print $2; exit}')
  gw=$(ip route | awk '/default/{print $3; exit}')
fi
[[ -n "$ch" && "$ch" -le 14 ]] && bad "2.4GHz(채널 $ch)에 연결됨 - 5GHz 권장"

head "2. 공유기($gw)까지"
read -r l a m < <(pingstat "$gw" 30); echo "  손실 $l% / 평균 ${a}ms / 최대 ${m}ms"
[[ $l -gt 0 ]] && bad "공유기까지 패킷 손실 $l%"
gt "$a" 10 && bad "공유기까지 평균 ${a}ms (정상 1~5ms) - 무선 구간 문제" || ok "공유기 응답"
ga=$a

head "3. 인터넷"
for t in 8.8.8.8 1.1.1.1; do
  read -r l a m < <(pingstat $t 30); echo "  $t: 손실 $l% / 평균 ${a}ms / 최대 ${m}ms"
  [[ $l -gt 1 ]] && bad "$t 손실 $l%"
  gt "$(awk "BEGIN{print $a-$ga}")" 40 && bad "공유기 이후 지연 큼 - 통신사 회선/모뎀 의심"
done

head "4. DNS"
for h in naver.com google.com youtube.com; do
  t=$(dig "$h" 2>/dev/null | awk '/Query time/{print $4}'); echo "  $h: ${t}ms (현재 DNS)"
  [[ -n "$t" && $t -gt 100 ]] && bad "DNS 느림($h ${t}ms) - 1.1.1.1 등으로 변경 권장"
done

head "5. 다운로드 속도 + 부하 시 지연"
ping -c 15 -i 0.5 1.1.1.1 > /tmp/mimi_load.txt 2>&1 &
sp=$(curl -s -o /dev/null -w '%{speed_download}' 'https://speed.cloudflare.com/__down?bytes=100000000')
wait
mbps=$(awk "BEGIN{printf \"%.1f\", $sp*8/1e6}")
la=$(awk -F'/' '/min\/avg|round-trip|rtt/{print $5}' /tmp/mimi_load.txt)
echo "  다운로드 ${mbps}Mbps / 다운로드 중 핑 ${la}ms"
gt "$mbps" 50 && ok "다운로드 속도" || bad "다운로드 ${mbps}Mbps로 낮음"
gt "${la:-0}" 100 && bad "다운로드 중 지연 급증(${la}ms) - 버퍼블로트, 공유기 QoS/SQM 권장"

head "결과 요약"
[[ ${#issues[@]} -eq 0 ]] && echo "  발견된 문제 없음" || printf '  - %s\n' "${issues[@]}"
