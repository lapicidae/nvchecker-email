#!/usr/bin/env bash
#
# Container entrypoint for nvchecker-email. Initializes runtime settings
# (timezone, UID/GID, optional apk packages, config directory and defaults,
# initial nvchecker run, and supercronic crontab) before dropping privileges
# and exec'ing the target command as the non-root user.
#
# Environment:
#   TZ             Container timezone (e.g. "UTC", "Europe/Berlin").
#   PUID           User ID for the runtime user.
#   PGID           Group ID for the runtime group.
#   APK_ADD        Comma-separated list of extra Alpine packages to install.
#   CRON_SCHEDULE  Cron schedule for nvchecker-email (default: "0 1 * * *").
#   CRON_HUMAN     Set to "false" to suppress cron-human output.
#   USERNAME       Runtime username (default: "nvchk").
#   GROUPNAME      Runtime group name (default: "nvchk").

# -----------------------------------------------------------------------------
# Global Constants
# -----------------------------------------------------------------------------

readonly CONF_DIR='/nvchecker'
readonly CONF_FILE="${CONF_DIR}/nvchecker.toml"
readonly -a DEFAULT_CONFIGS=('nvchecker.toml' 'email.toml')
readonly CRONTAB_SRC='/defaults/nvchk-cron'
readonly CRONTAB_DST='/run/nvchk-cron'

readonly USER_NAME="${USERNAME:-nvchk}"
readonly GROUP_NAME="${GROUPNAME:-nvchk}"
readonly CRON_SCHEDULE_VALUE="${CRON_SCHEDULE:-0 1 * * *}"
readonly -a RUN_USER=(su-exec "${USER_NAME}:${GROUP_NAME}")

# -----------------------------------------------------------------------------
# Functions
# -----------------------------------------------------------------------------

#######################################
# Print the startup banner and active container settings.
# Globals:
#   TZ
#   PUID
#   PGID
#   APK_ADD
#   CRON_SCHEDULE_VALUE
#   CRON_HUMAN
# Arguments:
#   None
# Outputs:
#   Writes the banner and settings summary to stdout.
# Returns:
#   0 on success.
#######################################
print_intro() {
	local -a banner=(
		'╔════════════════════════════════════════════════════════════════╗'
		'║       _  _  _  _  ___  _   _  ____  ___  _  _  ____  ____      ║'
		'║      ( \( )( \/ )/ __)( )_( )( ___)/ __)( )/ )( ___)(  _ \     ║'
		'║       )  (  \  /( (__  ) _ (  )__)( (__  )  (  )__)  )   /     ║'
		'║      (_)\_)  \/  \___)(_) (_)(____)\___)(_)\_)(____)(_)\_)     ║'
		'║                ____  __  __    __    ____  __                  ║'
		'║               ( ___)(  \/  )  /__\  (_  _)(  )                 ║'
		'║                )__)  )    (  /(__)\  _)(_  )(__                ║'
		'║               (____)(_/\/\_)(__)(__)(____)(____)               ║'
		'║                                                                ║'
		'║          https://github.com/lapicidae/nvchecker-email          ║'
		'╚════════════════════════════════════════════════════════════════╝'
	)

	printf '%s\n' "${banner[@]}"
	printf '\n'
	printf '┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄⚟ Settings ⚞┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄\n'
	printf '%-26s%s\n' 'Timezone:' "${TZ:-}"
	if [[ -n "${PUID:-}" ]]; then
		printf '%-26s%s\n' 'User ID:' "${PUID}"
	fi
	if [[ -n "${PGID:-}" ]]; then
		printf '%-26s%s\n' 'Group ID:' "${PGID}"
	fi
	if [[ -n "${APK_ADD:-}" ]]; then
		printf '%-26s%s\n' 'apk add:' "${APK_ADD}"
	fi
	if [[ -n "${CRON_SCHEDULE_VALUE}" ]]; then
		if [[ "${CRON_HUMAN:-}" != 'false' ]]; then
			printf '%-26s%s (%s)\n' 'Cron Time:' "${CRON_SCHEDULE_VALUE}" "$(cron-human "${CRON_SCHEDULE_VALUE}")"
		else
			printf '%-26s%s\n' 'Cron Time:' "${CRON_SCHEDULE_VALUE}"
		fi
	fi
	printf '┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄\n'
}

