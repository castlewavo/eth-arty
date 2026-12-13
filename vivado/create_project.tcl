# Vivado (TM) v2016.1 (64-bit)
# create_project2.tcl: Tcl script for re-creating project 'eth_arty'

# Set the reference directory for source file relative paths (by default the value is script directory path)
set origin_dir [file dirname [file normalize [info script]]]

# Use origin directory path location variable, if specified in the tcl shell
if { [info exists ::origin_dir_loc] } {
  set origin_dir $::origin_dir_loc
}

variable script_file
set script_file "create_project2.tcl"

# Help information for this script
proc help {} {
  variable script_file
  puts "\nDescription:"
  puts "Recreate a Vivado project from this script. The created project will be"
  puts "functionally equivalent to the original project for which this script was"
  puts "generated. The script contains commands for creating a project, filesets,"
  puts "runs, adding/importing sources and setting properties on various objects.\n"
  puts "Syntax:"
  puts "$script_file"
  puts "$script_file -tclargs \[--origin_dir <path>\]"
  puts "$script_file -tclargs \[--help\]\n"
  puts "Usage:"
  puts "Name                   Description"
  puts "-------------------------------------------------------------------------"
  puts "\[--origin_dir <path>\]  Determine source file paths wrt this path. Default"
  puts "                       origin_dir path value is \".\", otherwise, the value"
  puts "                       that was set with the \"-paths_relative_to\" switch"
  puts "                       when this script was generated.\n"
  puts "\[--help\]               Print help information for this script"
  puts "-------------------------------------------------------------------------\n"
  exit 0
}

if { $::argc > 0 } {
  for {set i 0} {$i < [llength $::argc]} {incr i} {
    set option [string trim [lindex $::argv $i]]
    switch -regexp -- $option {
      "--origin_dir" { incr i; set origin_dir [lindex $::argv $i] }
      "--help"       { help }
      default {
        if { [regexp {^-} $option] } {
          puts "ERROR: Unknown option '$option' specified, please type '$script_file -tclargs --help' for usage info.\n"
          return 1
        }
      }
    }
  }
}

# Set the directory path for the original project from where this script was exported
set orig_proj_dir "[file normalize "$origin_dir/eth_arty"]"

# Create project
create_project eth_arty ./eth_arty -part xc7a100tcsg324-1

# Set the directory path for the new project
set proj_dir [get_property directory [current_project]]

# Reconstruct message rules
# None

# Set project properties
set obj [get_projects eth_arty]
set_property "default_lib" "xil_defaultlib" $obj
set_property "part" "xc7a100tcsg324-1" $obj
set_property "sim.ip.auto_export_scripts" "1" $obj
set_property "simulator_language" "Mixed" $obj
set_property "target_language" "VHDL" $obj
set_property "xpm_libraries" "XPM_CDC" $obj

# Create 'sources_1' fileset (if not found)
if {[string equal [get_filesets -quiet sources_1] ""]} {
  create_fileset -srcset sources_1
}

# Set 'sources_1' fileset object
set obj [get_filesets sources_1]
set files [list \
 "[file normalize "$origin_dir/../rtl/common/eth_crc32.vhd"]"\
 "[file normalize "$origin_dir/../rtl/common/checksum_pkg.vhd"]"\
 "[file normalize "$origin_dir/../rtl/mac/eth_mac_tx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/mac/eth_mac_rx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/eth_axis_tx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/eth_axis_rx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/common/axis_async_frame_fifo.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/arp_responder.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/ipv4_axis_rx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/eth_axis_arb_mux.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/icmp_echo_responder.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/ipv4_axis_tx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/eth_axis_demux.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/udp_axis_rx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/ipv4_axis_arb_mux.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/ipv4_axis_demux.vhd"]"\
 "[file normalize "$origin_dir/../rtl/network/udp_axis_tx.vhd"]"\
 "[file normalize "$origin_dir/../rtl/application/udp_echo.vhd"]"\
 "[file normalize "$origin_dir/../rtl/top/eth_network_core.vhd"]"\
 "[file normalize "$origin_dir/ip/clk_wiz_0/clk_wiz_0.xci"]"\
 "[file normalize "$origin_dir/../rtl/top/udp_echo_core.vhd"]"\
 "[file normalize "$origin_dir/../rtl/top/eth_arty_top.vhd"]"\
 "[file normalize "$origin_dir/../rtl/top/eth_echo_core.vhd"]"\
 "[file normalize "$origin_dir/../rtl/application/eth_frame_generator.vhd"]"\
]
add_files -norecurse -fileset $obj $files

