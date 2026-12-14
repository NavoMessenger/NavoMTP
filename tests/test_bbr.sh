#!/usr/bin/env bash
set -Eeuo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d /tmp/navomtp-bbr-test.XXXXXXXX)"
trap 'rm -rf -- "$work"' EXIT
export NAVOMTP_LIB_ONLY=1 NAVOMTP_LANG=en
sed "s|local profile=/etc/sysctl.d/99-bbr.conf|local profile=$work/99-bbr.conf|" "$root/navomtp.sh" > "$work/navomtp.sh"
source "$work/navomtp.sh"
require_root() { :; }
require_supported_host() { :; }
install_base_dependencies() { :; }
run_locked() ( "$@" )
uname() { echo "${arch:-x86_64}"; }
systemd-detect-virt() { return 1; }
docker() { if [[ "$*" == *nginx ]]; then echo 123; else echo 456; fi; }
nsenter() {
  echo "$*" >> "$work/ns"
  echo "${container_cc:-bbr}"
}
sysctl() {
  if [[ "$*" == *default_qdisc* ]]; then echo "${qdisc:-fq}"; else echo bbr; fi
}
curl() {
  while [[ "$1" != -o ]]; do shift; done
  echo "$2" > "$work/script"
  echo 'exit 88' > "$2"
  [[ "${download:-ok}" == ok ]]
}
sha256sum() { cat >/dev/null; echo "${checksum:-bca67e62ce787142d737ca4ee99f85383af2b0f5e9ae392d0f26179b9eeadca0}  -"; }
bash() { echo "$*" >> "$work/executed"; [[ "${result:-ok}" == ok ]]; }

main bbr status > "$work/status"
grep -q 'navomtp-nginx: bbr' "$work/status"
grep -q 'navomtp-telemt: bbr' "$work/status"
if grep -q ' -w ' "$work/ns"; then exit 1; fi
main bbr enable <<< ""
main bbr <<< $'9\n2\n\n0' > "$work/menu" 2>&1
grep -q 'Host status' "$work/menu"
grep -q 'Enter a number from 0 to 3' "$work/menu"
grep -q 'navomtp-nginx: bbr' "$work/menu"
main bbr </dev/null > /dev/null
if download=fail main bbr enable <<< y; then exit 1; fi
if checksum=bad main bbr enable <<< y; then exit 1; fi
if arch=arm64 main bbr bbrv3 <<< y; then exit 1; fi
[[ ! -e "$work/executed" && ! -e "$(cat "$work/script")" ]]
echo original > "$work/99-bbr.conf"
main bbr <<< $'1\ny\n\n0' > "$work/dialog"
grep -q 'Enable native BBR' "$work/dialog"
grep -q 'change host TCP settings' "$work/dialog"
grep -q -- '--auto --en' "$work/executed"
grep -q '123 --net sysctl -q -w net.ipv4.tcp_congestion_control=bbr' "$work/ns"
grep -q '456 --net sysctl -q -w net.ipv4.tcp_congestion_control=bbr' "$work/ns"
grep -q original "$work"/99-bbr.conf.navomtp.*
[[ ! -e "$(cat "$work/script")" ]]
if result=fail main bbr enable <<< y; then exit 1; fi
if qdisc=cake main bbr enable <<< y; then exit 1; fi
if container_cc=cubic main bbr enable <<< y; then exit 1; fi
NAVOMTP_LANG=zh main bbr <<< $'3\ny\n\n0' > "$work/dialog"
grep -q -- '--bbrv3$' "$work/executed"
grep -q '安装 XanMod 内核' "$work/dialog"
echo 'BBR tests passed'
