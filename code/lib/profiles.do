* use_profile <name>
*   Sets the switches of config/config.do and the folder that the build writes to.
*     use_profile main     the settings in config/config.do; derived files in data/derived/
*     use_profile <name>   config/config.do with the switches listed in the global profile_<name> replaced;
*                          derived files in data/derived/profiles/<name>/
*   Every call starts again from config/config.do, so profiles never build on each other by accident.
*   After the call: $profile is the name, $derived the folder.
set varabbrev off
capture program drop use_profile
program define use_profile
    args name
    if "`name'" == "" {
        display as error "use_profile needs a profile name"
        exit 198
    }
    quietly do "$root/config/config.do"
    if "`name'" == "main" {
        global derived "$root/data/derived"
    }
    else {
        local settings "${profile_`name'}"
        if `"`settings'"' == "" {
            display as error "config/config.do defines no profile_`name'"
            exit 198
        }
        local switches "$profile_switches"
        foreach pair of local settings {
            gettoken key value : pair, parse("=")
            local value : subinstr local value "=" ""
            if !`: list key in switches' | "`value'" == "" {
                display as error "profile_`name': `pair' is not a switch=value pair (switches: `switches')"
                exit 198
            }
            global `key' "`value'"
        }
        global derived "$root/data/derived/profiles/`name'"
        capture mkdir "$root/data/derived/profiles"
        capture mkdir "$derived"
    }
    global profile "`name'"
    display as text "Profile `name': vintage=$extract_vintage educ=$educ_coding deflation=$deflation " ///
        "risk=$risk_scale retirement=$retirement_equity timing=$return_timing"
    display as text "Derived files: $derived"
end
