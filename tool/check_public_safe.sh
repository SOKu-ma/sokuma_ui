#!/usr/bin/env bash
# 公開してはいけない文字列が、コミットする内容に入っていないかを調べる。
#
#   tool/check_public_safe.sh
#
# 調べる物: git の索引（ステージ済み + 追跡中のファイル）と、まだ push していない
# コミットのメッセージ。見つかれば場所だけを表示して 1 で終わる（鍵そのものは表示しない）。
#
# 公開できない名前（非公開リポジトリの名前など）は、このファイルに書くとそれ自体が
# 公開されるので、git に入れない一覧から読む。1 行に 1 つ、# で始まる行は無視する。
#   既定の場所: .claude/public_safe_names.txt（PUBLIC_SAFE_NAMES で変更できる）
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

names_file="${PUBLIC_SAFE_NAMES:-.claude/public_safe_names.txt}"
failed=0

report() { # 説明、該当した場所
  printf '✗ %s\n' "$1"
  printf '%s\n' "$2" | sed 's/^/    /'
  failed=1
}

messages="$(git log --format='%h %B' HEAD --not --remotes 2>/dev/null)" || exit 2

# check 説明 git-grep のオプション... パターン
check() {
  local label="$1" hits status
  shift
  hits="$(git grep --cached -I -n "$@" -- . 2>&1)"
  status=$?
  if [ "$status" -gt 1 ]; then
    printf '検査を実行できませんでした（%s）\n' "$label" >&2
    exit 2
  fi
  # 値を画面に出さないよう、ファイル名と行番号だけにする。
  [ "$status" -eq 0 ] &&
    report "$label" "$(printf '%s\n' "$hits" | cut -d: -f1,2 | sort -u)"
  if printf '%s\n' "$messages" | grep -q "$@"; then
    report "$label" 'コミットメッセージ'
  fi
}

check 'RevenueCat の SDK キー' -E -e '(^|[^A-Za-z0-9_])(appl|goog|amzn)_[A-Za-z0-9]'
check 'Google の API キー' -E -e 'AIza[0-9A-Za-z_-]{30,}'
check 'Firebase のアプリ ID' -E -e '[0-9]+:[0-9]{6,}:(ios|android|web):[0-9a-f]{8,}'
check '秘密鍵' -E -e '-----BEGIN [A-Z ]*PRIVATE KEY'
check 'アクセストークン' -E -e '(^|[^A-Za-z0-9_])(sk_[A-Za-z0-9]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16})'
check 'Apple の開発チーム ID' -E -e 'DEVELOPMENT_TEAM = "?[A-Z0-9]{10}'
check '手元の絶対パス' -E -e '/[U]sers/[A-Za-z0-9._-]+'

files="$(git ls-files | grep -E '(^|/)(google-services\.json|GoogleService-Info\.plist|firebase_options\.dart|key\.properties|\.env(\..+)?)$|\.(p8|p12|jks|keystore|mobileprovision)$' | grep -vE '\.example$')"
[ -n "$files" ] && report '鍵や設定のファイル' "$files"

if [ -f "$names_file" ]; then
  while IFS= read -r name || [ -n "$name" ]; do
    case "$name" in '' | '#'*) continue ;; esac
    check '公開できない名前' -i -F -e "$name"
  done <"$names_file"
else
  echo "注意: $names_file がないので、名前の検査は飛ばしました" >&2
fi

[ "$failed" -eq 0 ] && echo '✓ 公開できない文字列は見つかりませんでした'
exit "$failed"
