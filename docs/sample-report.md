# 리포트 형식 예시

한 번의 실행으로 두 개의 파일이 생성됩니다. 아래는 Rocky Linux 9.4 호스트(`web01`)에서 공개 샘플 스크립트(8개 항목)를 실행했을 때의 **형식 예시**입니다.

## 1. TXT 보고서 — `sample_report_web01_20261217-170211.txt`

```text
================================================================================
 Rocky Linux 9 / RHEL 9 서버 보안 점검 샘플 보고서
================================================================================
 점검 일시 : 2026-12-17 17:02:11 +0900
 호스트명  : web01
 OS        : Rocky Linux 9.4 (Blue Onyx)
 스크립트  : sample_check.sh v0.1.0-sample (전체 킷 32개 항목 중 8개 샘플)
 기준      : ISMS-P / 주요정보통신기반시설 보안 가이드 기반 서버 보안 기준
--------------------------------------------------------------------------------
[PASS] SSH-01   | SSH root 원격 접속 제한          | PermitRootLogin=no
[FAIL] SSH-02   | SSH 인증 시도 횟수 제한          | MaxAuthTries=6 (기준: 4 이하)
[PASS] ACCT-01  | 패스워드 최대 사용 기간          | PASS_MAX_DAYS=90 (기준: 90일 이하)
[FAIL] ACCT-03  | 패스워드 최소 길이               | PASS_MIN_LEN=5 (기준: 10자 이상)
[PASS] SESS-01  | 쉘 세션 타임아웃 (TMOUT)         | TMOUT=600 (기준: 600초 이하)
[PASS] SVC-02   | 방화벽(firewalld) 활성화         | firewalld active
[PASS] SVC-03   | SELinux Enforcing 모드           | runtime=Enforcing, config=enforcing
[PASS] FILE-02  | /etc/shadow 권한                 | 000 root:root
--------------------------------------------------------------------------------
 점검 요약 : TOTAL=8 / PASS=6 / FAIL=2 / WARN=0
 종합 결과 : FAIL (조치 필요: 2건)
 TXT 리포트: ./sample_report_web01_20261217-170211.txt
 CSV 리포트: ./sample_report_web01_20261217-170211.csv
================================================================================
```

읽는 방법:

- `[상태] ID | 항목 | 상세(현재값 + 기준)` — 담당자가 코드를 열지 않고 조치 방향을 알 수 있게 현재값과 기준을 함께 남깁니다.
- `WARN`은 자동 판정이 부적절한 항목입니다(예: root 권한 없이 실행, root 권한 필요 파일 읽기 실패, 권장 사항 미설정).
- 마지막 3줄의 `TOTAL / PASS / FAIL / WARN`과 `종합 결과`가 요약이며, 같은 내용이 감사용으로 남습니다.

## 2. CSV — `sample_report_web01_20261217-170211.csv`

엑셀·감사 시스템·티켓 자동 생성에 그대로 넣을 수 있는 형식입니다. 머리글은 `id,category,item,status,detail,basis` 고정.

```csv
id,category,item,status,detail,basis
SSH-01,SSH,SSH root 원격 접속 제한,PASS,"PermitRootLogin=no","PermitRootLogin no"
SSH-02,SSH,SSH 인증 시도 횟수 제한,FAIL,"MaxAuthTries=6 (기준: 4 이하)","MaxAuthTries <= 4"
ACCT-01,ACCT,패스워드 최대 사용 기간,PASS,"PASS_MAX_DAYS=90 (기준: 90일 이하)","PASS_MAX_DAYS <= 90"
ACCT-03,ACCT,패스워드 최소 길이,FAIL,"PASS_MIN_LEN=5 (기준: 10자 이상)","PASS_MIN_LEN >= 10"
SESS-01,SESS,쉘 세션 타임아웃 (TMOUT),PASS,"TMOUT=600 (기준: 600초 이하)","TMOUT <= 600"
SVC-02,SVC,방화벽(firewalld) 활성화,PASS,"firewalld active","firewalld active & enabled"
SVC-03,SVC,SELinux Enforcing 모드,PASS,"runtime=Enforcing, config=enforcing","runtime Enforcing + config enforcing"
FILE-02,FILE,/etc/shadow 권한,PASS,"000 root:root","000/400/600 root:root"
```

`basis` 열이 따로 있는 이유는, 같은 `FAIL`이라도 **기준이 바뀌면 판정이 달라지기** 때문입니다. 감사 시점의 기준을 증적에 함께 묶어 두면 나중에 기준 개정 여부를 따로 추적하지 않아도 됩니다.

## 3. 전체 킷(32개 항목)의 리포트

형식은 완전히 동일하고, 항목 줄이 32개로 늘어납니다. 카테고리는 `SSH · ACCT · SESS · SVC · FILE` 다섯 가지이며, 요약 줄에는 `TOTAL=32 / PASS=… / FAIL=… / WARN=…`이 찍힙니다. 항목별 기준은 [checklist-32.md](checklist-32.md)에 있습니다.

## 4. Ansible 실행 시

`reports/<inventory_hostname>/` 아래에 호스트별로 같은 두 파일이 쌓입니다.

```text
reports/
├── web01/sample_report_web01_20261217-170211.txt
├── web01/sample_report_web01_20261217-170211.csv
├── db01/sample_report_db01_20261217-170215.txt
└── db01/sample_report_db01_20261217-170215.csv
```

대상 호스트에는 스크립트와 리포트가 남지 않습니다(임시 디렉터리를 `always` 블록에서 삭제).
