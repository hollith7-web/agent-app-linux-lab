# 리눅스 상태 점검 미션 수행 내역서

2026년 12월 8일 KST에 로컬 Ubuntu 22.04.5 LTS x86_64 VM을 구성했다. 역할별 일반 계정으로 SSH에 접속해 원본 Agent 앱과 Bash 관제 스크립트를 배포했다. 앱의 Boot Sequence 5단계와 포트 리슨, cron 자동 누적, 보너스 두 가지를 실행으로 확인했다. ARM64 원본은 제공 ZIP에 있으며 실행 검증은 x86_64에서 수행했다.

## 필수 증거 체크리스트

| 항목 | 실제 관측 | 증적 |
| --- | --- | --- |
| SSH 20022 및 root 원격 차단 | 일반 계정 접속 성공, TCP 20022 리슨, `permitrootlogin no`, root 접속 종료 코드 255 | [SSH 유효 설정](evidence/02-firewall-and-listeners.txt), [root 접속 거부](evidence/03-root-login-denied.txt) |
| UFW 활성 및 인바운드 제한 | IPv4·IPv6에서 TCP 20022·15034만 허용, 기본 인바운드 거부 | [UFW 출력](evidence/02-firewall-and-listeners.txt) |
| 역할 계정과 협업 그룹 | `agent-admin`·`agent-dev`·`agent-test`, `agent-common`·`agent-core` 확인 | [id와 소유권](evidence/05-admin-ownership-and-acl.txt) |
| 디렉터리·ACL | QA 업로드 성공, dev가 같은 파일 수정, QA의 키·로그·스크립트 접근 차단 | [QA](evidence/06-qa-access.txt), [dev](evidence/07-developer-access.txt) |
| 앱 일반 계정 실행 | UID 1001, 5단계 `[OK]`, `Agent READY`, `0.0.0.0:15034` | [원본 앱 부팅](evidence/08-boot-and-inactive-warning.txt) |
| 모니터 콘솔 | 프로세스·포트·UFW·CPU·MEM·루트 디스크 검사. CPU·MEM 경고와 로그 추가 동시 확인 | [수동 실행과 cron](evidence/09-cron-and-active-monitor.txt) |
| 누적 로그 | `/var/log/agent-app/monitor.log`에 지정 형식으로 누적, `0660 agent-admin:agent-core` | [최근 로그](evidence/11-live-report-and-retention.txt) |
| 매분 cron 자동 실행 | 18:18:27에 2줄, 18:19:07에 3줄. 수동 호출 없이 40초 안에 기록 증가 | [crontab·전후 증적](evidence/09-cron-and-active-monitor.txt) |
| 회전 및 보너스 | 10 MiB·10개, 구간별 통계, 7일 압축 및 30일 아카이브 삭제 | [실패 조건·보너스 테스트](evidence/10-bonus-and-failure-tests.txt) |

## 1. SSH와 방화벽

Windows의 QEMU VM에서 실행했고 호스트 포워딩은 `127.0.0.1`로 한정했다. VM을 처음 부팅할 때 cloud-init으로 운영 일반 계정 `lab-operator`의 공개키와 root 소유 설정 도구를 배치했다. 최초 SSH 세션에서 설정 도구를 실행한 뒤 SSH 20022로 재접속을 확인하고 UFW를 활성화했다. 게스트의 TCP 22 리스너는 종료됐다.

```bash
# lab-operator의 초기 SSH 세션
sudo -n /usr/local/sbin/agent-lab-provision

# 새 포트로 실제 재접속한 뒤
ssh -p 20022 lab-operator@127.0.0.1
sudo -n /usr/local/sbin/agent-lab-enable-firewall
sudo -n /usr/local/sbin/agent-lab-network-evidence
```

[SSH 설정 파일](../sshd-agent-lab.conf)을 `/etc/ssh/sshd_config.d/00-agent-lab.conf`에 배치했다. `sshd -t`로 문법을, `sshd -T`로 실제 적용값을 확인한 뒤 `ssh.service`를 reload했다.

```text
Port 20022
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
AllowGroups lab-operator agent-common
```

[설정 도구](../agent-lab-provision)와 [활성화 도구](../agent-lab-enable-firewall)에서 UFW 기본 정책과 허용 규칙을 적용했다.

```bash
ufw default deny incoming
ufw default allow outgoing
ufw default deny routed
ufw allow 20022/tcp
ufw allow 15034/tcp
ufw --force enable
ufw status verbose
```

`ss -tulnp`에서 IPv4·IPv6의 SSH 20022와 앱의 IPv4 15034 리스너를 확인했다. root 접속 시도 결과는 `Permission denied (publickey)`였다. [네트워크 검증 출력](evidence/02-firewall-and-listeners.txt)

## 2. 역할별 계정과 디렉터리 권한

