* Seal on the 2022 and 2025 holdout (plan Step 0.8). Loaded by run_all.do after config/config.do.
*
*   holdout_check_waves <years>      error 459 if any year is a holdout wave and holdout_open is not 1
*   use_sealed <filename> [, clear]  the only way to load a file in data/sealed/; error 459 while closed
*
* The seal is a procedure, not a lock: these programs make an accidental read fail loudly.
set varabbrev off
capture program drop holdout_check_waves
program define holdout_check_waves
    if "$holdout_open" == "1" exit
    local sealed "$holdout_waves"
    foreach y of local 0 {
        if `: list y in sealed' {
            display as error "Sealed: wave `y' is in the 2022/2025 holdout and holdout_open is off (config/config.do)."
            exit 459
        }
    }
end

capture program drop use_sealed
program define use_sealed
    if "$holdout_open" != "1" {
        display as error "Sealed: data/sealed/ cannot be loaded while holdout_open is off (config/config.do)."
        exit 459
    }
    use `0'
end
