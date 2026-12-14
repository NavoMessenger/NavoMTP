#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export NAVOMTP_LIB_ONLY=1
source "$ROOT_DIR/navomtp.sh"
test_dir="$(mktemp -d /tmp/navomtp-ui-tests.XXXXXX)"
trap 'rm -rf -- "$test_dir"' EXIT
LANGUAGE_FILE="$test_dir/language"
unset NAVOMTP_LANG
require_root() { return 0; }
load_ui_language
[[ "$UI_LANGUAGE" == zh ]]
set_ui_language en
[[ "$(<"$LANGUAGE_FILE")" == en ]]
UI_LANGUAGE=zh
load_ui_language
[[ "$UI_LANGUAGE" == en ]]
[[ "$(ui_text '开关默认tag')" == 'Toggle default tag' ]]
[[ "$(ui_text '未取得组 3 的官方 FakeTLS 链接；请稍后通过「显示连接链接」重试。')" == 'Could not retrieve group 3 official FakeTLS link; retry using Show proxy links later.' ]]
[[ "$(ui_text '$(touch /tmp/never-evaluate-ui-text)')" == '$(touch /tmp/never-evaluate-ui-text)' ]]
if set_ui_language invalid 2> "$test_dir/warning"; then exit 1; fi
grep -Fq 'Enter zh or en.' "$test_dir/warning"
if (die '尚未安装 NavoMTP。') 2> "$test_dir/error"; then exit 1; fi
grep -Fq 'NavoMTP is not installed.' "$test_dir/error"
[[ "$(<"$LANGUAGE_FILE")" == en ]]
NAVOMTP_LANG=zh load_ui_language
[[ "$UI_LANGUAGE" == zh ]]
unset NAVOMTP_LANG
set_ui_language zh
require_supported_host() { return 0; }
install_base_dependencies() { return 0; }
whiptail() {
  printf '%s\n' "$*" >> "$test_dir/menus"
  if [[ ! -f "$test_dir/switched" ]]; then
    touch "$test_dir/switched"
    printf 10 >&2
  else
    printf 0 >&2
  fi
}
main_menu
[[ "$UI_LANGUAGE" == en && "$(<"$LANGUAGE_FILE")" == en ]]
grep -Fq '9 BBR 网络加速 10 English / 中文 0 退出' "$test_dir/menus"
grep -Fq '开关默认tag' "$test_dir/menus"
grep -Fq 'Choose an action:' "$test_dir/menus"
grep -Fq 'Toggle default tag' "$test_dir/menus"
whiptail() {
  printf '%s\n' "$*" > "$test_dir/dialog"
  printf answer >&2
}
[[ "$(dialog_input '组 2：访问密钥' '32 位十六进制；留空安全生成。每组密钥必须不同：' '')" == answer ]]
grep -Fq 'Group 2: Access secret' "$test_dir/dialog"
grep -Fq -- '--cancel-button Cancel' "$test_dir/dialog"
GROUP_COUNT=1 GROUP_TAGS=(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa)
ROT_MODES=(sequence) ROT_POOLS=(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa) ROT_MINUTES=(30) ROT_NEXT=(0)
group_summary > "$test_dir/summary"
grep -Fq 'Single fixed tag (no promotion when unset)' "$test_dir/summary"
show_help > "$test_dir/help"
grep -Fq 'Usage:' "$test_dir/help"
grep -Fq 'language zh|en' "$test_dir/help"
INSTALL_DIR="$test_dir/install"
mkdir "$INSTALL_DIR"
printf '连接组 1\n端口 443\ntg://proxy?server=example.com&port=443&secret=abc\n' > "$INSTALL_DIR/links.txt"
require_installation() { return 0; }
load_state() { return 0; }
show_links false > "$test_dir/links"
grep -Fq 'Group 1' "$test_dir/links"
grep -Fxq 'tg://proxy?server=example.com&port=443&secret=abc' "$test_dir/links"
if LC_ALL=C grep -n '[^ -~]' "$test_dir/help" "$test_dir/summary" "$test_dir/links"; then exit 1; fi
# Persistence must work in a fresh process too.
NAVOMTP_LIB_ONLY=0 NAVOMTP_LANGUAGE_FILE="$LANGUAGE_FILE" bash "$ROOT_DIR/navomtp.sh" help > "$test_dir/fresh-help"
grep -Fq 'Usage:' "$test_dir/fresh-help"
# Command-line selection saves the same preference.
main language zh
[[ "$UI_LANGUAGE" == zh && "$(<"$LANGUAGE_FILE")" == zh ]]
switch_ui_language
[[ "$UI_LANGUAGE" == en ]]
printf 'ok - language persistence, live menu switch, English prompts, help and links\n'
