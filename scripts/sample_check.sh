#!/usr/bin/env bash
# =============================================================================
# sample_check.sh — Rocky Linux 9 / RHEL 9 서버 보안 점검 "샘플"
#
#  · 읽기 전용(read-only)입니다. 시스템 설정을 변경하지 않습니다.
#  · 전체 점검 킷(32개 항목) 중 8개 항목만 담은 공개용 샘플입니다.
#  · 실행 결과는 TXT 보고서와 CSV(엑셀·감사 증적용) 두 가지로 저장됩니다.
#
# 사용법:
#   sudo ./scripts/sample_check.sh [--report-dir DIR] [--no-color] [--exit-zero]
#   sudo ./scripts/sample_check.sh --help
# =============================================================================

set -uo pipefail

VERSION="0.1.0-sample"
REPORT_DIR="."
USE_COLOR=1
EXIT_ZERO=0

# ---------------------------------------------------------------------------
# 인자 처리
# ---------------------------------------------------------------------------
usage() {
  cat <<'EOF'
사용법: sample_check.sh [옵션]

  --report-dir DIR   리포트 저장 디렉터리 (기본: 현재 디렉터리)
  --no-color         컬러 출력 비활성화 (Ansible·로그 수집용)
  --exit-zero        FAIL 항목이 있어도 종료 코드 0 반환
  -h, --help         이 도움말
  --version          버전 출력

종료 코드: 0 = 모든 항목 PASS(WARN 포함), 1 = FAIL 1건 이상, 2 = 사용법 오류
EOF
}

while (($#)); do
  case "$1" in
    --report-dir) REPORT_DIR="${2:?--report-dir 값이 필요합니다}"; shift 2 ;;
    --no-color)   USE_COLOR=0; shift ;;
    --exit-zero)  EXIT_ZERO=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    --version)    echo "sample_check.sh v${VERSION}"; exit 0 ;;
    *) echo "알 수 없는 옵션: $1" >&2; usage >&2; exit 2 ;;
  esac
done

mkdir -p "$REPORT_DIR" || { echo "리포트 디렉터리를 만들 수 없습니다: $REPORT_DIR" >&2; exit 2; }

if [[ $USE_COLOR -eq 1 && -t 1 ]]; then
  C_PASS=$'\e[32m'; C_FAIL=$'\e[31m'; C_WARN=$'\e[33m'; C_END=$'\e[0m'
else
  C_PASS=""; C_FAIL=""; C_WARN=""; C_END=""
fi

HOSTNAME_S="$(hostname 2>/dev/null || echo unknown)"
OS_S="$( (. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-unknown}") || echo unknown )"
TS="$(date +%Y%m%d-%H%M%S)"
TS_H="$(date '+%Y-%m-%d %H:%M:%S %z')"
TXT="$REPORT_DIR/sample_report_${HOSTNAME_S}_${TS}.txt"
CSV="$REPORT_DIR/sample_report_${HOSTNAME_S}_${TS}.csv"

TOTAL=0; PASS=0; FAIL=0; WARN=0
ROWS=()

# ---------------------------------------------------------------------------
# 결과 기록        record <ID> <분류> <항목> <PASS|FAIL|WARN> <상세> <기준>
# ---------------------------------------------------------------------------
record() {
  local id="$1" cat="$2" item="$3" status="$4" detail="$5" basis="$6"
  TOTAL=$((TOTAL + 1))
  case "$status" in
    PASS) PASS=$((PASS + 1)); local c="$C_PASS" ;;
    FAIL) FAIL=$((FAIL + 1)); local c="$C_FAIL" ;;
    *)    WARN=$((WARN + 1)); local c="$C_WARN" ;;
  esac
  printf '[%s] %-8s | %-28s | %s\n' "$status" "$id" "$item" "$detail" >> "$TXT"
  ROWS+=("$id,$cat,$item,$status,\"${detail//\"/\"\"}\",\"$basis\"")
  printf '[%s] %-8s | %-28s | %s\n' "${c}${status}${C_END}" "$id" "$item" "$detail"
}