| SSH 계정 | 보조 그룹 | 담당 |
| --- | --- | --- |
| `agent-admin` | `agent-common`, `agent-core` | 원본 앱·관제 실행, 사용자 cron 관리 |
| `agent-dev` | `agent-common`, `agent-core` | 모니터와 보조 스크립트 작성·배치 |
| `agent-test` | `agent-common` | 공유 업로드 및 보호 경로 검증 |

`lab-operator`의 sudo 권한은 인수 없는 설치·방화벽 활성화·네트워크 확인 명령 세 개에 한정했다. `agent-admin`은 `/usr/sbin/ufw status`만 비대화형 sudo로 실행할 수 있다. 모니터와 앱 프로세스의 실행자는 `agent-admin`이다. [sudoers](../agent-lab.sudoers)

| 경로 | 소유자와 그룹 | 모드와 정책 |
| --- | --- | --- |
| `/home/agent-admin` | `agent-admin:agent-admin` | 계정 홈에 `agent-common:--x` ACL로 경로 통과 허용 |
| `$AGENT_HOME` | `root:agent-common` | `0750` |
| `$AGENT_HOME/upload_files` | `root:agent-common` | `2770` 및 기본 ACL. 세 계정 읽기·쓰기 |
| `$AGENT_HOME/api_keys` | `root:agent-core` | `2770` 및 기본 ACL. admin·dev 읽기·쓰기 |
| `$AGENT_HOME/api_keys/t_secret.key` | `root:agent-core` | `0660` |
| `/var/log/agent-app` | `root:agent-core` | `2770` 및 기본 ACL. admin·dev 읽기·쓰기 |
| `$AGENT_HOME/bin/monitor.sh` | `agent-dev:agent-core` | `0750`. admin은 읽기·실행 |
| `/var/log/monitor/agent-app/archive` | `root:agent-core` | `2770` 및 기본 ACL |

```bash
# 운영 계정의 설정 도구에서 역할별 보조 그룹과 ACL 적용
usermod -G agent-common,agent-core agent-admin
usermod -G agent-common,agent-core agent-dev
usermod -G agent-common agent-test
setfacl -m g:agent-common:--x /home/agent-admin
setfacl -m d:u::rwx,d:g::rwx,d:m::rwx,d:o::--- "$AGENT_HOME/upload_files"

# 일반 SSH 세션에서 확인
id agent-admin
id agent-dev
id agent-test
ls -ld "$AGENT_HOME" "$AGENT_HOME/upload_files" "$AGENT_HOME/api_keys" /var/log/agent-app
getfacl -p /home/agent-admin "$AGENT_HOME/upload_files" "$AGENT_HOME/api_keys" /var/log/agent-app
stat -c '%a %U:%G %n' "$AGENT_HOME/bin/monitor.sh"
```