#######################################
# Set or update the container timezone symlink and /etc/timezone.
# Globals:
#   TZ
# Arguments:
#   None
# Outputs:
#   Logs timezone changes to stdout.
# Returns:
#   0 on success.
#######################################
init_timezone() {
	local target_tz
	local current_tz

	if [[ -z "${TZ:-}" ]]; then
		return 0
	fi

	target_tz="/usr/share/zoneinfo/${TZ}"
	if [[ -r "${target_tz}" ]]; then
		current_tz="$(readlink /etc/localtime 2>/dev/null || true)"
		if [[ "${current_tz}" != "${target_tz}" ]]; then
			ln -sf "${target_tz}" /etc/localtime
			printf '%s\n' "${TZ}" > /etc/timezone
			printf 'New timezone %s set!\n' "${TZ}"
		fi
	fi
}

#######################################
# Read a key from the [__config__] section of a TOML configuration file.
# Globals:
#   None
# Arguments:
#   $1 - Path to the TOML configuration file.
#   $2 - Key name under [__config__].
# Outputs:
#   Writes the key value to stdout, or nothing if missing.
# Returns:
#   0 on success.
#######################################
read_toml_config_key() {
	python3 -c '
import sys, tomllib
with open(sys.argv[1], "rb") as f:
    val = tomllib.load(f).get("__config__", {}).get(sys.argv[2], "")
if val:
    print(val, end="")
' "$1" "$2"
}

