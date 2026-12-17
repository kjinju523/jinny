# 설계 문서 — 보안 점검·하드닝 자동화 아키텍처

이 문서는 공개 샘플에 담지 않은 부분(전체 32개 항목 점검 엔진, 10단계 하드닝, Ansible 하드닝 플레이북)의 **설계**를 설명합니다. 코드가 아니라 구조와 절차, 그리고 왜 그렇게 만들었는지를 남기는 것이 목적입니다.

---

## 1. 전체 구조

```text
[점검 계층]  ISMS-P / 주요정보통신기반시설 보안 가이드 → 32개 항목 · PASS 기준 정의
     │
     ├─ 점검 스크립트 (read-only)  ──►  TXT 보고서 + CSV(감사 증적)
     │        └ 공개 샘플: 8개 항목 (scripts/sample_check.sh)
     │
[변경 계층]
     │
     ├─ 하드닝 스크립트 (10단계)  ──►  변경 전 백업 + 복원 스크립트 + 결과 리포트
     │        └ --dry-run(미리보기) / --skip-dnf-update / --strict-firewall
     │
[배포 계층]
     │
     └─ Ansible 플레이북  ──►  인벤토리 전체 서버에 일괄 (점검 / 하드닝)
               ├ 스크립트 복사 → 실행 → 리포트 fetch → 원격 임시 파일 정리
               └ --limit web01 으로 1대 선 검증 후 전체 확장
```

세 계층을 분리한 이유는 **점검은 언제든 안전하게 반복**할 수 있어야 하고, **변경은 승인된 창구(창 시간·절차)에서만** 일어나야 하기 때문입니다. 점검 도구가 변경 도구를 겸하면 감사 대응과 운영 적용의 경계가 무너집니다.

## 2. 공개 범위

| 구성 | 공개 | 설명 |
|---|:--:|---|
| 점검 스크립트 8개 항목 샘플 (`scripts/sample_check.sh`) | ✅ | 같은 인터페이스(`--report-dir`, `--no-color`, `--exit-zero`)의 축소판 |
| 32개 항목 구조·PASS 기준 (`docs/checklist-32.md`) | ✅ | 무엇을 어떤 기준으로 보는지 문서로 공개 |
| 10단계 하드닝 설계·백업/롤백 아키텍처 (이 문서) | ✅ | 절차와 안전장치 설계 |
| 리포트 형식 예시 (`docs/sample-report.md`) | ✅ | TXT·CSV 실제 형식 |
| Ansible **점검** 플레이북 (`ansible/playbook_sample_check.yml`) | ✅ | 샘플 스크립트 실행·리포트 수집·원격 정리 흐름 |
| 전체 점검 엔진(32개 항목) | ⛔ | 별도 배포 |
| 하드닝 스크립트(10단계, `--dry-run`·백업·롤백 구현) | ⛔ | 별도 배포 |
| Ansible 하드닝 플레이북 | ⛔ | 별도 배포 |

## 3. 점검 항목 설계 원칙

1. **읽기 전용** — 점검 실행이 서버 상태를 바꾸지 않습니다. 그래서 운영 시간에도 돌릴 수 있고, 같은 서버를 반복 점검해도 결과가 달라지지 않습니다.
2. **판정에 근거를 붙인다** — `FAIL`만 던지지 않고 `현재값 (기준: …)`을 함께 남깁니다. 보고서를 받은 담당자가 코드를 열지 않아도 조치 방향을 알 수 있어야 합니다.
3. **자동 판정이 애매한 항목은 `WARN`** — 예: 패스워드 재사용 제한(PAM `remember=`) 미설정, `rsyslog` 대신 `systemd-journald` 단독 운영, root 권한 없이 실행돼 `/etc/shadow`를 읽지 못한 경우. 확인이 필요한 것을 `FAIL`로 부풀리면 보고서 신뢰도가 떨어집니다.
4. **SSH 설정은 드롭인 우선** — Rocky 9의 `sshd_config`는 상단에서 `/etc/ssh/sshd_config.d/*.conf`를 Include 하므로, sshd의 "먼저 얻은 값이 이긴다" 규칙을 그대로 따라 **드롭인 → 주 설정** 순으로 읽습니다. 주 설정만 읽으면 실제 적용값과 다른 판정이 나옵니다.
5. **출력은 두 벌** — 사람이 읽는 TXT, 엑셀·감사 시스템이 먹는 CSV(`id,category,item,status,detail,basis`).

