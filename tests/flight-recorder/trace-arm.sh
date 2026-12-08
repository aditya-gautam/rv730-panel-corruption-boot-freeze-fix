#!/bin/sh
# trace-arm.sh : low-perturbation boot-freeze flight recorder (persistent ftrace ring buffer).
#
# Kernel cmdline (test entry arch-trace-fast only):
#   tracecap reserve_mem=16M:0x2000000:trace trace_instance=boot_map^traceprintk^traceoff@trace radeon.atom_trace=1
# The reserved RAM survives the warm self-reset after a freeze, so on the next boot the instance still holds
# the frozen boot's events (^traceoff stops the new boot writing into it until we have read it).
#
# MODE=define   (trace-define.service: before any module loads / udev coldplug, root may be read-only)
#   - define the kprobes FIRST, in a fixed order (stable event-type numbers -> previous records decode)
#   - save the previous boot's trace to /run (RAM), bounded: 20 s / 128 MB (an unbounded read once ran
#     away to 8.3 GB and blocked boot, 2026-12-02 01:34)
#   - clear, enable events, arm the one-shot stack trace, tracing on  -> the coldplug phase is recorded too
# MODE=save-arm (trace-arm.service: after local-fs) - move the saved trace + id map to /var/lib/bootloop/tracecap
# Nothing goes to a console; cost ~1 us per event.
T=/sys/kernel/tracing
I=$T/instances/boot_map
RUN=/run/tracecap
OUT=/var/lib/bootloop/tracecap
BOOT=$(cut -c1-8 /proc/sys/kernel/random/boot_id)
MODE="${1:-define}"
log() { echo "trace-arm: $*" > /dev/kmsg; }
[ -d "$I" ] || { log "no boot_map instance (cmdline missing?)"; exit 0; }

if [ "$MODE" = "save-arm" ]; then
  mkdir -p "$OUT"
  cp "$RUN/kprobe-ids.txt" "$OUT/kprobe-ids-$BOOT.txt" 2>/dev/null
  if [ -s "$RUN/prev.txt" ]; then
    n=$(grep -vc "^#" "$RUN/prev.txt"); n=${n:-0}
    if [ "$n" -gt 5 ]; then
      f="$OUT/trace-$(date +%Y%m%d-%H%M%S)-saved-by-$BOOT.txt"
      mv "$RUN/prev.txt" "$f" && log "saved previous boot trace ($n events) to $f"
    fi
  fi
  rm -f "$RUN/prev.txt"
  exit 0
fi

# ---- MODE=define ----
mkdir -p "$RUN"
P="$T/kprobe_events"
add() { echo "$1" >> "$P" 2>/dev/null || log "probe failed: $1"; }
add 'p:atom_in radeon:atom_execute_table index=%si:u32'
add 'r:atom_out radeon:atom_execute_table ret=$retval:s32'
add 'p:dpm_set_in radeon:rv770_dpm_set_power_state'
add 'r:dpm_set_out radeon:rv770_dpm_set_power_state ret=$retval:s32'
add 'p:dpm_swstate radeon:rv770_set_sw_state'
add 'p:pm_clocks_in radeon:radeon_pm_compute_clocks'
add 'r:pm_clocks_out radeon:radeon_pm_compute_clocks'
add 'p:bif_gen2 radeon:rv770_enable_bif_dynamic_pcie_gen2'
add 'p:enc_dpms radeon:radeon_atom_encoder_dpms mode=%si:s32'
add 'p:crtc_dpms radeon:atombios_crtc_dpms mode=%si:s32'
add 'p:crtc_modeset_in radeon:radeon_crtc_mode_set'
add 'r:crtc_modeset_out radeon:radeon_crtc_mode_set'
add 'p:bl_update radeon:radeon_atom_backlight_update_status'
add 'p:radeon_acpi radeon:radeon_acpi_event'
add 'p:conn_probe_in drm_kms_helper:drm_helper_probe_single_connector_modes'
add 'r:conn_probe_out drm_kms_helper:drm_helper_probe_single_connector_modes'
add 'p:setcrtc drm:drm_mode_setcrtc'
add 'p:smbios_in dell_smbios:dell_smbios_call'
add 'r:smbios_out dell_smbios:dell_smbios_call'
add 'p:gpe acpi_ev_gpe_dispatch'
add 'p:ps_connect psmouse:psmouse_connect'
add 'r:ps_connect_ret psmouse:psmouse_connect'
add 'p:syn_init psmouse:synaptics_init'
add 'r:syn_init_ret psmouse:synaptics_init'
for d in "$T"/events/kprobes/*/; do [ -f "$d/id" ] && echo "$(cat "$d/id") $(basename "$d")"; done > "$RUN/kprobe-ids.txt"

# save the previous boot (bounded), into RAM
timeout 20 head -c 134217728 "$I/trace" > "$RUN/prev.txt" 2>/dev/null; rc=$?
[ "$(stat -c %s "$RUN/prev.txt" 2>/dev/null || echo 0)" -ge 134217728 ] && log "previous trace hit the 128 MB cap (runaway read?)"
[ $rc -eq 124 ] && log "previous trace read hit the 20 s timeout"

# clear + arm
echo 0 > "$I/tracing_on"
echo > "$I/trace"
for e in printk/console sched/sched_process_exec irq/irq_handler_entry kprobes; do
  echo 1 > "$I/events/$e/enable" 2>/dev/null || log "enable failed: $e"
done
# who issues the first boot-time LVDS power-off? one kernel stack trace
echo "stacktrace:1" > "$I/events/kprobes/enc_dpms/trigger" 2>/dev/null || log "stacktrace trigger failed"
echo 1 > "$I/tracing_on"
echo "trace-arm: armed $BOOT" > "$I/trace_marker"
log "armed early ($(grep -c . "$P") probes)"