#######################################
# Resolve a config-relative path against CONF_DIR and ignore null/empty values.
# Globals:
#   CONF_DIR
# Arguments:
#   $1 - Raw path value from nvchecker.toml.
# Outputs:
#   Writes the resolved absolute path to stdout, or nothing if empty/"null".
# Returns:
#   0 on success.
#######################################
resolve_config_path() {
	local raw_path="$1"

	if [[ -z "${raw_path}" || "${raw_path}" == 'null' ]]; then
		return 0
	fi

	if [[ "${raw_path}" == /* ]]; then
		printf '%s' "${raw_path}"
	else
		printf '%s/%s' "${CONF_DIR}" "${raw_path}"
	fi
}

#######################################
# Generate the runtime crontab for supercronic from CRONTAB_SRC.
# Globals:
#   CRONTAB_SRC
#   CRONTAB_DST
#   USER_NAME
#   GROUP_NAME
# Arguments:
#   $1 - Command identifier whose schedule should be updated.
#   $2 - New cron schedule expression (keeps current schedule if empty).
# Outputs:
#   Logs schedule updates to stdout.
# Returns:
#   0 on success.
#######################################
generate_crontab() {
	local command="$1"
	local new_schedule="$2"
	local line
	local -a fields
	local ctab_schedule
	local ctab_command

	: > "${CRONTAB_DST}"

	while IFS= read -r line || [[ -n "${line}" ]]; do
		if [[ -z "${line}" || "${line}" == \#* ]]; then
			printf '%s\n' "${line}" >> "${CRONTAB_DST}"
			continue
		fi

		if [[ -n "${new_schedule}" && "${line}" == *"${command}"* ]]; then
			read -ra fields <<< "${line}"
			if [[ "${fields[0]}" == '@'* ]]; then
				ctab_schedule="${fields[0]}"
				ctab_command="${fields[*]:1}"
			else
				ctab_schedule="${fields[*]:0:5}"
				ctab_command="${fields[*]:5}"
			fi

			if [[ "${new_schedule}" != "${ctab_schedule}" ]]; then
				printf '%s crontab: set start to %s\n' "${command}" "${new_schedule}"
			fi
			printf '%s %s\n' "${new_schedule}" "${ctab_command}" >> "${CRONTAB_DST}"
		else
			printf '%s\n' "${line}" >> "${CRONTAB_DST}"
		fi
	done < "${CRONTAB_SRC}"

	chown "${USER_NAME}:${GROUP_NAME}" "${CRONTAB_DST}"
}

#######################################
# Install comma-separated Alpine packages if not already installed.
# Globals:
#   None
# Arguments:
#   $1 - Comma-separated list of apk package names.
# Outputs:
#   Logs package installation status to stdout.
# Returns:
#   0 on success.
#######################################
install_apk_packages() {
	local -a packages
	local app

	apk -q update
	IFS=',' read -ra packages <<< "$1"

	for app in "${packages[@]}"; do
		app="${app#"${app%%[![:space:]]*}"}"
		app="${app%"${app##*[![:space:]]}"}"

		if [[ -z "${app}" ]]; then
			continue
		fi

		if ! apk -q info --installed "${app}"; then
			if apk -q info --size "${app}" &>/dev/null; then
				printf 'Installer: %s will be installed\n' "${app}"
				apk add --no-cache --upgrade "${app}"
			else
				printf 'Installer: %s is not available\n' "${app}"
			fi
		else
			printf 'Installer: "%s" is already installed\n' "${app}"
		fi
	done
}

# -----------------------------------------------------------------------------
# Execution
# -----------------------------------------------------------------------------

print_intro

if [[ -n "${APK_ADD:-}" ]]; then
	printf '\n┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄⚟ Installer ⚞┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄\n'
	install_apk_packages "${APK_ADD}"
fi

printf '\n┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄⚟ Initialising ⚞┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄\n'

init_timezone

if [[ -n "${PUID:-}" && "${PUID}" != "$(id -u "${USER_NAME}")" ]]; then
	printf 'Change ID of user %s to %s\n' "${USER_NAME}" "${PUID}"
	usermod --non-unique --uid "${PUID}" "${USER_NAME}"
fi

if [[ -n "${PGID:-}" && "${PGID}" != "$(id -g "${GROUP_NAME}")" ]]; then
	printf 'Change ID of group %s to %s\n' "${GROUP_NAME}" "${PGID}"
	groupmod --non-unique --gid "${PGID}" "${GROUP_NAME}"
fi

if [[ ! -d "${CONF_DIR}" ]]; then
	printf 'Folder "%s" does not exist and is therefore created\n' "${CONF_DIR}"
	mkdir -p "${CONF_DIR}"
fi

for cfg in "${DEFAULT_CONFIGS[@]}"; do
	if [[ ! -e "${CONF_DIR}/${cfg}" ]]; then
		printf 'File "%s" does not exist, the default file is used\n' "${CONF_DIR}/${cfg}"
		cp -n "/defaults/${cfg}" "${CONF_DIR}/${cfg}"
	fi
done

chown -R "${USER_NAME}:${GROUP_NAME}" "${CONF_DIR}"
export HOME="${CONF_DIR}"

if [[ "${1:-}" == 'supercronic' ]]; then
	# First run: seed missing state files before starting the scheduler.
	newver_file="$(resolve_config_path "$(read_toml_config_key "${CONF_FILE}" 'newver')")"
	oldver_file="$(resolve_config_path "$(read_toml_config_key "${CONF_FILE}" 'oldver')")"

	if [[ -n "${newver_file}" && ! -e "${newver_file}" ]]; then
		printf 'File "%s" missing execute "nvchecker"\n' "${newver_file}"
		"${RUN_USER[@]}" nvchecker --file "${CONF_FILE}" --tries 1 --logging error
	fi

	if [[ -n "${oldver_file}" && ! -e "${oldver_file}" ]]; then
		printf 'File "%s" missing execute "nvtake --all"\n' "${oldver_file}"
		"${RUN_USER[@]}" nvtake --file "${CONF_FILE}" --all
	fi

	printf '\n┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄⚟ Prepare ⚞┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄\n'

	"${RUN_USER[@]}" nvchecker --file "${CONF_FILE}" --tries 1 --logging error

	mapfile -t missing_records < <("${RUN_USER[@]}" nvcmp --file "${CONF_FILE}" | grep -i none | cut -d ' ' -f 1)
	if [[ ${#missing_records[@]} -gt 0 ]]; then
		for name in "${missing_records[@]}"; do
			printf '%s: update version records\n' "${name}"
			"${RUN_USER[@]}" nvtake --file "${CONF_FILE}" "${name}"
		done
	fi

	generate_crontab 'nvchecker-email' "${CRON_SCHEDULE_VALUE}"
fi

printf '\n┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄⚟ Start %s ⚞┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄\n' "${1//[[:blank:]]/}"

exec "${RUN_USER[@]}" "$@"

# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;