## 4. 10단계 하드닝 설계

변경은 아래 순서로만 일어납니다. 순서 자체가 안전장치입니다 — 접속 경로(SSH)를 막는 변경을 마지막에 검증하고, 서비스 중단 가능성이 큰 작업(패키지 업데이트)은 별도 옵션으로 분리했습니다.

| 단계 | 작업 | 주요 변경 대상 | 설계 의도 |
|---|---|---|---|
| 1 | SSH root 원격 접속 제한 | `sshd_config` → `PermitRootLogin no` | 계정 권한 최소화. 9단계에서 `sshd -t`로 검증 후 reload |
| 2 | 패스워드 정책·세션 타임아웃 | `login.defs`(`PASS_MAX_DAYS 90`, `PASS_MIN_DAYS 7`, `PASS_MIN_LEN 10`), `pwquality.conf`(`minlen=10`, credit 4종, `maxclassrepeat`), `/etc/profile.d/*-tmout.sh`(`readonly TMOUT`) | 정책 파일과 쉘 기본값을 함께 맞춰야 실제로 걸린다 |
| 3 | 불필요 시스템 계정 쉘 제한 | `adm·lp·sync·shutdown·halt·mail·news·uucp·operator·games·gopher` → `/sbin/nologin` | 서비스 계정의 대화형 로그인 차단 |
| 4 | 취약 레거시 서비스 비활성화 | `telnet`·`rsh`·`rlogin`·`rexec`·`vsftpd`·`tftp`·`xinetd` stop/disable (설치된 경우만) | 미설치를 FAIL로 만들지 않고, 설치돼 있으면 확실히 내린다 |
| 5 | 방화벽 하드닝 | `firewalld` enable/start, `ssh` 허용, 기본 존 `trusted`→`public`, `--strict-firewall` 시 ssh 외 제거 | 기본은 "ssh만 열고 나머지 존 설정은 유지" — 고객 서비스 포트 차단 사고 방지 |
| 6 | SELinux Enforcing | `/etc/selinux/config` → `enforcing` | `Disabled` 상태면 임의 전환하지 않고 `WARN` (부팅 실패 위험) |
| 7 | 패키지·자동 보안 업데이트 | `dnf -y update`(옵션), `dnf-automatic`(`upgrade_type=security`, apply), timer 활성화 | 커널 변경 리스크가 있어 `--skip-dnf-update`로 분리 |
| 8 | 감사 로그 | `auditd` enable --now | |
| 9 | SSH 세부 설정·배너 | `/etc/issue.net`, `MaxAuthTries 3`, `ClientAliveInterval 300`×`CountMax 2`(유휴 600초), `PermitEmptyPasswords no`, `X11Forwarding no`, `Banner`, 드롭인 파일 | 변경 후 `sshd -t` 검증, 실패 시 자동 원복 후 reload |
| 10 | 주요 설정 파일 권한 | `passwd 644`, `shadow 000`, `group 644`, `gshadow 000`, `hosts 644`, `crontab 600`, `sshd_config 600`, `login.defs 644`, `pwquality.conf 644`, 드롭인 600 (모두 root:root) | 권한 변경 전 원래 mode/소유자를 기록해 두고 롤백 때 복원 |

### 실행 옵션 설계