# Set 'sources_1' fileset file properties for remote files
set file "$origin_dir/../rtl/common/eth_crc32.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/common/checksum_pkg.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/mac/eth_mac_tx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/mac/eth_mac_rx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/eth_axis_tx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/eth_axis_rx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/common/axis_async_frame_fifo.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/arp_responder.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/ipv4_axis_rx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/eth_axis_arb_mux.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/icmp_echo_responder.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/ipv4_axis_tx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/eth_axis_demux.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/udp_axis_rx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/ipv4_axis_arb_mux.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/ipv4_axis_demux.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/network/udp_axis_tx.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/application/udp_echo.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/top/eth_network_core.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir//ip/clk_wiz_0/clk_wiz_0.xci"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
if { ![get_property "is_locked" $file_obj] } {
  set_property "generate_synth_checkpoint" "0" $file_obj
}

set file "$origin_dir/../rtl/top/udp_echo_core.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/top/eth_arty_top.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/top/eth_echo_core.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj

set file "$origin_dir/../rtl/application/eth_frame_generator.vhd"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets sources_1] [list "*$file"]]
set_property "file_type" "VHDL 2008" $file_obj


# Set 'sources_1' fileset file properties for local files
# None

# Set 'sources_1' fileset properties
set obj [get_filesets sources_1]
set_property "top" "eth_arty_top" $obj

# Create 'constrs_1' fileset (if not found)
if {[string equal [get_filesets -quiet constrs_1] ""]} {
  create_fileset -constrset constrs_1
}

# Set 'constrs_1' fileset object
set obj [get_filesets constrs_1]

# Add/Import constrs file and set constrs file properties
set file "[file normalize "$origin_dir/../constraints/arty_a7.xdc"]"
set file_added [add_files -norecurse -fileset $obj $file]
set file "$origin_dir/../constraints/arty_a7.xdc"
set file [file normalize $file]
set file_obj [get_files -of_objects [get_filesets constrs_1] [list "*$file"]]
set_property "file_type" "XDC" $file_obj

# Set 'constrs_1' fileset properties
set obj [get_filesets constrs_1]
set_property "target_constrs_file" "[file normalize "$origin_dir/../constraints/arty_a7.xdc"]" $obj

# Create 'sim_1' fileset (if not found)
if {[string equal [get_filesets -quiet sim_1] ""]} {
  create_fileset -simset sim_1
}

# Set 'sim_1' fileset object
set obj [get_filesets sim_1]
# Empty (no sources present)

# Set 'sim_1' fileset properties
set obj [get_filesets sim_1]
set_property "top" "eth_arty_top" $obj
set_property "transport_int_delay" "0" $obj
set_property "transport_path_delay" "0" $obj
set_property "xelab.nosort" "1" $obj
set_property "xelab.unifast" "" $obj

# Create 'synth_1' run (if not found)
if {[string equal [get_runs -quiet synth_1] ""]} {
  create_run -name synth_1 -part xc7a100tcsg324-1 -flow {Vivado Synthesis 2016} -strategy "Vivado Synthesis Defaults" -constrset constrs_1
} else {
  set_property strategy "Vivado Synthesis Defaults" [get_runs synth_1]
  set_property flow "Vivado Synthesis 2016" [get_runs synth_1]
}
set obj [get_runs synth_1]
set_property "part" "xc7a100tcsg324-1" $obj

# set the current synth run
current_run -synthesis [get_runs synth_1]

# Create 'impl_1' run (if not found)
if {[string equal [get_runs -quiet impl_1] ""]} {
  create_run -name impl_1 -part xc7a100tcsg324-1 -flow {Vivado Implementation 2016} -strategy "Vivado Implementation Defaults" -constrset constrs_1 -parent_run synth_1
} else {
  set_property strategy "Vivado Implementation Defaults" [get_runs impl_1]
  set_property flow "Vivado Implementation 2016" [get_runs impl_1]
}
set obj [get_runs impl_1]
set_property "part" "xc7a100tcsg324-1" $obj
set_property "steps.write_bitstream.args.readback_file" "0" $obj
set_property "steps.write_bitstream.args.verbose" "0" $obj

# set the current impl run
current_run -implementation [get_runs impl_1]

puts "INFO: Project created:eth_arty"
