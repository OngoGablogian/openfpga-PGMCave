package require ::quartus::project
package require ::quartus::sta
lassign $quartus(args) model temp
if {$model ni {fast slow} || $temp ni {0 85}} {error "Pass a valid Cyclone V corner: slow|fast and 0|85"}
project_open ap_core
create_timing_netlist -model $model -temperature $temp -voltage 1100
# A one-sided load flag once passed behavioral tests but vanished during synthesis.
# Check the fitted circuit before accepting timing or releasing a new image.
foreach flag {stream_loaded read_error} {
    set regs [get_registers -nowarn "*|pgm_slot_stream:stream|${flag}"]
    if {[get_collection_size $regs] < 1} {error "Missing physical ROM loader register: $flag"}
}
# Both receive windows must survive fitting for hardware calibration to work.
set beat_select [get_registers -nowarn "*|pgm_pocket_sdram:sdram|use_preceding_beat*"]
if {[get_collection_size $beat_select] < 1} {error "Missing SDRAM receive window selector"}
set vector_source [get_registers -nowarn "*|pgm_pocket_sdram:sdram|cart_vectors_sync*"]
if {[get_collection_size $vector_source] < 1} {error "Missing CAVE reset-vector calibration source"}
read_sdc
update_timing_netlist

set prefix [file join output_files "ap_core.${model}.${temp}C"]
set summary [open "$prefix.tsv.tmp" w]
puts $summary "model\ttemperature_c\tvoltage_mv\tcheck\tclock\tslack_ns\tendpoint_tns_ns"
set failures {}
foreach kind {setup hold recovery removal mpw} {
    set entries [get_clock_domain_info -$kind]
    if {![llength $entries]} {error "No clock-domain results for $model $temp $kind"}
    set observed 0
    foreach entry $entries {
        lassign $entry clock slack tns
        if {![string is double -strict $slack] || ![string is double -strict $tns]} {
            if {$slack eq "N/A" || $slack eq "n/a"} {continue}
            error "Unexpected Quartus result $kind: $entry"
        }
        puts $summary "$model\t$temp\t1100\t$kind\t$clock\t$slack\t$tns"
        incr observed
        if {$slack < 0 || $tns < 0} {lappend failures "$kind $clock $slack"}
    }
    if {!$observed} {error "No measurable paths for $model $temp $kind"}
}
close $summary
# On a failure, print the worst paths so the build log shows which ones.
if {[llength $failures]} {
    foreach kind {setup hold} {
        report_timing -$kind -npaths 10 -detail path_only -stdout
    }
}
file rename -force "$prefix.tsv.tmp" "$prefix.tsv"
delete_timing_netlist
project_close
if {[llength $failures]} {error "Timing violations ($model $temp): $failures"}