같은 기본 ACL을 키·로그·아카이브 폴더에 적용했다. setgid가 새 항목의 그룹을 상속시키며, 기본 ACL이 신규 항목의 접근 권한을 정한다. QA가 생성한 업로드 파일은 `0660 agent-test:agent-common`이었고 개발 계정에서 내용을 추가할 수 있었다. [역할별 접근 출력](evidence/README.md#계정과-권한)

## 3. 원본 앱과 실행 환경

```bash
AGENT_HOME=/home/agent-admin/agent-app
AGENT_PORT=15034
AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
AGENT_KEY_PATH=$AGENT_HOME/api_keys/t_secret.key
AGENT_LOG_DIR=/var/log/agent-app
```

`t_secret.key`에는 미션에서 지정한 테스트 문자열 `agent_api_key_test` 한 줄을 넣었다. 원본 바이너리는 `AGENT_KEY_PATH`로 디렉터리를 받고 그 안의 `secret.key`를 열었다. [실행 래퍼](../run-app.sh)가 앱 프로세스에만 디렉터리 값을 전달하고, `secret.key -> t_secret.key` 상대 심볼릭 링크가 같은 키 파일을 가리킨다. 환경 파일의 값은 미션의 전체 파일 경로다. [초기 경로 오류](evidence/12-original-key-path-mismatch.txt), [파일명 오류](evidence/13-original-key-name-mismatch.txt)

```bash
# agent-admin SSH 세션
source /etc/agent-app.env
install -m 0750 agent-app-linux-x86 "$AGENT_APP_BINARY"
test "$AGENT_HOME/api_keys/secret.key" -ef "$AGENT_KEY_PATH"
sha256sum "$AGENT_APP_BINARY"
"$AGENT_HOME/bin/run-app.sh"
```

```text
[1/5] Checking User Account               [OK]
[2/5] Verifying Environment Variables     [OK]
[3/5] Checking Required Files             [OK]
[4/5] Checking Port Availability          [OK]
[5/5] Verifying Log Permission            [OK]
All Boot Checks Passed!
Agent READY
LISTEN 0 1 0.0.0.0:15034 0.0.0.0:* (PID 2660)
```

실제 배포 바이너리의 SHA-256 `cdbae8c066e734916b7cd25dc9e651818acf63b2e6817125ede5e85a4de0ff5a`는 제공 ZIP에서 추출한 원본과 일치했다. 검증 시 일반 계정의 의사 터미널로 부팅 출력을 저장했다. 직접 실행하는 SSH 세션에서는 Ctrl+C로 앱을 종료할 수 있다. [부팅 및 리슨 기록](evidence/08-boot-and-inactive-warning.txt)

## 4. 수동 관제, 누적 로그, cron

[monitor.sh](../monitor.sh)는 동일 바이너리를 실행하는 `agent-admin`의 PID를 찾아 TCP 15034 리스너 소유 PID와 대조한다. 프로세스나 포트가 비정상이면 `exit 1`로 중단하며 건강 로그는 남지 않는다. UFW 비활성과 자원 임계값 초과는 `[WARNING]`을 출력한 뒤 기록을 계속한다.

| 지표 | 수집 방법 | 경고 |
| --- | --- | --- |
| CPU | `/proc/stat`의 1초 간격 카운터 차이 | 20% 초과 |
| 메모리 | `(MemTotal - MemAvailable) / MemTotal × 100` | 10% 초과 |
| 루트 파일시스템 디스크 | `df -P /`의 `Use%` | 80% 초과 |

```text
Process agent-app-linux-x86 [OK] (candidate PIDs: 2658 2660)
TCP 15034 LISTEN [OK] (PID: 2660)
UFW [OK] (active)
CPU Usage : 42.4%
MEM Usage : 17.3%
DISK Used  : 18%
[WARNING] CPU threshold exceeded (42.4% > 20%)
[WARNING] MEM threshold exceeded (17.3% > 10%)
[INFO] Log appended: /var/log/agent-app/monitor.log
```

`agent-admin` SSH 세션에서 `bash ./register-cron.sh`를 실행하고 `crontab -l`로 확인했다.

```cron
* * * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/monitor.sh 2>&1 | /usr/bin/logger -t agent-app-monitor'
17 3 * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/retain-logs.sh 2>&1 | /usr/bin/logger -t agent-app-retention'
```

등록 전 `wc -l` 출력은 18:18:27 KST에 2줄이었다. 수동 실행을 하지 않고 기다린 뒤 18:19:07 KST에 3줄을 확인했다. `tail -n 5 /var/log/agent-app/monitor.log`에 자동 기록된 18:19:03 샘플이 나타났다. [cron 실행 전체 증적](evidence/09-cron-and-active-monitor.txt)

```text
[2026-12-08 18:18:04] PID:2660 CPU:1.5% MEM:9.2% DISK_USED:18%
[2026-12-08 18:18:26] PID:2660 CPU:42.4% MEM:17.3% DISK_USED:18%
[2026-12-08 18:19:03] PID:2660 CPU:38.7% MEM:23.9% DISK_USED:18%
```

## 5. 크기 회전과 보너스

**크기 회전.** 새 줄을 더해 10 MiB를 넘기기 전에 `monitor.log`를 `monitor.1.log`로 옮긴다. 현재 파일과 이전 파일 9개를 유지한다. 임시 환경에 10,485,760바이트 파일과 회전본 9개를 준비한 뒤 실행해 총 10개와 첫 회전본의 크기를 확인했다.

**통계 리포트.** `report.sh`는 활성 `monitor.log`의 CPU·MEM·DISK 평균, 최대, 최소, 극값 시각, 유효 샘플 수를 출력한다. 시작·종료를 모두 포함하며 잘못된 날짜는 종료 코드 2로 거부한다.

```bash
"$AGENT_HOME/bin/report.sh"
"$AGENT_HOME/bin/report.sh" '2026-12-08 18:18:00' '2026-12-08 18:19:59'
```

| 실측 3건 | 평균 | 최대 | 최소 |
| --- | ---: | ---: | ---: |
| CPU | 27.53% | 42.40% | 1.50% |
| MEM | 16.80% | 23.90% | 9.20% |
| DISK_USED | 18.00% | 18.00% | 18.00% |

**시간 기반 보존.** `retain-logs.sh`를 같은 계정의 03:17 KST cron에 등록했다. 7일 이상 수정하지 않은 `/var/log/agent-app/*.log`를 압축하고 무결성 확인 후 `/var/log/monitor/agent-app/archive/`에 보관한다. 아카이브 생성 후 30일이 지나면 `*.gz`를 삭제한다.

임시 경로에서 7일 압축, 6일 로그 유지, 30일 아카이브 삭제, 압축 내용 확인, 대상 0건, 권한 부족과 경로 없음 분기를 확인했다. 실습 VM에서 앱 미기동과 포트 불일치 시 `exit 1`을 확인했다. 디스크 80%와 81%를 임시 입력해 81%에서만 경고와 로그 추가를 확인했다. 로그 추가·회전과 보존은 같은 `flock` 배타 잠금을 쓰고 보고는 공유 잠금을 쓴다. [경계값 테스트](evidence/10-bonus-and-failure-tests.txt), [실제 리포트](evidence/11-live-report-and-retention.txt)
