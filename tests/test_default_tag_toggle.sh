#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export NAVOMTP_LIB_ONLY=1
source "$ROOT_DIR/navomtp.sh"
test_dir="$(mktemp -d /tmp/navomtp-remove-promotion.XXXXXX)"
trap 'rm -rf -- "$test_dir"' EXIT
INSTALL_DIR="$test_dir/install"
PUBLIC_HOST=proxy.example.com PUBLIC_PORTS=12432 TLS_DOMAIN=www.microsoft.com
NETWORK_SUBNET=172.29.241.0/24 NGINX_IP=172.29.241.2 TELEMT_IP=172.29.241.3
TELEMT_IMAGE="$TELEMT_IMAGE_DEFAULT" NGINX_IMAGE="$NGINX_IMAGE_DEFAULT"
UPLOAD_LIMIT_MBPS=10 DOWNLOAD_LIMIT_MBPS=25
GROUP_COUNT=6
GROUP_USERS=(navo navo_2 navo_3 navo_4 navo_5 navo_6)
GROUP_SECRETS=()
for ((i=1; i<=GROUP_COUNT; i++)); do
  printf -v secret '%032x' "$i"
  GROUP_SECRETS+=("$secret")
done
a=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
b=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
GROUP_TAGS=("$PROMOTION_TAG" "$a" "$PROMOTION_TAG" "$PROMOTION_TAG" "$a" '')
ROT_MODES=(sequence random sequence fixed fixed fixed)
ROT_POOLS=("$a,$PROMOTION_TAG,$b" "$a,$PROMOTION_TAG" "$PROMOTION_TAG" '' '' '')
ROT_MINUTES=(30 10 30 30 30 30) ROT_NEXT=(123 456 0 0 0 0)
sync_first_group
create_staging_tree "$INSTALL_DIR"
require_root() { return 0; }
require_supported_host() { return 0; }
install_base_dependencies() { return 0; }
ensure_docker() { return 0; }
# The deployment boundary must not reintroduce the tag after removal.
deploy_configuration() {
  apply_promotion_tags && validate_groups || return 1
  render_telemt_config "$INSTALL_DIR/config/telemt.toml"
  render_state "$INSTALL_DIR/state.env"
}
# Toggle off and reload persisted global state.
toggle_default_tag
load_state
[[ "$DEFAULT_TAG_DISABLED" == 1 ]]
! grep -Fq "$PROMOTION_TAG" "$INSTALL_DIR/config/telemt.toml"
# Add groups while disabled; they must not gain the built-in tag.
GROUP_COUNT=8
GROUP_USERS+=(navo_7 navo_8)
GROUP_SECRETS+=(77777777777777777777777777777777 88888888888888888888888888888888)
GROUP_TAGS+=("$b" '')
deploy_configuration
[[ "${GROUP_TAGS[6]}" == "$b" && -z "${GROUP_TAGS[7]}" ]]
# Toggle on: clear per-group removal markers and restore the default everywhere.
toggle_default_tag
load_state
[[ "$DEFAULT_TAG_DISABLED" == 0 && "$GROUP_COUNT" == 8 ]]
for ((i=0; i<GROUP_COUNT; i++)); do
  [[ "${PROMOTION_DISABLED[$i]}" == 0 ]]
  [[ ",${ROT_POOLS[$i]}," == *",$PROMOTION_TAG,"* ]]
done
[[ "${ROT_POOLS[0]}" == "$a,$b,$PROMOTION_TAG" ]]
[[ "${GROUP_TAGS[7]}" == "$PROMOTION_TAG" ]]
# Explicit enable is idempotent and preserves rotation deadlines.
before="$(<"$INSTALL_DIR/state.env")"
enable_default_tag
[[ "$(<"$INSTALL_DIR/state.env")" == "$before" ]]
toggle_default_tag
load_state
[[ "$DEFAULT_TAG_DISABLED" == 1 ]]
! grep -Fq "$PROMOTION_TAG" "$INSTALL_DIR/config/telemt.toml"
# Failed deployment must not save the attempted enable.
before="$(<"$INSTALL_DIR/state.env")"
deploy_configuration() { return 1; }
if enable_default_tag; then exit 1; fi
[[ "$(<"$INSTALL_DIR/state.env")" == "$before" ]]
run_locked() { [[ "$1" == "${expected_action}" ]]; }
expected_action=toggle_default_tag
main toggle-default-tag
expected_action=enable_default_tag
main enable-default-tag
printf 'ok - default tag toggle, persisted new-group policy, re-enable and failure\n'
