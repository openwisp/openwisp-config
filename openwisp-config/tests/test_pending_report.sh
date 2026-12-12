#!/bin/sh
set -eu

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
agent=${1:-"$script_dir/../files/openwisp.agent"}
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT

awk '
	/^(configuration_changed|update_configuration|retry_pending_report)\(\) \{/ { capture = 1 }
	capture { print }
	/^}$/ { capture = 0 }
' "$agent" >"$sandbox/functions"
awk '
	/^while true; do$/ { print "run_cycle() {"; loop = 1; next }
	loop && /ACTION="end-of-cycle"/ { print "}"; exit }
	loop { print }
' "$agent" >>"$sandbox/functions"
# shellcheck source=/dev/null
. "$sandbox/functions"

logger() { :; }
env() { :; }
fix_uci_config() { :; }
backup_configuration() { :; }
discover_management_ip() { :; }
retry_with_backoff() { "$@" 1; }
get_checksum() {
	printf '%s\n' "$remote_checksum" >"$1"
	return "$checksum_result"
}
download_configuration() {
	downloads=$((downloads + 1))
	printf '%s\n' "$config" >"$CONFIGURATION_ARCHIVE"
}
apply_configuration() {
	applies=$((applies + 1))
	return "$apply_result"
}
print_error_logs() { printf '%s\n' "$current_reason"; }
report_status() {
	reports=$((reports + 1))
	reported_status=$1
	reported_reason=$2
	return "$report_result"
}
mv() {
	[ "$marker_writable" -eq 1 ] && command mv "$@"
}

expect() {
	if ! "$@"; then
		printf 'FAIL (%s): %s\n' "$scenario" "$*" >&2
		exit 1
	fi
}

reset_state() {
	scenario=$1
	workdir="$sandbox/$scenario"
	mkdir "$workdir"
	CONFIGURATION_ARCHIVE="$workdir/archive"
	CONFIGURATION_CHECKSUM="$workdir/checksum"
	PERSISTENT_CHECKSUM="$workdir/persistent-checksum"
	PENDING_REPORT="$workdir/pending-report"
	APPLYING_CONF="$workdir/applying"
	# Wird von update_configuration aus dem Agent-Skript gelesen.
	# shellcheck disable=SC2034
	TEST_CONFIG=0
	config='Test configuration'
	remote_checksum=$(printf '%s\n' "$config" | md5sum | cut -d ' ' -f 1)
	checksum_result=0 apply_result=0 report_result=0 marker_writable=1
	downloads=0 applies=0 reports=0 reported_status='' reported_reason=''
	current_reason=''
}

cycle() {
	if ! run_cycle; then
		printf 'FAIL (%s): agent cycle failed\n' "$scenario" >&2
		exit 1
	fi
	expect test ! -e "$APPLYING_CONF"
}

reset_state immediate_success
cycle
expect test "$reported_status" = applied
expect test ! -e "$PENDING_REPORT"
expect cmp -s "$CONFIGURATION_CHECKSUM" "$PERSISTENT_CHECKSUM"

reset_state report_recovery
report_result=3
cycle
expect test -f "$PENDING_REPORT"
expect test "$(head -n 1 "$PENDING_REPORT")" = applied
expect cmp -s "$CONFIGURATION_CHECKSUM" "$PERSISTENT_CHECKSUM"
checksum_result=2
cycle
expect test "$reports" -eq 1
expect test -f "$PENDING_REPORT"
checksum_result=0
cycle
expect test "$reports" -eq 2
expect test -f "$PENDING_REPORT"
report_result=0
cycle
expect test "$reports" -eq 3
expect test ! -e "$PENDING_REPORT"
cycle
expect test "$reports" -eq 3
expect test "$downloads" -eq 1
expect test "$applies" -eq 1

reset_state failed_marker_write
marker_writable=0 report_result=3
cycle
expect test ! -e "$PENDING_REPORT"
expect test ! -e "$CONFIGURATION_CHECKSUM"
expect test ! -e "$PERSISTENT_CHECKSUM"
marker_writable=1 report_result=0
cycle
expect test "$downloads" -eq 2
expect test "$applies" -eq 2
expect test "$reports" -eq 2

reset_state invalid_marker
cycle
printf '%s\n' 'invalid' >"$PENDING_REPORT"
# Ein verworfener Marker liefert 1, und die Hauptschleife läuft weiter.
run_cycle || expect test "$?" -eq 1
expect test "$reports" -eq 1
expect test ! -e "$PENDING_REPORT"

reset_state error_retry
apply_result=1 report_result=3
current_reason=$(printf '%s\n' 'Ursprünglicher Fehler' 'Zweite Zeile')
original_reason=$current_reason
cycle
expect test "$(head -n 1 "$PENDING_REPORT")" = error
current_reason='Neuere, unbeteiligte Logzeile'
report_result=0
cycle
expect test "$reported_status" = error
replayed_reason=$reported_reason
expect test "$applies" -eq 1
expect test "$reports" -eq 2
expect test ! -e "$PENDING_REPORT"

reset_state stale_error
cycle
previous_checksum=$remote_checksum
config='Other test configuration'
remote_checksum=$(printf '%s\n' "$config" | md5sum | cut -d ' ' -f 1)
apply_result=1 report_result=3
cycle
expect test "$reported_status" = error
expect test -f "$PENDING_REPORT"
checksum_result=2
cycle
checksum_result=0 report_result=0 remote_checksum=$previous_checksum
cycle
expect test "$reports" -eq 2
expect test "$downloads" -eq 2
expect test ! -e "$PENDING_REPORT"

expect test "$original_reason" = "$replayed_reason"
printf 'PASS: 6 pending-report scenarios\n'
