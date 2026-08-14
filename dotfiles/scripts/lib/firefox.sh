#!/usr/bin/env bash
# Resolve the default Firefox profile directory relative path.
# shellcheck shell=bash

resolve_firefox_profile() {
    local firefox_root=$1
    local profiles_ini="${firefox_root}/profiles.ini"
    local relative

    [[ -d "${firefox_root}" ]] || return 1
    [[ -f "${profiles_ini}" ]] || return 1

    relative="$(
        awk -F= '
            /^\[Install/ { in_install = 1; next }
            /^\[/ { in_install = 0 }
            in_install && $1 == "Default" { print $2; exit }
        ' "${profiles_ini}"
    )"
    if [[ -z "${relative}" ]]; then
        relative="$(
            awk -F= '
                function emit_default() {
                    if (!emitted && in_profile && is_relative == "1" && is_default == "1" && path != "") {
                        emitted = 1
                        print path
                    }
                }
                /^\[Profile/ {
                    emit_default()
                    if (emitted) {
                        exit
                    }
                    in_profile = 1
                    path = is_relative = is_default = ""
                    next
                }
                /^\[/ {
                    emit_default()
                    if (emitted) {
                        exit
                    }
                    in_profile = 0
                    next
                }
                in_profile && $1 == "Path" { path = $2 }
                in_profile && $1 == "IsRelative" { is_relative = $2 }
                in_profile && $1 == "Default" { is_default = $2 }
                END {
                    if (!emitted) {
                        emit_default()
                    }
                }
            ' "${profiles_ini}"
        )"
    fi
    [[ -n "${relative}" && "${relative}" != /* && "/${relative}/" != *"/../"* ]] ||
        return 1
    printf '%s\n' "${relative}"
}
