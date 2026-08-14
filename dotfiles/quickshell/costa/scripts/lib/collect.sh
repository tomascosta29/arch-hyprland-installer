# Shared sampling helpers for Costa Quickshell telemetry emitters.
# shellcheck shell=bash
#
# Requires: lib/hwmon.sh already sourced by the caller.

sample_cpu_counters() {
  local user nice system idle iowait irq softirq steal
  read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
  CPU_TOTAL=$((user + nice + system + idle + iowait + irq + softirq + steal))
  CPU_IDLE=$((idle + iowait))
}

sample_memory_gib() {
  read -r MEM_USED_GIB MEM_TOTAL_GIB < <(
    awk '
      /MemTotal/ { total = $2 }
      /MemAvailable/ { available = $2 }
      END {
        used = (total - available) / 1024 / 1024
        total_gib = total / 1024 / 1024
        printf "%.1fG %.0fG\n", used, total_gib
      }
    ' /proc/meminfo
  )
}

sample_swap_gib() {
  local swap_total swap_free
  read -r swap_total swap_free < <(
    awk '/SwapTotal/ { total=$2 } /SwapFree/ { free=$2 } END { print total+0, free+0 }' /proc/meminfo
  )
  if [[ "${swap_total}" =~ ^[0-9]+$ && "${swap_total}" -gt 0 ]]; then
    SWAP_USED_GIB=$(( (swap_total - swap_free) / 1024 / 1024 ))
    SWAP_TOTAL_GIB=$(( swap_total / 1024 / 1024 ))
  else
    SWAP_USED_GIB=0
    SWAP_TOTAL_GIB=0
  fi
}

sample_load_avg() {
  read -r LOAD_AVG _ _ < /proc/loadavg
}

sample_uptime_seconds() {
  local raw
  read -r raw _ < /proc/uptime
  UPTIME_SECONDS="${raw%.*}"
  [[ "${UPTIME_SECONDS}" =~ ^[0-9]+$ ]] || UPTIME_SECONDS=0
}

sample_disk_gib() {
  DISK_FREE_GIB="$(
    df -BG --output=avail / 2>/dev/null |
      awk 'NR == 2 { gsub(/[[:space:]]|G/, "", $1); print $1 }'
  )"
  [[ "${DISK_FREE_GIB}" =~ ^[0-9]+$ ]] || DISK_FREE_GIB=0

  DISK_TOTAL_GIB="$(
    df -BG --output=size / 2>/dev/null |
      awk 'NR == 2 { gsub(/[[:space:]]|G/, "", $1); print $1 }'
  )"
  [[ "${DISK_TOTAL_GIB}" =~ ^[0-9]+$ ]] || DISK_TOTAL_GIB=0
}

sample_zram_bytes() {
  ZRAM_USED_BYTES=0
  if [[ -r /sys/block/zram0/mm_stat ]]; then
    read -r ZRAM_USED_BYTES _ < /sys/block/zram0/mm_stat
    [[ "${ZRAM_USED_BYTES}" =~ ^[0-9]+$ ]] || ZRAM_USED_BYTES=0
  fi
}

sample_gpu_display() {
  GPU_DISPLAY="—"
  GPU_TEMP_DISPLAY="—"
  VRAM_USED_DISPLAY="—"
  VRAM_TOTAL_DISPLAY="—"
  GPU_POWER_DISPLAY=""
  GPU_FAN_DISPLAY=""

  if detect_amd_gpu; then
    GPU_DISPLAY="${GPU_BUSY_RAW}"
    GPU_TEMP_DISPLAY="${GPU_TEMP_RAW}"
    VRAM_USED_DISPLAY="${VRAM_USED_RAW}"
    VRAM_TOTAL_DISPLAY="${VRAM_TOTAL_RAW}"
    GPU_POWER_DISPLAY="${GPU_POWER_RAW}"
    GPU_FAN_DISPLAY="${GPU_FAN_RAW}"
  fi

  [[ "${GPU_DISPLAY}" =~ ^[0-9]+$ ]] && GPU_DISPLAY="${GPU_DISPLAY}%" || GPU_DISPLAY="—"
  [[ "${GPU_TEMP_DISPLAY}" =~ ^[0-9]+$ ]] &&
    GPU_TEMP_DISPLAY="$((GPU_TEMP_DISPLAY / 1000))°" || GPU_TEMP_DISPLAY="—"
  if [[ "${VRAM_USED_DISPLAY}" =~ ^[0-9]+$ &&
        "${VRAM_TOTAL_DISPLAY}" =~ ^[0-9]+$ &&
        "${VRAM_TOTAL_DISPLAY}" -gt 0 ]]; then
    VRAM_USED_DISPLAY="$(awk -v bytes="${VRAM_USED_DISPLAY}" 'BEGIN { printf "%.1fG", bytes / 1073741824 }')"
    VRAM_TOTAL_DISPLAY="$(awk -v bytes="${VRAM_TOTAL_DISPLAY}" 'BEGIN { printf "%.0fG", bytes / 1073741824 }')"
  else
    VRAM_USED_DISPLAY="—"
    VRAM_TOTAL_DISPLAY="—"
  fi
  [[ "${GPU_POWER_DISPLAY}" =~ ^[0-9]+$ ]] &&
    GPU_POWER_DISPLAY="$((GPU_POWER_DISPLAY / 1000000))W" || GPU_POWER_DISPLAY=""
  [[ "${GPU_FAN_DISPLAY}" =~ ^[0-9]+$ && "${GPU_FAN_DISPLAY}" -gt 0 ]] &&
    GPU_FAN_DISPLAY="${GPU_FAN_DISPLAY}rpm" || GPU_FAN_DISPLAY=""
}

