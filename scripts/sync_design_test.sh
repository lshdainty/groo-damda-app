#!/usr/bin/env bash
#
# `sync_design.sh` 회귀 테스트 — 만들다 실패하면 사본을 그대로 두는가. 의존성 0(bash + node).
#
# 이 스크립트가 생긴 이유: sync_design.sh 가 `> groo_tokens.g.dart` 로 토큰 파일을 먼저 비우고 spec 폴더를
# 먼저 지운 뒤 만들러 갔다. node 를 못 찾거나 groo-design 에 node_modules 가 없으면(build-spec-json.mjs 가
# `yaml` 을 못 찾는다) 토큰 파일이 비고 사본이 지워진 채 남았다(2026-12-22).
#
# 임시 폴더에 가짜 앱 레포(스크립트 사본 + 사본 파일)와 가짜 groo-design 을 만들어 실패 셋을 재현한다.
# 성공 경로는 dart format 을 거쳐야 해 여기서 보지 않는다 — 실제 동기로 본다.
#
# 사용: scripts/sync_design_test.sh
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
NODE_BIN=$(command -v node) || { echo "node 가 필요하다" >&2; exit 1; }

TMPROOT=$(mktemp -d)
trap 'rm -rf "${TMPROOT}"' EXIT

# dart 가 없는 러너(Flutter 없는 CI 잡)에서도 시작 점검을 지나가게 빈 dart 를 둔다 — 실패 셋은 서식 맞추기 전에 죽는다
mkdir -p "${TMPROOT}/bin"
printf '#!/bin/sh\nexit 0\n' > "${TMPROOT}/bin/dart"
chmod +x "${TMPROOT}/bin/dart"
PATH="${TMPROOT}/bin:${PATH}"
export PATH

PASS=0
FAIL=0

# 가짜 앱 레포 — 사본 파일에 옛 값을 심는다
setup() {
  rm -rf "${TMPROOT}/app" "${TMPROOT}/design"
  APP="${TMPROOT}/app"
  DESIGN="${TMPROOT}/design"
  mkdir -p "${APP}/scripts" "${APP}/lib/app/theme" "${APP}/test/fixtures/design_spec" \
    "${APP}/lib/shared/ds/institution_colors" "${APP}/lib/shared/ds/icon_picker"
  cp "${SCRIPT_DIR}/sync_design.sh" "${APP}/scripts/sync_design.sh"
  echo "// old tokens" > "${APP}/lib/app/theme/groo_tokens.g.dart"
  echo '{ "old": true }' > "${APP}/test/fixtures/design_spec/button.json"
  echo "// old institution" > "${APP}/lib/shared/ds/institution_colors/institution_colors.g.dart"
  echo "// old icons" > "${APP}/lib/shared/ds/icon_picker/category_icons.g.dart"

  mkdir -p "${DESIGN}/scripts"
  echo "# desk" > "${DESIGN}/DESIGN.desk.md"
  echo '{ "name": "groo-design", "private": true }' > "${DESIGN}/package.json"
  echo 'process.stdout.write("// new tokens\n");' > "${DESIGN}/scripts/build-dart-tokens.mjs"
  # spec 은 out 에 파일 하나를 쓰고 죽는다 — 만들다 만 상태
  cat > "${DESIGN}/scripts/build-spec-json.mjs" <<'EOF'
import { writeFileSync } from "node:fs";
import { join } from "node:path";
const out = process.argv[process.argv.indexOf("--out") + 1];
writeFileSync(join(out, "input.json"), "{}");
console.error("Cannot find package 'yaml'");
process.exit(1);
EOF
}

install_yaml() {
  mkdir -p "${DESIGN}/node_modules/yaml"
  echo '{ "name": "yaml", "main": "index.js" }' > "${DESIGN}/node_modules/yaml/package.json"
  echo 'module.exports = {};' > "${DESIGN}/node_modules/yaml/index.js"
}

# 사본이 심은 옛 값 그대로이고 임시 폴더가 남지 않았는가
copy_unchanged() {
  [ "$(cat "${APP}/lib/app/theme/groo_tokens.g.dart")" = "// old tokens" ] &&
    [ "$(ls "${APP}/test/fixtures/design_spec")" = "button.json" ] &&
    [ "$(cat "${APP}/test/fixtures/design_spec/button.json")" = '{ "old": true }' ] &&
    [ "$(cat "${APP}/lib/shared/ds/institution_colors/institution_colors.g.dart")" = "// old institution" ] &&
    [ "$(cat "${APP}/lib/shared/ds/icon_picker/category_icons.g.dart")" = "// old icons" ] &&
    [ -z "$(ls "${APP}/.dart_tool" 2>/dev/null | grep design_sync || true)" ]
}

# check <이름> <기대 오류 글> — 실패로 끝나고, 그 글을 알리고, 사본이 그대로인가
check() {
  local name=$1 expect=$2
  if [ "${RC}" != 0 ] && grep -qF -- "${expect}" "${TMPROOT}/err" && copy_unchanged; then
    PASS=$((PASS + 1))
    echo "ok   ${name}"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL ${name} (종료 ${RC})"
    sed 's/^/     /' "${TMPROOT}/err"
  fi
}

run() {
  set +e
  env "$@" GROODESIGN_DIR="${DESIGN}" bash "${APP}/scripts/sync_design.sh" > /dev/null 2> "${TMPROOT}/err"
  RC=$?
  set -e
}

# 1. node 가 없다 — 앞서 다른 작업에서 토큰 파일을 비운 경우
setup
install_yaml
run NODE="${TMPROOT}/no-such-node"
check "node 가 없으면 만들러 가기 전에 멈추고 사본을 그대로 둔다" "node 를 찾지 못했다"

# 2. groo-design 에 node_modules 가 없다 — 깨끗한 체크아웃
setup
run NODE="${NODE_BIN}"
check "groo-design 에 yaml 이 없으면 npm ci 를 알리고 사본을 그대로 둔다" "npm ci"

# 3. 내보내기가 중간에 죽는다 — 토큰은 만들었고 spec 은 하나 쓰다 죽었다
setup
install_yaml
run NODE="${NODE_BIN}"
check "내보내기가 중간에 죽으면 사본을 그대로 두고 임시 폴더도 남기지 않는다" "그대로 두었다"

echo
echo "통과 ${PASS} · 실패 ${FAIL}"
[ "${FAIL}" = 0 ]
