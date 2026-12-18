#!/bin/zsh --no-rcs

####################################################################################################
#
# Uninstall Applications
#
####################################################################################################
#
# Description
#
#   Allows users to remove/uninstall apps using swiftDialog.
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Jamf Parameters
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

excluded_apps="${4:-"Company Portal,Falcon,Jamf Connect,Self Service,Software Center,Desktop Notifications,Microsoft Defender"}"     # Parameter 4: Comma-separated list of apps to exclude

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Variable Types
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

typeset -a app_list
typeset -a excluded
typeset msg_body
typeset btn

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$( /usr/bin/stat -f %Su /dev/console )
user_home=$( /usr/bin/dscl . -read "/Users/${logged_in_user}" NFSHomeDirectory | /usr/bin/awk '{ print $2 }' )

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Script Info
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

script_title="Uninstall Applications"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="${script_title} $( /bin/date "+%Y-%m-%d %H.%M.%S" ).log"
logfile="${log_dir}/${log_name}"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Computer Info
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

[[ "$( /usr/bin/uname -p )" == 'i386' ]] && hw_type="SPHardwareDataType.0.cpu_type" || hw_type="SPHardwareDataType.0.chip_type"

hw_blob=$( /usr/sbin/system_profiler -json 'SPHardwareDataType' )
serial=$( echo $hw_blob | /usr/bin/plutil -extract 'SPHardwareDataType.0.serial_number' 'raw' - )
model=$( echo $hw_blob | /usr/bin/plutil -extract 'SPHardwareDataType.0.machine_name' 'raw' - )
macos_ver=$( /usr/bin/sw_vers -productVersion | xargs )

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Dialog
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

