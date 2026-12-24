#!/usr/bin/env bash
#
# check_git_branch_state.sh
#
# 배경: 2026-12-22 작업 전체가 detached HEAD 상태에서 커밋되어 main
# 브랜치에 연결되지 않고 원격에도 반영되지 않은 채 하루 이상 방치된 사고가
# 2026-12-23 작업 로그(daily-logs/2026-12-23.md)에 기록되었다. 발견이
# 늦었다면 해당 커밋들이 영구 유실될 뻔했다. 이 스크립트는 그 사고의
# 재발을 막기 위해 2026-12-24 마스터 지시로 추가된, 세션 시작 시(또는
# daily_check.sh 실행 시) 저장소의 git 브랜치 상태를 점검하는 스크립트다.
#
# 이 스크립트는 저장소 루트에서 실행된다고 가정하고 다음을 점검한다:
#
#   1) HEAD가 detached 상태가 아닌지 (git symbolic-ref -q HEAD 성공 여부)
#      detached HEAD면 커밋이 어떤 브랜치에도 연결되지 않아 다른 브랜치로
#      전환하거나 checkout 한 번만 더 해도 조용히 유실될 수 있다. 2026-12-22
#      사고의 직접 원인이므로 이 검사는 FAIL이면 exit code 1로 실패 처리한다.
#
#   2) 현재 브랜치가 main인지. 이 저장소는 지금까지 feature 브랜치 없이
#      계속 main 브랜치만 사용해 왔으므로(2026-12-24 확인), main이 아닌
#      다른 브랜치에 있다고 해서 그 자체가 2026-12-22와 같은 "유실 위험"은
#      아니다(그 브랜치도 어쨌든 브랜치에는 붙어 있으므로 1)의 detached
#      위험과는 성격이 다르다). 따라서 이 검사는 실패로 처리하지 않고
#      경고만 출력하고 통과시킨다. main이 아닌 브랜치에서 작업 중이라는
#      사실 자체는 사람이 알아야 할 정보이므로 경고 메시지로는 남긴다.
#
#   3) 로컬 main이 origin/main보다 뒤처져 있는지(git rev-list --count
#      main..origin/main). 단, 이 스크립트는 네트워크 작업을 하지 않으므로
#      새로 git fetch를 실행하지 않고 이미 로컬에 캐시된 fetch 정보만
#      사용한다. 즉 이 값이 오래된 정보일 수 있어 "뒤처짐"이 확인되어도
#      그것이 지금 이 순간 실제로 뒤처져 있다는 보장은 없다. 또한 뒤처짐은
#      2026-12-22 사고(커밋 유실 위험)와는 성격이 달라서, 뒤처짐 자체는
#      누군가 원격에 먼저 push한 정상적인 상황일 수도 있다(예: 다른 세션이
#      먼저 push). 따라서 이 검사도 실패로 처리하지 않고 경고만 출력하고
#      통과시킨다. origin/main 추적 정보(origin/main 참조 자체)가 로컬에
#      없는 경우(예: origin 리모트가 없음)는 검사를 건너뛰고 경고를 출력한다.
#
# 요약하면, 이 스크립트가 실패(exit 1)로 처리하는 경우는 "1) detached
# HEAD" 하나뿐이다. 2)와 3)은 경고만 출력하고 통과(exit 0에 기여)시킨다.
#
# 사용법:
#   bash scripts/check_git_branch_state.sh
#
# exit code:
#   0 - detached HEAD가 아님 (2), 3)은 경고만 있을 수 있음)
#   1 - detached HEAD 상태임 (또는 git 저장소 자체를 확인할 수 없음)

set -u

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"

if [ -z "${REPO_ROOT}" ]; then
  echo "[FAIL] 현재 디렉터리가 git 저장소가 아니거나 git 정보를 읽을 수 없습니다."
  exit 1
fi

failures=()

echo "=== 검사 1: HEAD가 detached 상태가 아닌지 확인 ==="
symbolic_ref_output="$(git symbolic-ref -q HEAD 2>&1)"
symbolic_ref_status=$?

if [ ${symbolic_ref_status} -ne 0 ]; then
  echo "[FAIL] HEAD가 detached 상태입니다 (git symbolic-ref -q HEAD 실패)."
  echo "        - 현재 HEAD: $(git rev-parse --short HEAD 2>/dev/null)"
  echo "        - 이 상태에서 커밋하면 어떤 브랜치에도 연결되지 않아 유실될 위험이 있습니다."
  echo "        - 조치: git checkout main 등으로 브랜치에 다시 붙인 뒤 작업을 이어가세요."
  failures+=("HEAD가 detached 상태입니다")
  current_branch=""
else
  current_branch="${symbolic_ref_output#refs/heads/}"
  echo "[PASS] HEAD가 브랜치(${current_branch})에 정상적으로 붙어 있습니다."
fi

echo ""
echo "=== 검사 2: 현재 브랜치가 main인지 확인 (실패 아님, 경고만) ==="
if [ -z "${current_branch}" ]; then
  echo "[SKIP] 검사 1에서 detached HEAD로 확인되어 브랜치 이름을 알 수 없으므로 이 검사를 건너뜁니다."
elif [ "${current_branch}" = "main" ]; then
  echo "[PASS] 현재 브랜치는 main입니다."
else
  echo "[WARN] 현재 브랜치가 main이 아니라 '${current_branch}'입니다."
  echo "        - 이 저장소는 지금까지 main만 사용해 왔습니다. 의도한 브랜치가 맞는지 확인하세요."
fi

echo ""
echo "=== 검사 3: 로컬 main이 origin/main보다 뒤처져 있는지 확인 (실패 아님, 경고만) ==="
echo "    (새로 git fetch를 실행하지 않고, 이미 로컬에 있는 fetch 정보만 사용합니다.)"
if ! git rev-parse --verify -q main >/dev/null 2>&1; then
  echo "[SKIP] 로컬에 main 브랜치가 없어 이 검사를 건너뜁니다."
elif ! git rev-parse --verify -q origin/main >/dev/null 2>&1; then
  echo "[SKIP] 로컬에 origin/main 참조 정보가 없어 이 검사를 건너뜁니다(origin 리모트 없음 또는 아직 fetch된 적 없음)."
else
  behind_count="$(git rev-list --count main..origin/main 2>&1)"
  if ! [[ "${behind_count}" =~ ^[0-9]+$ ]]; then
    echo "[SKIP] main..origin/main 비교 중 오류가 발생해 이 검사를 건너뜁니다: ${behind_count}"
  elif [ "${behind_count}" -eq 0 ]; then
    echo "[PASS] 로컬 main이 origin/main보다 뒤처져 있지 않습니다(마지막으로 fetch된 정보 기준)."
  else
    echo "[WARN] 로컬 main이 origin/main보다 ${behind_count}개 커밋 뒤처져 있습니다(마지막으로 fetch된 정보 기준)."
    echo "        - 이 정보는 이번에 새로 fetch한 것이 아니라 이전에 로컬에 캐시된 값입니다."
    echo "        - 조치가 필요하면 git fetch로 최신화한 뒤 git pull 등으로 반영하세요."
  fi
fi

echo ""
if [ ${#failures[@]} -eq 0 ]; then
  echo "모든 검사를 통과했습니다(경고가 있어도 실패로 처리하지 않습니다)."
  exit 0
else
  echo "다음 검사에서 실패했습니다:"
  for f in "${failures[@]}"; do
    echo "  - ${f}"
  done
  exit 1
fi
