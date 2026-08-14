# Shared hardware-monitoring helpers for Costa Quickshell telemetry scripts.
#
# Usage (from a caller script):
#   SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#   # shellcheck source=lib/hwmon.sh
#   source "${SCRIPT_DIR}/lib/hwmon.sh"
#
# This file is meant to be sourced, not executed. Functions return raw
# sysfs values (no formatting) so callers stay in control of unit suffixes
# (%, °, G, W, rpm) and JSON shape.

# detect_amd_gpu
#   Locates the amdgpu DRM device with the largest reported VRAM and reads
#   its raw sensor values. Must be called directly (not inside a subshell,
#   e.g. not as `x="$(detect_amd_gpu)"`) so it can set the following
#   variables in the caller's scope:
#
#     GPU_DEVICE      - sysfs device path, or "" if no amdgpu device found
#     GPU_BUSY_RAW    - gpu_busy_percent value (integer string), or ""
#     GPU_TEMP_RAW    - GPU temperature in millidegrees C, or ""
#     VRAM_USED_RAW   - VRAM used, in bytes, or ""
#     VRAM_TOTAL_RAW  - VRAM total, in bytes, or ""
#     GPU_POWER_RAW   - GPU power, in microwatts, or ""
#     GPU_FAN_RAW     - GPU fan speed, in rpm, or ""
#
#   Returns 0 if an amdgpu device was found, 1 otherwise (all variables
#   above are still set, but empty, on failure).
detect_amd_gpu() {
  GPU_DEVICE=""
  GPU_BUSY_RAW=""
  GPU_TEMP_RAW=""
  VRAM_USED_RAW=""
  VRAM_TOTAL_RAW=""
  GPU_POWER_RAW=""
  GPU_FAN_RAW=""

  local device driver candidate_total gpu_total_max=0
  for device in /sys/class/drm/card*/device; do
    [[ -d "${device}" ]] || continue
    driver="$(readlink -f "${device}/driver" 2>/dev/null || true)"
    [[ "${driver##*/}" == "amdgpu" && -r "${device}/gpu_busy_percent" ]] || continue
    candidate_total=0
    [[ -r "${device}/mem_info_vram_total" ]] &&
      read -r candidate_total < "${device}/mem_info_vram_total"
    [[ "${candidate_total}" =~ ^[0-9]+$ ]] || candidate_total=0
    if (( candidate_total >= gpu_total_max )); then
      gpu_total_max="${candidate_total}"
      GPU_DEVICE="${device}"
    fi
  done

  [[ -n "${GPU_DEVICE}" ]] || return 1

  read -r GPU_BUSY_RAW < "${GPU_DEVICE}/gpu_busy_percent"
  [[ -r "${GPU_DEVICE}/mem_info_vram_used" ]] &&
    read -r VRAM_USED_RAW < "${GPU_DEVICE}/mem_info_vram_used"
  [[ -r "${GPU_DEVICE}/mem_info_vram_total" ]] &&
    read -r VRAM_TOTAL_RAW < "${GPU_DEVICE}/mem_info_vram_total"

  local sensor input label_file label
  for sensor in "${GPU_DEVICE}"/hwmon/hwmon*; do
    [[ -d "${sensor}" ]] || continue
    for input in "${sensor}"/temp*_input; do
      [[ -r "${input}" ]] || continue
      label_file="${input%_input}_label"
      label=""
      [[ -r "${label_file}" ]] && read -r label < "${label_file}"
      if [[ "${label,,}" == "edge" || -z "${GPU_TEMP_RAW}" ]]; then
        read -r GPU_TEMP_RAW < "${input}"
      fi
      [[ "${label,,}" == "edge" ]] && break
    done
    [[ -r "${sensor}/power1_average" ]] && read -r GPU_POWER_RAW < "${sensor}/power1_average"
    [[ -r "${sensor}/fan1_input" ]] && read -r GPU_FAN_RAW < "${sensor}/fan1_input"
    break
  done

  return 0
}

# read_cpu_temp_raw
#   Echoes the CPU temperature in millidegrees Celsius, preferring the
#   k10temp "Tctl" sensor and falling back to the first readable
#   thermal_zone. Echoes an empty string if no reading could be obtained.
read_cpu_temp_raw() {
  local sensor sensor_name input label_file label temp=""

  for sensor in /sys/class/hwmon/hwmon*; do
    [[ -r "${sensor}/name" ]] || continue
    read -r sensor_name < "${sensor}/name"
    [[ "${sensor_name}" == "k10temp" ]] || continue

    for input in "${sensor}"/temp*_input; do
      [[ -r "${input}" ]] || continue
      label_file="${input%_input}_label"
      label=""
      [[ -r "${label_file}" ]] && read -r label < "${label_file}"
      if [[ "${label}" == "Tctl" || -z "${temp}" ]]; then
        read -r temp < "${input}"
      fi
      [[ "${label}" == "Tctl" ]] && break
    done
    [[ -n "${temp}" ]] && break
  done

  if [[ ! "${temp}" =~ ^[0-9]+$ ]]; then
    for input in /sys/class/thermal/thermal_zone*/temp; do
      [[ -r "${input}" ]] || continue
      read -r temp < "${input}"
      [[ "${temp}" =~ ^[0-9]+$ ]] && break
    done
  fi

  [[ "${temp}" =~ ^[0-9]+$ ]] || temp=""
  printf '%s' "${temp}"
}

# default_route_interface
#   Echoes the name of the network interface carrying the default route
#   (IPv4 preferred, then IPv6), excluding loopback. Falls back to parsing
#   /proc/net/route directly if `ip`/`jq` are unavailable or return
#   nothing. Echoes an empty string if no default route could be found.
default_route_interface() {
  local interface

  interface="$(
    ip -j -4 route show default 2>/dev/null |
      jq -r 'sort_by(.metric // 0) | map(select(.dev != "lo")) | .[0].dev // empty' 2>/dev/null ||
      true
  )"

  if [[ -z "${interface}" ]]; then
    interface="$(
      ip -j -6 route show default 2>/dev/null |
        jq -r 'sort_by(.metric // 0) | map(select(.dev != "lo")) | .[0].dev // empty' 2>/dev/null ||
        true
    )"
  fi

  if [[ -z "${interface}" ]]; then
    interface="$(
      awk '$2 == "00000000" && $1 != "lo" { print $8, $1 }' /proc/net/route 2>/dev/null |
        sort -n |
        awk 'NR == 1 { print $2 }'
    )"
  fi

  printf '%s' "${interface}"
}