sample_cpu_temp_display() {
  local raw
  raw="$(read_cpu_temp_raw)"
  [[ "${raw}" =~ ^[0-9]+$ ]] && CPU_TEMP_DISPLAY="$((raw / 1000))°" || CPU_TEMP_DISPLAY="—"
}

sample_connectivity() {
  local response_file curl_result http_code elapsed body_ok=0
  NETWORK_INTERFACE="$(default_route_interface)"
  CONNECTIVITY=offline
  LATENCY_MS=0

  [[ -n "${NETWORK_INTERFACE}" ]] || return 0

  response_file="$(mktemp)"
  curl_result="$(
    curl --silent --show-error --location \
      --connect-timeout 2 --max-time 3 \
      --output "${response_file}" \
      --write-out '%{http_code} %{time_total}' \
      http://ping.archlinux.org/nm-check.txt 2>/dev/null ||
      true
  )"
  read -r http_code elapsed <<< "${curl_result}"
  if grep -Fxq "NetworkManager is online" "${response_file}" 2>/dev/null; then
    body_ok=1
  fi
  rm -f "${response_file}"
  if [[ "${elapsed:-}" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    LATENCY_MS="$(awk -v seconds="${elapsed}" 'BEGIN { printf "%.0f", seconds * 1000 }')"
  fi
  if [[ "${http_code:-}" == 200 && "${body_ok}" == 1 ]]; then
    CONNECTIVITY=online
  elif [[ "${http_code:-}" =~ ^[23] ]]; then
    CONNECTIVITY=portal
  else
    CONNECTIVITY=limited
  fi
}

emit_system_json() {
  sample_cpu_counters
  sample_memory_gib
  sample_swap_gib
  sample_load_avg
  sample_gpu_display
  sample_cpu_temp_display

  jq -cn \
    --argjson total "${CPU_TOTAL}" \
    --argjson idle "${CPU_IDLE}" \
    --arg mem_used "${MEM_USED_GIB}" \
    --arg mem_total "${MEM_TOTAL_GIB}" \
    --arg gpu "${GPU_DISPLAY}" \
    --arg cpu_temp "${CPU_TEMP_DISPLAY}" \
    --arg gpu_temp "${GPU_TEMP_DISPLAY}" \
    --arg vram_used "${VRAM_USED_DISPLAY}" \
    --arg vram_total "${VRAM_TOTAL_DISPLAY}" \
    --arg gpu_power "${GPU_POWER_DISPLAY}" \
    --arg gpu_fan "${GPU_FAN_DISPLAY}" \
    --arg load_avg "${LOAD_AVG}" \
    --argjson swap_used "${SWAP_USED_GIB}" \
    --argjson swap_total "${SWAP_TOTAL_GIB}" \
    '{
      total: $total,
      idle: $idle,
      mem_used: $mem_used,
      mem_total: $mem_total,
      gpu: $gpu,
      cpu_temp: $cpu_temp,
      gpu_temp: $gpu_temp,
      vram_used: $vram_used,
      vram_total: $vram_total,
      gpu_power: $gpu_power,
      gpu_fan: $gpu_fan,
      load_avg: $load_avg,
      swap_used: $swap_used,
      swap_total: $swap_total
    }'
}

emit_status_json() {
  sample_disk_gib
  sample_uptime_seconds
  sample_zram_bytes
  sample_connectivity

  jq -cn \
    --argjson disk_free_gib "${DISK_FREE_GIB}" \
    --argjson disk_total_gib "${DISK_TOTAL_GIB}" \
    --argjson zram_used_bytes "${ZRAM_USED_BYTES}" \
    --arg interface "${NETWORK_INTERFACE}" \
    --arg connectivity "${CONNECTIVITY}" \
    --argjson latency_ms "${LATENCY_MS}" \
    --argjson uptime_seconds "${UPTIME_SECONDS}" \
    '{
      disk_free_gib: $disk_free_gib,
      disk_total_gib: $disk_total_gib,
      zram_used_bytes: $zram_used_bytes,
      interface: $interface,
      connectivity: $connectivity,
      latency_ms: $latency_ms,
      uptime_seconds: $uptime_seconds
    }'
}
