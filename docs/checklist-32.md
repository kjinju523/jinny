# 점검 항목 32개 · PASS 기준

전체 킷의 점검 엔진이 판정하는 항목과 기준입니다. 공개 샘플 스크립트(`scripts/sample_check.sh`)는 이 중 8개(★)를 같은 형식으로 구현하고 있습니다.

판정 규칙: 기준을 만족하면 `PASS`, 만족하지 않으면 `FAIL`, 자동 판정이 부적절하거나 권자 확인이 필요하면 `WARN`.

## SSH

| ID | 점검 항목 | PASS 기준 | 샘플 |
|---|---|---|:--:|
| SSH-01 | SSH root 원격 접속 제한 | `PermitRootLogin no` | ★ |
| SSH-02 | SSH 인증 시도 횟수 제한 | `MaxAuthTries` ≤ 4 | ★ |
| SSH-03 | SSH 클라이언트 유휴 세션 타임아웃 | `ClientAliveInterval × ClientAliveCountMax` ≤ 600초 | |
| SSH-04 | SSH 로그인 배너 설정 | `Banner` 지정 및 배너 파일 존재 | |
| SSH-05 | SSH 빈 패스워드 로그인 금지 | `PermitEmptyPasswords no` | |
| SSH-06 | SSH X11 포워딩 비활성화 | `X11Forwarding no` | |

## 계정

| ID | 점검 항목 | PASS 기준 | 샘플 |
|---|---|---|:--:|
| ACCT-01 | 패스워드 최대 사용 기간 | `PASS_MAX_DAYS` ≤ 90일 | ★ |
| ACCT-02 | 패스워드 최소 사용 기간 | `PASS_MIN_DAYS` ≥ 7일 (1~6일은 WARN) | |
| ACCT-03 | 패스워드 최소 길이 | `PASS_MIN_LEN` ≥ 10자 | ★ |
| ACCT-04 | 패스워드 복잡도 (pwquality) | `minlen ≥ 10` 이며 `minclass ≥ 3` 또는 4종 `credit=-1` | |
| ACCT-05 | 패스워드 재사용 제한 | PAM `remember=` 설정 (미설정 시 WARN) | |
| ACCT-06 | 불필요 시스템 계정 로그인 쉘 제한 | adm·lp·sync·shutdown·halt·mail·news·uucp·operator·games·gopher → `nologin`/`false` | |
| ACCT-07 | root 외 UID 0 계정 미존재 | UID 0 계정이 root 뿐 | |
| ACCT-08 | 빈 패스워드 계정 미존재 | `/etc/shadow`에 빈 패스워드 없음 | |

## 세션

| ID | 점검 항목 | PASS 기준 | 샘플 |
|---|---|---|:--:|
| SESS-01 | 쉘 세션 타임아웃 (TMOUT) | `TMOUT` ≤ 600초로 설정 | ★ |
| SESS-02 | 로그인 경고 배너 파일 | `/etc/issue.net` 존재·비어 있지 않음 (아니면 WARN) | |

## 서비스

| ID | 점검 항목 | PASS 기준 | 샘플 |
|---|---|---|:--:|
| SVC-01 | 취약 레거시 서비스 비활성화 | telnet·rsh·rlogin·rexec·vsftpd·tftp·xinetd 미설치 또는 비활성 | |
| SVC-02 | 방화벽(firewalld) 활성화 및 정책 | active + enabled, 기본 존이 `trusted` 아님 | ★ |
| SVC-03 | SELinux Enforcing 모드 | 런타임 Enforcing + 설정 파일 `SELINUX=enforcing` | ★ |
| SVC-04 | 시각 동기화 서비스 | `chronyd` 또는 `ntpd` active + enabled | |
| SVC-05 | 감사 로그 서비스 | `auditd` active + enabled | |
| SVC-06 | 시스템 로그 서비스 | `rsyslog` active (아니면 WARN) | |
| SVC-07 | 자동 보안 업데이트 | `dnf-automatic.timer` active (아니면 WARN) | |

## 파일 권한

| ID | 점검 항목 | PASS 기준 | 샘플 |
|---|---|---|:--:|
| FILE-01 | `/etc/passwd` | `644 root:root` | |
| FILE-02 | `/etc/shadow` | `000/400/600 root:root` | ★ |
| FILE-03 | `/etc/group` | `644 root:root` | |
| FILE-04 | `/etc/gshadow` | `000/400/600 root:root` | |
| FILE-05 | `/etc/hosts` | `644 root:root` | |
| FILE-06 | `/etc/crontab` | `600 root:root` | |
| FILE-07 | `/etc/ssh/sshd_config` | `600 root:root` | |
| FILE-08 | `/etc/login.defs` | `644 root:root` | |
| FILE-09 | `/etc/security/pwquality.conf` | `644 root:root` | |

## 종료 코드

| 코드 | 의미 |
|---|---|
| `0` | 모든 항목 PASS (WARN 포함) |
| `1` | FAIL 1건 이상 |
| `2` | 사용법 오류 |
