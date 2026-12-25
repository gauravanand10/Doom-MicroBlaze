# Block design

Exported by `scripts\export_vivado.bat` from the built project.

| File | Content |
|---|---|
| `kc705_system.bd` | the IP Integrator block design (JSON) |
| `kc705_system.png` | the block-design diagram (5133×3000), used in the READMEs |
| `kc705_system.svg` / `kc705_system.pdf` | the same diagram as Vivado exports it (export from the GUI, see below) |
| `kc705_system_recreate.tcl` | `write_bd_tcl` output that recreates the block design |
| `kc705_system_wrapper.v` | generated HDL wrapper instantiated by `hw/rtl/kc705_top.v` |

![Block design](kc705_system.png)

The source of truth is `hw/tcl/create_bd.tcl`, which builds the design with explicit settings and checks. These files are snapshots for viewing.

## Exporting the diagram

`write_bd_layout` needs the Vivado GUI. Run `vivado\open_project_gui.bat` (or open the `.xpr`), open the block design, then type in the Tcl console:

```tcl
write_bd_layout -force -format svg -orientation landscape -file <repo>/vivado/block_design/kc705_system.svg
write_bd_layout -force -format pdf -orientation landscape -file <repo>/vivado/block_design/kc705_system.pdf
```

Vivado writes the landscape SVG rotated by 90°. The PNG is rendered from it and turned upright (Linux):

```sh
rsvg-convert -w 3000 -b white kc705_system.svg | python3 -c "import sys; from PIL import Image; Image.open(sys.stdin.buffer).rotate(-90, expand=True).save('kc705_system.png')"
```