| 옵션 | 의미 |
|---|---|
| `--dry-run` | 어떤 파일의 어떤 키가 `현재값 -> 변경값`으로 바뀌는지 전부 출력. 시스템 변경·패키지 설치·백업 디렉터리 생성조차 하지 않음 |
| `--report-dir DIR` | 결과 리포트(`*_report_*.txt`)와 상세 로그(`*_run_*.log`) 위치 |
| `--backup-dir DIR` | 백업 위치 지정 (기본 `/root/security_backup_<YYYYMMDD-HHMMSS>`) |
| `--skip-dnf-update` | 전체 패키지 업데이트 생략 (자동 보안 업데이트 설정은 수행) |
| `--strict-firewall` | `public` 존에서 `ssh` 외 서비스 제거 — 외부 서비스 포트가 열린 서버에는 쓰지 말 것 |

## 5. 백업·롤백 아키텍처

변경은 **"되돌릴 수 있다"는 것이 증명된 상태에서만** 실행됩니다.

```text
/root/security_backup_<YYYYMMDD-HHMMSS>/
├── files/                       # 원본 경로 구조 그대로 보관 (etc/ssh/sshd_config …)
├── EXISTED.txt                  # 변경 전에 존재하던 파일 목록
├── NOT_EXISTED.txt              # 이번에 새로 만든 파일 목록 (롤백 시 삭제 대상)
├── original_permissions.txt     # 10단계 권한 변경 전 mode/소유자 기록
└── restore.sh                   # 원클릭 롤백 (mode 700)
```

`restore.sh`가 하는 일:

1. `files/` 아래 원본을 원래 경로로 복원
2. `NOT_EXISTED.txt`에 기록된 신규 파일(드롭인 conf, tmout 스크립트 등) 삭제
3. `original_permissions.txt` 기준으로 mode/소유자 복원
4. `sshd` 재적용, `firewall-cmd --reload`
5. SELinux 설정 변경은 재부팅 후 완전 반영(롤백도 동일)

백업을 `/root`에 두는 이유는 하드닝으로 root 원격 접속을 막은 뒤에도 콘솔·sudo 세션에서 바로 복원할 수 있게 하기 위해서입니다. 권한은 700.

## 6. Ansible 흐름

점검·하드닝 플레이북이 같은 패턴을 씁니다.

```text
1) 제어 노드: 스크립트 존재 확인 (stat + assert)
2) 대상 호스트: tempfile 로 임시 디렉터리 생성 (/tmp/rocky9_isms_*)
3) copy 로 스크립트 전송 (mode 0700, root:root)   ← SFTP 없이 동작
4) command + argv 로 실행 (--report-dir <임시> --no-color)
5) fetch 로 리포트만 제어 노드 reports/<inventory_hostname>/ 로 회수 (flat: true)
6) 결과 요약 후 실패 판정 (점검은 rc 0/1 정상, 하드닝은 rc != 0 이면 FAIL)
7) always 블록에서 원격 임시 디렉터리 삭제
```

- `become: true`를 전제로 합니다. `fetch`는 root가 만든 리포트를 읽어야 하므로 become을 해제하면 실패합니다.
- 하드닝 플레이북은 `-e dry_run=true`, `-e skip_dnf_update=true`, `-e strict_firewall=true`, `-e backup_dir=/path` 변수를 받습니다.
- `--limit`으로 1대 선 검증 → 전체 확장. 100대 규모에서도 play 단위로 결과가 모입니다.

## 7. 운영 적용 순서 (권장)

```text
① 테스트 VM/스냅샷 리허설 (--dry-run)
② 1대 선 적용 → sudo 일반 계정 + SSH 키로 재접속 확인 (lock-out 방지)
③ 재점검 (점검 스크립트) → PASS 전환 확인
④ 전체 배포 (--limit 해제) → 리포트 회수 → 미적용 항목 별도 조치
```

> 1·9단계에서 root 직접 SSH를 막습니다. 적용 전에 **sudo 가능한 일반 계정 + SSH 키**가 별도 세션에서 동작하는지 반드시 확인해야 합니다. 패키지 업데이트(7단계)는 커널을 바꿀 수 있어 패치 일정과 분리할 수 있게 옵션으로 뺐습니다.