# 점검 대상 경로 (테스트 시 환경변수로 덮어쓸 수 있음)
SSHD_MAIN="${SSHD_MAIN:-/etc/ssh/sshd_config}"
SSHD_DROPIN_DIR="${SSHD_DROPIN_DIR:-/etc/ssh/sshd_config.d}"
LOGIN_DEFS="${LOGIN_DEFS:-/etc/login.defs}"

# sshd 설정값 조회 — 드롭인(sshd_config.d)이 주 설정보다 우선하는 sshd 동작을 그대로 따릅니다.
sshd_get() {
  local key="$1" f
  for f in "$SSHD_DROPIN_DIR"/*.conf "$SSHD_MAIN"; do
    [[ -r "$f" ]] || continue
    awk -v k="$key" 'tolower($1)==tolower(k) {print $2; found=1; exit} END{if(!found) exit 1}' "$f" 2>/dev/null && return 0
  done
  return 1
}

# login.defs 값 조회 (주석 처리된 기본값은 미설정으로 봅니다)
defs_get() {
  local key="$1"
  [[ -r "$LOGIN_DEFS" ]] || return 1
  awk -v k="$key" '$1==k {print $2; found=1; exit} END{if(!found) exit 1}' "$LOGIN_DEFS"
}

echo "================================================================================" | tee "$TXT"
echo " Rocky Linux 9 / RHEL 9 서버 보안 점검 샘플 보고서" | tee -a "$TXT"
echo "================================================================================" | tee -a "$TXT"
{
  printf ' 점검 일시 : %s\n' "$TS_H"
  printf ' 호스트명  : %s\n' "$HOSTNAME_S"
  printf ' OS        : %s\n' "$OS_S"
  printf ' 스크립트  : sample_check.sh v%s (전체 킷 32개 항목 중 8개 샘플)\n' "$VERSION"
  printf ' 기준      : ISMS-P / 주요정보통신기반시설 보안 가이드 기반 서버 보안 기준\n'
  echo '--------------------------------------------------------------------------------'
} | tee -a "$TXT"

[[ $EUID -ne 0 ]] && echo "WARN: root 권한이 아닙니다. 일부 항목이 FAIL/WARN으로 오탐될 수 있습니다." | tee -a "$TXT"

# --- SSH -------------------------------------------------------------------
v="$(sshd_get PermitRootLogin || true)"
[[ "$v" == "no" ]] && record SSH-01 SSH "SSH root 원격 접속 제한" PASS "PermitRootLogin=no" "PermitRootLogin no" \
                   || record SSH-01 SSH "SSH root 원격 접속 제한" FAIL "PermitRootLogin=${v:-unset} (기준: no)" "PermitRootLogin no"

v="$(sshd_get MaxAuthTries || true)"
if [[ -n "$v" && "$v" =~ ^[0-9]+$ && "$v" -le 4 ]]; then
  record SSH-02 SSH "SSH 인증 시도 횟수 제한" PASS "MaxAuthTries=$v (기준: 4 이하)" "MaxAuthTries <= 4"
else
  record SSH-02 SSH "SSH 인증 시도 횟수 제한" FAIL "MaxAuthTries=${v:-unset} (기준: 4 이하)" "MaxAuthTries <= 4"
fi

# --- 계정 ------------------------------------------------------------------
v="$(defs_get PASS_MAX_DAYS || true)"
if [[ -n "$v" && "$v" =~ ^[0-9]+$ && "$v" -le 90 ]]; then
  record ACCT-01 ACCT "패스워드 최대 사용 기간" PASS "PASS_MAX_DAYS=$v (기준: 90일 이하)" "PASS_MAX_DAYS <= 90"
else
  record ACCT-01 ACCT "패스워드 최대 사용 기간" FAIL "PASS_MAX_DAYS=${v:-unset} (기준: 90일 이하)" "PASS_MAX_DAYS <= 90"
fi

v="$(defs_get PASS_MIN_LEN || true)"
if [[ -n "$v" && "$v" =~ ^[0-9]+$ && "$v" -ge 10 ]]; then
  record ACCT-03 ACCT "패스워드 최소 길이" PASS "PASS_MIN_LEN=$v (기준: 10자 이상)" "PASS_MIN_LEN >= 10"
else
  record ACCT-03 ACCT "패스워드 최소 길이" FAIL "PASS_MIN_LEN=${v:-unset} (기준: 10자 이상)" "PASS_MIN_LEN >= 10"
fi

# --- 세션 ------------------------------------------------------------------
v="$( ( grep -rhoE '^[[:space:]]*(readonly[[:space:]]+)?TMOUT=[0-9]+' /etc/profile /etc/profile.d/*.sh /etc/bashrc 2>/dev/null | grep -oE '[0-9]+') | sort -n | tail -1 )"
if [[ -n "$v" && "$v" -le 600 ]]; then
  record SESS-01 SESS "쉘 세션 타임아웃 (TMOUT)" PASS "TMOUT=$v (기준: 600초 이하)" "TMOUT <= 600"
else
  record SESS-01 SESS "쉘 세션 타임아웃 (TMOUT)" FAIL "TMOUT=${v:-미설정} (기준: 600초 이하)" "TMOUT <= 600"
fi

# --- 서비스 ----------------------------------------------------------------
if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld 2>/dev/null; then
  record SVC-02 SVC "방화벽(firewalld) 활성화" PASS "firewalld active" "firewalld active & enabled"
elif command -v firewall-cmd >/dev/null 2>&1; then
  record SVC-02 SVC "방화벽(firewalld) 활성화" FAIL "firewalld inactive" "firewalld active & enabled"
else
  record SVC-02 SVC "방화벽(firewalld) 활성화" FAIL "firewalld(firewall-cmd) 미설치" "firewalld active & enabled"
fi

rt="$(getenforce 2>/dev/null || echo unavailable)"
cfg="$(awk -F= '/^SELINUX=/ {print $2}' /etc/selinux/config 2>/dev/null | tr -d '"' || true)"
if [[ "$rt" == "Enforcing" && "$cfg" == "enforcing" ]]; then
  record SVC-03 SVC "SELinux Enforcing 모드" PASS "runtime=Enforcing, config=enforcing" "runtime Enforcing + config enforcing"
else
  record SVC-03 SVC "SELinux Enforcing 모드" FAIL "runtime=$rt, config=${cfg:-unset}" "runtime Enforcing + config enforcing"
fi

# --- 파일 권한 -------------------------------------------------------------
if [[ -e /etc/shadow ]]; then
  perm="$(stat -c '%a %U:%G' /etc/shadow 2>/dev/null)"
  mode="${perm%% *}"; owner="${perm#* }"
  case "$mode" in
    0|00|000|400|600)
      if [[ "$owner" == "root:root" ]]; then
        record FILE-02 FILE "/etc/shadow 권한" PASS "$perm" "000/400/600 root:root"
      else
        record FILE-02 FILE "/etc/shadow 권한" FAIL "$perm (소유자 root:root 필요)" "000/400/600 root:root"
      fi ;;
    *) record FILE-02 FILE "/etc/shadow 권한" FAIL "$perm (기준: 000/400/600 root:root)" "000/400/600 root:root" ;;
  esac
else
  record FILE-02 FILE "/etc/shadow 권한" WARN "/etc/shadow 파일 없음 또는 읽기 불가" "000/400/600 root:root"
fi

# ---------------------------------------------------------------------------
# 요약 및 리포트 저장
# ---------------------------------------------------------------------------
result="PASS"; ((FAIL > 0)) && result="FAIL"
{
  echo '--------------------------------------------------------------------------------'
  printf ' 점검 요약 : TOTAL=%d / PASS=%d / FAIL=%d / WARN=%d\n' "$TOTAL" "$PASS" "$FAIL" "$WARN"
  if [[ "$result" == "PASS" ]]; then
    printf ' 종합 결과 : PASS\n'
  else
    printf ' 종합 결과 : FAIL (조치 필요: %d건)\n' "$FAIL"
  fi
  printf ' TXT 리포트: %s\n' "$TXT"
  printf ' CSV 리포트: %s\n' "$CSV"
  echo '================================================================================'
} | tee -a "$TXT"

{
  echo 'id,category,item,status,detail,basis'
  for r in "${ROWS[@]}"; do echo "$r"; done
} > "$CSV"

((FAIL > 0)) && [[ $EXIT_ZERO -eq 0 ]] && exit 1
exit 0
