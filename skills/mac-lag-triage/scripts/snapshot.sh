#!/bin/bash
# Read-only snapshot of why this Mac is slow. Kills nothing, needs no sudo.
# Usage: snapshot.sh [--top N]
set -u
TOPN=12
[ "${1:-}" = "--top" ] && TOPN="${2:-12}"

hr() { printf '\n=== %s ===\n' "$1"; }

hr "LOAD (cores: $(sysctl -n hw.ncpu), RAM: $(( $(sysctl -n hw.memsize) / 1073741824 )) GB)"
uptime

hr "CPU / MEMORY (2nd top sample; the 1st is inaccurate on macOS)"
top -l 2 -n 0 -s 1 | grep -E '^(CPU usage|PhysMem|VM:)' | tail -n 3
sysctl -n vm.swapusage | sed 's/^/swap: /'
memory_pressure 2>/dev/null | tail -n 1

hr "THERMAL / POWER"
pmset -g therm 2>/dev/null | grep -v '^$'
pmset -g batt 2>/dev/null | tail -n +2

hr "DISK"
df -h / | tail -n 1
iostat -d -c 2 -w 1 2>/dev/null | tail -n 1 | sed 's/^/iostat (KB\/t tps MB\/s): /'

hr "TOP $TOPN BY CPU (etime = how long it has run; many seconds-old processes = something keeps spawning them)"
ps -Ao pid,ppid,%cpu,rss,etime,comm -r | head -n $((TOPN + 1)) | awk 'NR==1{printf "%7s %7s %6s %7s %12s  %s\n","PID","PPID","%CPU","RSS","ELAPSED","COMMAND";next}{c=$6; for(i=7;i<=NF;i++)c=c" "$i; printf "%7s %7s %6s %6dM %12s  %s\n",$1,$2,$3,$4/1024,$5,substr(c,1,110)}'

hr "TOP $TOPN BY MEMORY (RSS)"
ps -Ao pid,ppid,%cpu,rss,etime,comm -m | head -n $((TOPN + 1)) | awk 'NR==1{printf "%7s %7s %6s %7s %12s  %s\n","PID","PPID","%CPU","RSS","ELAPSED","COMMAND";next}{c=$6; for(i=7;i<=NF;i++)c=c" "$i; printf "%7s %7s %6s %6dM %12s  %s\n",$1,$2,$3,$4/1024,$5,substr(c,1,110)}'

hr "PROCESS SWARMS (same command name, count >= 4, total CPU / RSS)"
ps -Ao %cpu=,rss=,comm= | awk '{c=$3; for(i=4;i<=NF;i++)c=c" "$i; n=split(c,a,"/"); k=a[n]; cnt[k]++; cpu[k]+=$1; mem[k]+=$2}
  END{for(k in cnt) if(cnt[k]>=4) printf "%5d procs  %7.1f%% CPU  %7dM  %s\n", cnt[k], cpu[k], mem[k]/1024, k}' | sort -k3 -nr | head -n 10

hr "ANCESTRY OF THE TOP 5 CPU CONSUMERS (who launched them)"
for pid in $(ps -Ao pid=,%cpu= -r | awk '$1!=0{print $1}' | head -n 5); do
  echo "-- pid $pid"
  p=$pid; depth=0
  while [ -n "$p" ] && [ "$p" -gt 1 ] && [ $depth -lt 12 ]; do
    line=$(ps -o pid=,etime=,args= -p "$p" 2>/dev/null | cut -c1-170) || break
    [ -z "$line" ] && break
    printf '%*s%s\n' $((depth * 2)) '' "$line"
    p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
    depth=$((depth + 1))
  done
done

hr "VMs / DOCKER (allocated vs actually used)"
ps -Ao rss=,args= | grep -iE '[V]irtualization.VirtualMachine|[c]om.docker.virtualization|[O]rbStack|[q]emu' \
  | awk '{printf "%6dM  ", $1/1024; $1=""; print substr($0,1,120)}'
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  echo "docker VM memory limit: $(docker info --format '{{.MemTotal}}' | awk '{printf "%.1f GB", $1/1073741824}')"
  docker stats --no-stream --format '  {{.Name}}  cpu {{.CPUPerc}}  mem {{.MemUsage}}' 2>/dev/null
fi

hr "SCREEN RECORDING / INDEXING HINTS"
pgrep -lx replayd >/dev/null && echo "replayd running: something is recording or sharing the screen"
ps -Ao %cpu=,comm= | awk '$2 ~ /(mds|mds_stores|mdworker|fseventsd|backupd|bird|cloudd|photoanalysisd|mediaanalysisd)$/ && $1>5 {print "  busy:", $0}'

echo
echo "(snapshot done; nothing was changed)"
