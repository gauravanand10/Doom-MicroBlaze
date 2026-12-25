# Vivado reports

Produced by `scripts\build_hw.bat`, `scripts\export_vivado.bat` and the Tcl-console commands below (Vivado 2024.1, `xc7k325tffg900-2`) for the bitstream in `release/kc705_doom.bit`.

| File | Content | Headline |
|---|---|---|
| `timing_impl.rpt` | post-route timing summary and worst paths | **all user constraints met**; WNS +0.177 ns, WHS +0.041 ns, 134,670 endpoints |
| `utilization_impl.rpt` | post-route utilization by hierarchy | 26,463 LUTs (13.0 %), 28,179 FFs (6.9 %), 62 RAMB36 (13.9 %), 4 DSP |
| `power_estimate.rpt` | vectorless power estimate | 2.99 W total on-chip (2.81 W dynamic, 0.18 W static), Tj 30.3 °C |
| `drc_impl.rpt` | post-route design rule checks | 3 warnings: `CFGBVS-1` (configuration properties unset), `PLCK-23` (MIG clock placement), and `REQP-1709` (MIG clock-output buffering) |
| `clock_interaction_impl.rpt` | clock-pair timing after routing | all timed pairs clean |
| `utilization_summary.rpt` | flat utilization summary of the routed design | same totals as above, by primitive |
| `timing_worst_paths.rpt` | 20 worst setup paths, grouped | |
| `clocks.rpt`, `clock_utilization.rpt` | clock definitions and global clock resources | |
| `io.rpt` | every I/O: pin, bank, standard, direction | 148 bonded IOBs |
| `route_status.rpt` | routing completeness | fully routed |
| `methodology.rpt` | Vivado design-practice checks | reviewed in [../README.md](../README.md#methodology-review-reportsmethodologyrpt) |
| `utilization_hierarchical.rpt` | utilization per instance, three levels deep | source of the per-block table in [docs/HARDWARE.md](../../docs/HARDWARE.md#utilization-by-block) |
| `ram_utilization.rpt` | every block RAM and LUTRAM, with width/depth use | caches, LMB, MIG and SmartConnect FIFOs, video line buffers |
| `cdc.rpt` | clock-domain crossing analysis | reviewed in [../README.md](../README.md#clock-domain-crossing-review-reportscdcrpt) |
| `control_sets.rpt` | clock/enable/reset combinations | 1,133 control sets |
| `high_fanout_nets.rpt` | the 20 highest-fanout nets | top: MicroBlaze `sync_reset` (1,542 loads) |
| `design_analysis.rpt` | placer and router congestion | no congested regions reported |
| `datasheet.rpt` | I/O timing at the package pins (setup/hold, clock-to-out) | HDMI bus vs `HDMI_R_CLK`, DDR3 |
| `*_synth.rpt` | the same reports after synthesis | estimates before place and route |

The synthesis reports are from the first build. Its −12.9 ns pixel/system-clock crossing was fixed with the `set_max_delay -datapath_only` constraint before the implementation reported here.

## Regenerating every report from the Vivado GUI

Open the project (`vivado\open_project_gui.bat`), then paste in the Tcl console:

```tcl
open_run impl_1
set R <repo>/vivado/reports
report_timing_summary -delay_type min_max -max_paths 10 -report_unconstrained -file $R/timing_impl.rpt
report_timing -sort_by group -max_paths 20 -nworst 1 -file $R/timing_worst_paths.rpt
report_utilization -file $R/utilization_impl.rpt
report_utilization -hierarchical -hierarchical_depth 3 -file $R/utilization_hierarchical.rpt
report_power -file $R/power_estimate.rpt
report_drc -file $R/drc_impl.rpt
report_methodology -file $R/methodology.rpt
report_cdc -details -file $R/cdc.rpt
report_clock_interaction -delay_type min_max -file $R/clock_interaction_impl.rpt
report_clocks -file $R/clocks.rpt
report_clock_utilization -file $R/clock_utilization.rpt
report_io -file $R/io.rpt
report_route_status -file $R/route_status.rpt
report_control_sets -verbose -file $R/control_sets.rpt
report_ram_utilization -file $R/ram_utilization.rpt
report_design_analysis -congestion -complexity -file $R/design_analysis.rpt
report_high_fanout_nets -max_nets 20 -file $R/high_fanout_nets.rpt
report_datasheet -file $R/datasheet.rpt
```

The report headers name the build host and local paths; replace them with `<build-host>` and `<project>` before publishing.
