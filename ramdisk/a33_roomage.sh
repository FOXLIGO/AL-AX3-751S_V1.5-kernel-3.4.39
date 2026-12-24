#!/system/bin/sh
sleep 3
echo "0 0 0 0 1344000 4 0 0" > /sys/devices/platform/sunxi-budget-cooling/roomage
echo 1344000 > /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq

# V5.1: AXP223 safe 900 mA runtime charging (keep vholden=1, vhold=4400000 untouched)
echo 900000 > /sys/class/power_supply/battery/ihold
R_IHOLD=$?
echo 900000 > /sys/class/power_supply/battery/chgintmicrocur
R_CHG=$?

# V5.1: 512 MB + 256 MB ZRAM LMK minfree tuning
echo "4096,6144,8192,12288,16384,20480" > /sys/module/lowmemorykiller/parameters/minfree
R_LMK=$?

# Auto-provision Setup-Wizard-free Home button
if [ "$(settings get global device_provisioned)" != "1" ]; then
    settings put global device_provisioned 1
fi
if [ "$(settings get secure user_setup_complete)" != "1" ]; then
    settings put secure user_setup_complete 1
fi

# FOXY OS v1.0/v1.0.1: one-time first-boot smart defaults
if [ ! -f /data/local/.foxy_firstboot_done ]; then
    settings put global window_animation_scale 0.5
    settings put global transition_animation_scale 0.5
    settings put global animator_duration_scale 0.5
    settings put global stay_on_while_plugged_in 3
    settings put secure install_non_market_apps 1
    settings put secure lockscreen.disabled 1
    touch /data/local/.foxy_firstboot_done
    sync
fi

setprop sys.a33.v51_status "ihold=$R_IHOLD,chg=$R_CHG,lmk=$R_LMK"
exit 0
