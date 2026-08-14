#!/usr/bin/env bash
# Shared atomic write / symlink helpers for Costa desktop scripts.
# shellcheck shell=bash

# Write contents to destination only when they differ. Skips inode replacement
# on no-op updates so inotify/mtime watchers stay quiet.
atomic_write() {
    local destination=$1
    local contents=$2
    local destination_dir temp_file

    destination_dir="$(dirname "${destination}")"
    mkdir -p "${destination_dir}"
    temp_file="$(mktemp "${destination_dir}/.$(basename "${destination}").XXXXXX")"
    printf '%s\n' "${contents}" >"${temp_file}"
    chmod 0644 "${temp_file}"
    if [[ -f "${destination}" ]] && cmp -s "${temp_file}" "${destination}"; then
        rm -f "${temp_file}"
        return 0
    fi
    mv -f "${temp_file}" "${destination}"
}

# Atomically retarget a symlink when the existing target differs.
atomic_symlink() {
    local target=$1
    local destination=$2
    local destination_dir temp_link

    if [[ -L "${destination}" ]] && [[ "$(readlink "${destination}")" == "${target}" ]]; then
        return 0
    fi

    destination_dir="$(dirname "${destination}")"
    mkdir -p "${destination_dir}"
    temp_link="${destination_dir}/.$(basename "${destination}").atomic.$$"
    rm -f "${temp_link}"
    ln -s "${target}" "${temp_link}"
    mv -Tf "${temp_link}" "${destination}"
}

# Copy a file atomically, skipping when contents already match.
atomic_copy() {
    local source=$1
    local destination=$2
    local destination_dir temp_file

    destination_dir="$(dirname "${destination}")"
    mkdir -p "${destination_dir}"
    if [[ -f "${destination}" ]] && cmp -s "${source}" "${destination}"; then
        return 0
    fi
    temp_file="$(mktemp "${destination_dir}/.$(basename "${destination}").XXXXXX")"
    cp -f "${source}" "${temp_file}"
    chmod 0644 "${temp_file}"
    mv -f "${temp_file}" "${destination}"
}