dialog="/usr/local/bin/dialog"
banner_color="colour=#000080"
ss_icon=$( /usr/bin/mdfind "kMDItemCFBundleIdentifier == 'com.jamf.selfserviceplus'" | head -1 )
ss_icon="${ss_icon}/Contents/Resources/AppIcon.icns"
json_opts=$( mktemp /var/tmp/ORGUninstallApp.XXXXX )
tmp_file=$( mktemp /var/tmp/ORGUninstallApp.XXXXX )
excluded=( ${(s:,:)excluded_apps} )

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal and log file; pass a second arg to suppress timestamp
logMe() {
    local msg="$1"
    local notimestamp="$2"

    if [[ -z "$msg" || -n "$notimestamp" ]]; then
        echo "$msg"
        [[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
        return
    fi

    local ts
    ts=$( date "+%b %e %T" )

    echo "$ts $msg"
    [[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
    logMe "✅ $1"
}

# Logs a warning message
logWarn() {
    logMe "⚠️ $1"
}

# Logs an error message
logError() {
    logMe "❌ $1"
}

# Logs the closing banner, cleans up temp files, and exits with the given code
exitScript() {
    logMe ""
    logMe "================================================================" "banner"
    if [[ "$1" -eq 0 ]]; then
        logMe " ✅ ${script_title} Complete" "banner"
    else
        logMe " ❌ ${script_title} Failed ($1)" "banner"
    fi
    logMe "================================================================" "banner"

    [[ -f "${json_opts}" ]] && /bin/rm -rf "${json_opts}"
    [[ -f "${tmp_file}" ]] && /bin/rm -rf "${tmp_file}"
    exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# swiftDialog
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Builds the infobox message with system info
buildInfoboxMsg() {
    infobox_msg="## System Info ##\n"
    infobox_msg+="${model}<br>"
    infobox_msg+="${serial}<br>"
    infobox_msg+="macOS ${macos_ver}<br>"
}

# Scrapes .app bundles from /Applications, strips excluded apps, and builds app_list
buildAppList() {
    typeset -a tmp_array
    typeset saved_ifs=$IFS

    IFS=$'\n'
    app_list=( $( /usr/bin/find /Applications/* -maxdepth 0 -type d -iname '*.app' ! -ipath '*Contents*' \
        | /usr/bin/sort -f \
        | /usr/bin/awk -F '/' '{ print $3 }' \
        | /usr/bin/awk -F '.app' '{ print $1 }' ) )
    ${IFS+':'} unset saved_ifs

    for i in "${excluded[@]}"; do app_list=("${app_list[@]/$i}") ; done
    for i in "${app_list[@]}"; do [[ -n "$i" ]] && tmp_array+=("${i}") ; done
    app_list=( ${tmp_array[@]} )
}

# Writes the JSON options file for swiftDialog checkboxes
buildJsonOpts() {
    echo '{"checkboxstyle" : {
        "style" : "switch",
        "size"  : "regular" },' > "${json_opts}"

    if [[ ${#app_list[@]} -ne 0 ]]; then
        echo ' "checkbox" : [' >> "${json_opts}"
        for i in "${app_list[@]}"; do
            echo '{"label" : "'"${i}"'", "checked" : false, "disabled" : false, "icon" : "/Applications/'${i}'.app" },' >> "${json_opts}"
        done
        echo ']}' >> "${json_opts}"
        chmod 644 "${json_opts}"
    fi
}

# Presents the app selection dialog and saves the result to tmp_file
showAppPicker() {
    local result

    result=$( "${dialog}" \
        --message "Please choose the application(s) you want to uninstall." \
        --messageposition top \
        --icon "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/TrashIcon.icns" \
        --overlayicon "${ss_icon}" \
        --moveable \
        --bannerimage "${banner_color}" \
        --bannertitle "${script_title}" \
        --helpmessage "Choose which applications you want to uninstall." \
        --width 920 \
        --height 750 \
        --buttonstyle center \
        --infobox "${infobox_msg}" \
        --jsonfile "${json_opts}" \
        --quitkey 0 \
        --button1text "Next" \
        --button2text "Cancel" \
        --json 2>/dev/null )
    btn=$?

    [[ ${btn} -eq 2 || ${btn} -eq 10 ]] && exitScript 0

    echo "${result}" | grep -v ": false" > "${tmp_file}"
}

# Reads tmp_file and builds msg_body from selected apps
buildMessageBody() {
    msg_body=""
    while read -r line; do
        local name=$( echo "${line}" | xargs | /usr/bin/awk -F " : " '{print $1}' | tr -d '"' )
        [[ -e "/Applications/${name}.app" ]] && msg_body+="- ${name}  \n"
    done < "${tmp_file}"
}

# Presents the confirmation dialog before deletion
showConfirmPrompt() {
    "${dialog}" \
        --message "Are you sure you want to uninstall these applications?\n\n${msg_body}" \
        --icon "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/TrashIcon.icns" \
        --overlayicon warning \
        --height 500 \
        --bannerimage "${banner_color}" \
        --bannertitle "${script_title}" \
        --button1text "Delete" \
        --button2text "Cancel" \
        --buttonstyle center 2>/dev/null
    btn=$?

    [[ ${btn} -eq 0 ]] && deleteApps
    [[ ${btn} -eq 2 ]] && exitScript 0
}

# Deletes the selected apps from /Applications
deleteApps() {
    while read -r line; do
        local name=$( echo "${line}" | xargs | /usr/bin/awk -F " : " '{print $1}' | tr -d '"' )
        if [[ -n "${name}" ]] && [[ -e "/Applications/${name}.app" ]]; then
            /bin/rm -rf "/Applications/${name}.app"
            logSuccess "Removed application: ${name}"
        fi
    done < "${tmp_file}"
}

# Presents the completion dialog after deletion
showDonePrompt() {
    "${dialog}" \
        --message "The applications you selected have been uninstalled.<br><br>${msg_body}" \
        --ontop \
        --icon "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/TrashIcon.icns" \
        --overlayicon "SF=checkmark.circle.fill,color=auto,weight=light,bgcolor=none" \
        --bannerimage "${banner_color}" \
        --bannertitle "${script_title}" \
        --width 920 \
        --quitkey 0 \
        --buttonstyle center \
        --button1text "OK" 2>/dev/null
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

[[ $( /usr/bin/id -u ) -ne 0 ]] && { logError "Script must be run as root."; exit 1; }

/bin/mkdir -p "${log_dir}"
[[ "${log_dir}" == "${user_home}"* ]] && /usr/sbin/chown -R "${logged_in_user}" "${log_dir}"

logMe ""
logMe "================================================================" "banner"
logMe " ${script_title}" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: ${logged_in_user}"
logSuccess "Model: ${model}"
logSuccess "Serial: ${serial}"
logSuccess "macOS: ${macos_ver}"
logSuccess "Excluded apps: ${excluded_apps}"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Run
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " ${script_title}" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

buildInfoboxMsg
buildAppList
buildJsonOpts
showAppPicker
buildMessageBody
showConfirmPrompt
showDonePrompt

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0