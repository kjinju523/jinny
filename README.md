# Rocky Linux 9 / RHEL 9 보안 점검·하드닝 자동화 (ISMS-P 기준)

**Security check & hardening automation for Rocky Linux 9 / RHEL 9** — 읽기 전용 점검 스크립트와, 그 점검을 수십~수백 대에서 같은 결과로 반복하기 위한 Ansible 배포 구조를 정리한 공개 샘플입니다. ISMS-P / 주요정보통신기반시설 보안 가이드의 서버 항목을 기준으로 삼았습니다.

> 이 저장소는 **공개용 샘플**입니다. 전체 점검 32개 항목 중 8개를 담은 읽기 전용 점검 스크립트 1개와, 설계 문서(32개 항목 구조 · 10단계 하드닝 · 백업/롤백 아키텍처 · 리포트 형식)를 공개합니다. 하드닝 적용 스크립트와 Ansible 하드닝 플레이북은 별도 배포 대상입니다. ([공개 범위](docs/architecture.md#공개-범위))

---

## What this shows

- **읽기 전용 점검(read-only)** — 설정을 바꾸지 않고 현재 상태만 판정해 `PASS / FAIL / WARN`과 근거(기준값)를 남깁니다. 감사·증적 대응에 그대로 쓰는 형식입니다.
- **사람이 읽는 보고서 + 엑셀로 넘기는 CSV** — 같은 실행에서 `TXT`(보고서)와 `CSV`(`id,category,item,status,detail,basis`)를 동시에 생성합니다.
- **자동화 가능한 출력** — `--no-color`, `--exit-zero`, 종료 코드 규약(`0` 정상 / `1` FAIL 존재 / `2` 사용법 오류)으로 CI·Ansible에서 그대로 소비할 수 있습니다.
- **다수 서버 확장** — 같은 스크립트를 Ansible로 복사·실행·리포트 수집·원격 정리까지 한 번에 처리하는 흐름을 `ansible/`에 예시로 넣었습니다.
- **안전한 변경 절차** — 하드닝은 `--dry-run` 미리보기 → 변경 전 자동 백업 → `restore.sh` 원클릭 롤백 → `sshd -t` 검증 → 1대 선 적용 → 전체 확장 순서로만 진행합니다. (설계는 [docs/architecture.md](docs/architecture.md))

---

## Quick start

```bash
git clone https://github.com/kjinju523/rocky9-isms-hardening-ansible.git
cd rocky9-isms-hardening-ansible
chmod +x scripts/sample_check.sh

# 읽기 전용 점검 (시스템 변경 없음)
sudo ./scripts/sample_check.sh
#   -> ./sample_report_<hostname>_<YYYYMMDD-HHMMSS>.txt / .csv

# 리포트 위치 지정, CI용 출력
sudo ./scripts/sample_check.sh --report-dir ./reports --no-color
sudo ./scripts/sample_check.sh --no-color --exit-zero   # FAIL이어도 종료 코드 0
```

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
[PASS] SSH-01   | SSH root 원격 접속 제한            | PermitRootLogin=no
[FAIL] SSH-02   | SSH 인증 시도 횟수 제한            | MaxAuthTries=6 (기준: 4 이하)
...
--------------------------------------------------------------------------------
 점검 요약 : TOTAL=8 / PASS=6 / FAIL=2 / WARN=0
 종합 결과 : FAIL (조치 필요: 2건)
 TXT 리포트: ./sample_report_web01_20261217-170211.txt
 CSV 리포트: ./sample_report_web01_20261217-170211.csv
================================================================================
```

전체 출력 예시(리포트 파일·CSV)는 [docs/sample-report.md](docs/sample-report.md)에 있습니다.

## Ansible로 여러 대에 한 번에

```bash
cp ansible/inventory.ini.example ansible/inventory.ini
vi ansible/inventory.ini                       # 대상 호스트/계정 수정
ansible all -i ansible/inventory.ini -m ping    # 연결 확인
ansible-playbook -i ansible/inventory.ini ansible/playbook_sample_check.yml
#   -> ./reports/<inventory_hostname>/sample_report_*.txt / .csv
```

플레이북은 `stat`/`assert`로 스크립트 존재를 확인하고, 대상 호스트에 임시 디렉터리를 만들어 스크립트를 복사(mode 0700, root:root)한 뒤 실행하고, 리포트만 `fetch`한 다음 임시 디렉터리를 `always` 블록에서 지웁니다. 원격에 잔존물을 남기지 않습니다.

---

## 문서

| 문서 | 내용 |
|---|---|
| [docs/architecture.md](docs/architecture.md) | 전체 구조, 10단계 하드닝 설계, 백업·롤백 아키텍처, Ansible 흐름, 공개 범위 |
| [docs/checklist-32.md](docs/checklist-32.md) | 점검 32개 항목과 PASS 기준 표 (SSH·계정·세션·서비스·파일 권한) |
| [docs/sample-report.md](docs/sample-report.md) | TXT 리포트·CSV 리포트 실제 형식 예시 |

## 전제와 한계

- 대상: Rocky Linux 9.x (RHEL 9 계열 호환), `bash` 4.0+, `systemd`, `openssh-server`, `firewalld`, `dnf`
- root 또는 sudo 권한이 필요합니다. 비root 실행 시 `/etc/shadow` 등 일부 항목이 `WARN`으로 떨어집니다.
- 샘플 스크립트는 **아무것도 변경하지 않습니다.** 하드닝 적용 절차와 롤백 설계는 [docs/architecture.md](docs/architecture.md)에 문서로만 공개되어 있습니다.

## License

이 저장소의 코드와 문서는 MIT 라이선스를 따릅니다. ([LICENSE](LICENSE))
전체 점검·하드닝 킷(별도 배포본)에는 별도 라이선스가 적용됩니다.
