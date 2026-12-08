# Agent App 리눅스 상태 점검 실습

Ubuntu 22.04 실습 VM에 원본 Agent 앱을 배포하고, Bash로 프로세스·포트·방화벽·자원 상태를 검사해 매분 기록했습니다. 운영·개발·QA 계정은 각자의 공개키로 **SSH 20022**에 접속했습니다. 앱과 cron은 일반 계정 `agent-admin`으로 실행했고, UFW 인바운드는 **TCP 20022와 15034**만 허용했습니다.

**실측 결과** — Boot Sequence 5단계 `[OK]`, `Agent READY`, `0.0.0.0:15034` 리슨을 확인했습니다. 사용자 crontab을 등록하고 수동 실행 없이 **40초 만에 로그가 2줄에서 3줄로 증가**했습니다. 크기 회전, 기간별 통계, 7일 압축과 30일 아카이브 삭제도 검증했습니다.

| 환경 | 실제 구성 |
| --- | --- |
| 검증 일시 | 2026년 12월 8일, Asia/Seoul (KST) |
| 서버 | Windows 호스트의 로컬 QEMU VM, Ubuntu 22.04.5 LTS x86_64 |
| 접속 범위 | Windows 호스트 포워딩은 `127.0.0.1`에 한정 |
| 실행 파일 | 과제 제공 `agent-app.zip`의 `agent-app-linux-x86`, 원본과 배포본 SHA-256 일치 |
| 검증 범위 | SSH·UFW·앱·cron은 실제 VM에서 확인. 장기 보존·디스크 경계값은 같은 VM의 임시 파일과 입력으로 검증. ARM64는 실행 미검증 |

## 평가 기준과 증거

| 평가 항목 | 관측 결과 | 확인 자료 |
| --- | --- | --- |
| SSH 변경과 root 원격 차단 | 일반 계정 20022 접속, `sshd -T`의 `port 20022`·`permitrootlogin no`, root 접속 거부 `exit 255` | [유효 설정](docs/evidence/02-firewall-and-listeners.txt) · [root 거부](docs/evidence/03-root-login-denied.txt) |
| UFW 활성 및 허용 포트 | `Status: active`, 기본 인바운드 거부. IPv4·IPv6 TCP 20022·15034만 허용 | [UFW 출력](docs/evidence/02-firewall-and-listeners.txt) |
| 역할 계정과 그룹·ACL | admin·dev·test 및 common·core 확인. QA가 만든 `0660` 파일을 dev가 수정. QA 키·로그·스크립트 접근 차단 | [ACL](docs/evidence/05-admin-ownership-and-acl.txt) · [QA](docs/evidence/06-qa-access.txt) · [dev](docs/evidence/07-developer-access.txt) |
| 앱 실행 환경과 부팅 | `agent-admin` UID 1001, Boot 5단계 `[OK]`, `Agent READY`, 리스너 PID 2660 | [환경과 최초 실행](docs/evidence/12-original-key-path-mismatch.txt) · [최종 부팅](docs/evidence/08-boot-and-inactive-warning.txt) |
| 관제와 경고 | 미기동·포트 불일치 `exit 1`. UFW·CPU·MEM 경고 뒤 기록 지속. 디스크 81%에서 경고, 80%에서 정상 기록 | [수동 관제](docs/evidence/09-cron-and-active-monitor.txt) · [실패·경계값](docs/evidence/10-bonus-and-failure-tests.txt) |
| 누적 로그와 매분 cron | `0660 agent-admin:agent-core`. 18:18:27에 2줄, 18:19:07에 3줄. 18:19:03 기록은 cron 실행분 | [등록과 누적](docs/evidence/09-cron-and-active-monitor.txt) |
| 크기 회전 | 10 MiB 파일과 회전분 9개로 시작. 실행 후 활성 파일 포함 총 10개 유지 | [회전 실험](docs/evidence/10-bonus-and-failure-tests.txt) |
| 리포트와 시간 보존 | 실제 로그 3건 통계, 구간 양끝 포함, 7일 압축·6일 유지·30일 삭제, 경로 없음·권한 오류 검증 | [실측 통계](docs/evidence/11-live-report-and-retention.txt) · [보너스 테스트](docs/evidence/10-bonus-and-failure-tests.txt) |

## 작업 히스토리

시각은 실제 로그에 남은 KST입니다. 시스템 준비와 역할별 배치는 첫 앱 실행 전에 진행했습니다.

| 순서·시각 | 진행과 관측 | 반영한 조치와 다음 결과 |
| --- | --- | --- |
| 1. VM·SSH | cloud-init으로 운영 일반 계정 `lab-operator`의 공개키와 root 소유 도구를 배치했습니다. 최초 SSH 세션에서 설치했습니다. | `sshd -t`와 `sshd -T` 검사 후 reload했습니다. 새 세션에서 일반 계정이 20022로 접속했고 게스트 22번 리스너가 없어졌습니다. |
| 2. 계정·ACL | 역할별 SSH에서 dev가 관제 스크립트를 배치하고 QA가 업로드 파일을 만들었습니다. | dev가 같은 파일에 내용을 추가했고 QA는 키·로그·스크립트에 접근할 수 없음을 확인했습니다. |
| 3. 18:16:51 | `AGENT_KEY_PATH`에 명세의 파일 전체 경로를 넣고 처음 실행했습니다. 부팅 2단계에서 `Key Path Mismatch`가 나왔습니다. | 오류에 표시된 `api_keys` 디렉터리를 앱에 전달했습니다. |
| 4. 18:17:17 | 환경 검사 2단계는 통과했고, 파일 검사 3단계에서 `Missing File: secret.key`가 나왔습니다. | `secret.key → t_secret.key` 상대 링크로 같은 키를 읽게 했습니다. |
| 5. 18:18:01 | 래퍼로 디렉터리를 전달하고 원본 앱을 다시 실행했습니다. | 부팅 5단계 `[OK]`, `Agent READY`와 15034 리슨을 확인했습니다. 원본 바이너리 해시도 일치했습니다. |
| 6. 18:18:04 → 18:18:26 | UFW 활성화 전 수동 점검에서 비활성 경고 뒤 로그가 기록됐습니다. 운영 계정으로 UFW를 활성화하고 재검사했습니다. | UFW `[OK]`. CPU 42.4%·MEM 17.3% 경고가 출력됐고 추가 기록을 확인했습니다. |
| 7. 18:18:27 → 18:19:07 | `agent-admin`의 crontab을 등록하고 수동 호출 없이 대기했습니다. | `18:19:03` 샘플이 자동으로 추가돼 2줄 → 3줄이 됐습니다. |
| 8. 추가 검증 | 미기동·잘못된 포트, 10 MiB 회전, 기간 통계, 압축·삭제 경계를 검사했습니다. | 성공, 경고, 실패 조건을 각각 실행하고 출력과 종료 코드를 보관했습니다. |

[초기 구현 커밋 `4b02af7`](https://github.com/hollith7-web/agent-app-linux-lab/commit/4b02af78a88dcbf37f26108b38505a0330301954) · [저장소의 전체 변경 이력](https://github.com/hollith7-web/agent-app-linux-lab/commits/main/)

## 실행 구조와 권한

```mermaid
flowchart LR
    SSH["공개키 SSH · TCP 20022"] --> Operator["lab-operator"]
    SSH --> Dev["agent-dev"]
    SSH --> QA["agent-test"]
    SSH --> Admin["agent-admin"]
    Operator --> UFW["SSH 설정 · UFW · 계정과 ACL"]
    Dev --> Scripts["관제 스크립트 · 0750"]
    QA --> Upload["upload_files · agent-common"]
    Admin --> App["원본 Agent 앱 · TCP 15034"]
    Admin --> Cron["사용자 cron · 매분"]
    Cron --> Scripts
    App --> Health["프로세스 및 리스너 확인"]
    Scripts --> Health
    Health --> Log["monitor.log · agent-core"]
```

| 계정 | 보조 그룹 | 역할과 sudo |
| --- | --- | --- |
| `lab-operator` | 서비스 그룹 미가입 | 최초 설정, UFW 활성화, 네트워크 확인. 인수가 없는 root 소유 도구 세 개만 sudo 허용 |
| `agent-admin` | `agent-common`, `agent-core` | UID 1001로 앱·관제·cron 실행. 비대화형 sudo는 `/usr/sbin/ufw status`만 허용 |
| `agent-dev` | `agent-common`, `agent-core` | 관제 스크립트 소유 및 배치. 공유·키·로그 디렉터리 읽기·쓰기 |
| `agent-test` | `agent-common` | 공유 폴더 읽기·쓰기와 보호 경로 접근 차단 검증 |

| 경로 | 소유자와 그룹 | 모드·ACL |
| --- | --- | --- |
| `/home/agent-admin` | `agent-admin:agent-admin` | `agent-common:--x` ACL로 홈 목록을 열지 않고 공유 폴더 경로 통과 |
| `$AGENT_HOME` | `root:agent-common` | `0750` |
| `$AGENT_HOME/upload_files` | `root:agent-common` | `2770` 및 기본 ACL |
| `$AGENT_HOME/api_keys` | `root:agent-core` | `2770` 및 기본 ACL. `t_secret.key`는 `0660` |
| `$AGENT_HOME/bin` | `root:agent-core` | `0750`. `monitor.sh`의 소유와 모드는 `agent-dev:agent-core 0750` |
| `/var/log/agent-app` | `root:agent-core` | `2770` 및 기본 ACL. `monitor.log`는 `agent-admin:agent-core 0660` |
| `/var/log/monitor/agent-app/archive` | `root:agent-core` | `2770` 및 기본 ACL |

setgid가 새 파일의 그룹을 상속하고 기본 ACL이 새 파일의 접근 권한을 정합니다. `agent-admin`은 그룹 읽기·실행 권한으로 관제 스크립트를 실행합니다. 스크립트 내용을 바꿀 수 있는 `agent-dev`는 운영 코드를 작성하는 신뢰 역할입니다. [실제 ACL](docs/evidence/05-admin-ownership-and-acl.txt) · [sudoers](agent-lab.sudoers)

```text
750 agent-dev:agent-core /home/agent-admin/agent-app/bin/monitor.sh
-rw-rw---- agent-test:agent-common /home/agent-admin/agent-app/upload_files/.peer-check
[OK] QA denied: /home/agent-admin/agent-app/api_keys/t_secret.key
[OK] QA denied: /var/log/agent-app/monitor.log
[OK] QA denied: /home/agent-admin/agent-app/bin/monitor.sh
Developer updated this file
```

## 실제 실행 출력

### SSH와 UFW

```text
port 20022
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no

Status: active
Default: deny (incoming), allow (outgoing), disabled (routed)
20022/tcp       ALLOW IN    Anywhere
15034/tcp       ALLOW IN    Anywhere
20022/tcp (v6)  ALLOW IN    Anywhere (v6)
15034/tcp (v6)  ALLOW IN    Anywhere (v6)

root@127.0.0.1: Permission denied (publickey).
SSH exit: 255
```

### 원본 앱 Boot Sequence

```text
[1/5] Checking User Account               [OK]
   ... Running as service user 'agent-admin' (uid=1001)
[2/5] Verifying Environment Variables     [OK]
[3/5] Checking Required Files             [OK]
[4/5] Checking Port Availability          [OK]
[5/5] Verifying Log Permission            [OK]
All Boot Checks Passed!
Agent READY
LISTEN 0 1 0.0.0.0:15034 0.0.0.0:* users:(("agent-app-linux",pid=2660,fd=4))
```

공통 환경 파일 `/etc/agent-app.env`의 값은 다음과 같습니다.

```bash
AGENT_HOME=/home/agent-admin/agent-app
AGENT_PORT=15034
AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
AGENT_KEY_PATH=$AGENT_HOME/api_keys/t_secret.key
AGENT_LOG_DIR=/var/log/agent-app
```

미션의 테스트 문자열은 `t_secret.key` 한 줄에 저장했습니다. 실행 래퍼에서 앱의 환경에만 `AGENT_KEY_PATH=$AGENT_HOME/api_keys`를 넘기고, 앱이 여는 `secret.key`는 `t_secret.key`를 가리킵니다. 원본 x86_64 바이너리의 SHA-256은 `cdbae8c066e734916b7cd25dc9e651818acf63b2e6817125ede5e85a4de0ff5a`입니다. [경로 오류](docs/evidence/12-original-key-path-mismatch.txt) · [파일명 오류](docs/evidence/13-original-key-name-mismatch.txt) · [최종 부팅](docs/evidence/08-boot-and-inactive-warning.txt)

### 수동 관제와 cron 누적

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

```text
Before registration 2026-12-08 18:18:27 KST: 2 lines
After waiting 2026-12-08 18:19:07 KST: 3 lines
[OK] Cron appended 1 new line(s) without a manual run during the wait.
[2026-12-08 18:18:04] PID:2660 CPU:1.5% MEM:9.2% DISK_USED:18%
[2026-12-08 18:18:26] PID:2660 CPU:42.4% MEM:17.3% DISK_USED:18%
[2026-12-08 18:19:03] PID:2660 CPU:38.7% MEM:23.9% DISK_USED:18%
660 agent-admin:agent-core /var/log/agent-app/monitor.log
```

## 관제·통계·보존의 동작 기준

1. **프로세스와 포트.** `agent-admin`의 프로세스가 배포 바이너리와 같은 실행 파일을 쓰는지 검사하고, `ss -H -ltnp`에서 TCP 15034 리스너의 소유 PID를 대조합니다. 앱의 프로세스나 리스너를 찾지 못하면 `exit 1`로 종료하며 정상 측정 줄은 추가하지 않습니다.
2. **UFW와 자원.** UFW 비활성이나 상태 확인 실패 시 `[WARNING]`을 출력하고 수집은 계속됩니다. CPU는 `/proc/stat`의 1초 간격 전체·유휴 카운터 차이, MEM은 `100 × (MemTotal - MemAvailable) / MemTotal`, 디스크는 `df -P /`의 `Use%`입니다. 경고 기준은 **CPU > 20%, MEM > 10%, DISK_USED > 80%**입니다.
3. **누적과 크기 회전.** `[YYYY-MM-DD HH:MM:SS] PID:… CPU:…% MEM:…% DISK_USED:…%` 형식입니다. 새 줄을 더해 10 MiB를 넘기 전에 현재 파일을 `monitor.1.log`로 이동합니다. **활성 파일 1개와 회전본 9개**를 유지합니다. 임시 경로에서 총 10개 유지와 회전본 10,485,760바이트를 확인했습니다.
4. **통계와 시간 보존.** `report.sh`는 현재 `monitor.log`에서 CPU·MEM·DISK의 평균·최대·최소·극값 시각·샘플 수를 구합니다. 기간을 지정하면 양끝 시각을 포함합니다. `retain-logs.sh`는 7일 이상 수정되지 않은 `*.log`를 압축·검사하고 `/var/log/monitor/agent-app/archive/`에 게시한 후 원본을 제거합니다. 아카이브 생성 후 30일이 지난 `*.gz`를 삭제합니다.
5. **동시 실행.** 로그 추가·회전·보존은 같은 `flock` 배타 잠금을 쓰고, 리포트는 공유 잠금으로 읽습니다. 크기 회전 한도가 먼저 찬 경우 가장 오래된 회전본이 시간 압축 대상이 되기 전에 제거될 수 있습니다.

| 실제 샘플 3건 | 평균 | 최대 | 최소 |
| --- | ---: | ---: | ---: |
| CPU | 27.53% | 42.40% | 1.50% |
| MEM | 16.80% | 23.90% | 9.20% |
| DISK_USED | 18.00% | 18.00% | 18.00% |

디스크 80%에서는 해당 경고 없이 기록하고 81%에서는 경고 후 기록했습니다. 임시 보존 테스트는 7일 된 로그 압축, 6일 된 로그 유지, 30일 된 아카이브 삭제, 압축 내용 일치와 대상 없음 처리를 확인했습니다. 보존 경로 누락·권한 부족은 `exit 1`, 존재하지 않는 통계 날짜는 `exit 2`였습니다. [실제 통계](docs/evidence/11-live-report-and-retention.txt) · [경계값 및 실패 증적](docs/evidence/10-bonus-and-failure-tests.txt)

## 새 실습 VM에서 재현

준비물은 **새 Ubuntu 22.04 VM**, 초기 SSH·sudo가 가능한 기존 일반 계정, 과제 제공 `agent-app.zip`입니다. 아래 명령은 Bash 기준입니다. 검증 VM은 초기 `127.0.0.1:22022 → VM:22`, 전환 후 `127.0.0.1:20022 → VM:20022`, 앱 `127.0.0.1:15034 → VM:15034`를 사용했습니다. 다른 VM에서는 주소와 최초 접속 포트를 바꿉니다.

### 1. 로컬에서 공개키와 설정 파일 전송

```bash
git clone https://github.com/hollith7-web/agent-app-linux-lab.git
cd agent-app-linux-lab

key_dir="$HOME/.ssh/agent-lab"
install -d -m 0700 "$key_dir"
for role in lab-operator agent-admin agent-dev agent-test; do
  if [ ! -f "$key_dir/$role.pub" ]; then
    ssh-keygen -t ed25519 -f "$key_dir/$role" -C "agent-lab-$role"
  fi
done

host=127.0.0.1
initial_port=22022
initial_user=ubuntu
ssh -p "$initial_port" "$initial_user@$host" 'mkdir -p ~/agent-lab-bootstrap'
scp -P "$initial_port" \
  agent-app.env sshd-agent-lab.conf agent-lab.sudoers \
  agent-lab-provision agent-lab-enable-firewall agent-lab-network-evidence \
  "$key_dir"/*.pub "$initial_user@$host:agent-lab-bootstrap/"
ssh -p "$initial_port" "$initial_user@$host"
```

### 2. 기존 일반 계정의 SSH에서 초기 권한 설정

검증 VM에서는 이 초기 배치를 cloud-init으로 준비했습니다. 기존 일반 계정이 있는 새 VM에서는 그 계정의 SSH 세션에서 같은 파일을 설치할 수 있습니다.

```bash
cd ~/agent-lab-bootstrap
getent group lab-operator >/dev/null || sudo groupadd lab-operator
id lab-operator >/dev/null 2>&1 || sudo useradd -m -g lab-operator -s /bin/bash lab-operator
sudo install -d -o lab-operator -g lab-operator -m 0700 /home/lab-operator/.ssh
sudo install -o lab-operator -g lab-operator -m 0600 \
  lab-operator.pub /home/lab-operator/.ssh/authorized_keys

sudo install -d -o root -g root -m 0755 /opt/agent-lab-source
sudo install -o root -g root -m 0644 \
  agent-app.env sshd-agent-lab.conf agent-admin.pub agent-dev.pub agent-test.pub \
  /opt/agent-lab-source/
sudo install -o root -g root -m 0700 \
  agent-lab-provision agent-lab-enable-firewall agent-lab-network-evidence \
  /usr/local/sbin/
sudo visudo -cf agent-lab.sudoers
sudo install -o root -g root -m 0440 agent-lab.sudoers /etc/sudoers.d/60-agent-lab
```

기존 SSH 세션을 유지하면서 별도 터미널에서 `lab-operator`로 초기 포트에 접속해 설정합니다. [설정 도구](agent-lab-provision)는 패키지, 역할과 ACL을 준비하고 `sshd -t`·`sshd -T` 확인 후 SSH 서비스를 reload합니다. 20022 접속이 성공한 뒤 새 SSH 세션에서 UFW를 활성화합니다.

```bash
# 로컬 터미널
ssh -i "$HOME/.ssh/agent-lab/lab-operator" -p 22022 lab-operator@127.0.0.1 \
  'sudo -n /usr/local/sbin/agent-lab-provision'
ssh -i "$HOME/.ssh/agent-lab/lab-operator" -p 20022 lab-operator@127.0.0.1

# 20022로 접속한 lab-operator 세션
sudo -n /usr/local/sbin/agent-lab-enable-firewall
sudo -n /usr/local/sbin/agent-lab-network-evidence
```

### 3. 개발자 계정으로 스크립트 배치

```bash
# 로컬 저장소
ssh -i "$HOME/.ssh/agent-lab/agent-dev" -p 20022 agent-dev@127.0.0.1 \
  'mkdir -p ~/agent-lab-stage'
scp -i "$HOME/.ssh/agent-lab/agent-dev" -P 20022 \
  run-app.sh monitor.sh report.sh retain-logs.sh agent-dev@127.0.0.1:agent-lab-stage/
ssh -i "$HOME/.ssh/agent-lab/agent-dev" -p 20022 agent-dev@127.0.0.1
```

```bash
# agent-dev SSH 세션
cd ~/agent-lab-stage
for file in run-app.sh monitor.sh report.sh retain-logs.sh; do
  bash -n "$file" || exit 1
  cat "$file" > "/home/agent-admin/agent-app/bin/$file" || exit 1
done
stat -c '%a %U:%G %n' /home/agent-admin/agent-app/bin/monitor.sh
```

### 4. 앱 실행 및 자동 기록 확인

제공 ZIP에서 VM 아키텍처에 맞는 원본을 꺼냅니다. 다음 예시는 x86_64이며 `/path/to/agent-app-linux-x86`을 추출한 위치로 바꿉니다.

```bash
# 로컬 저장소
scp -i "$HOME/.ssh/agent-lab/agent-admin" -P 20022 \
  /path/to/agent-app-linux-x86 register-cron.sh agent-admin@127.0.0.1:
ssh -i "$HOME/.ssh/agent-lab/agent-admin" -p 20022 agent-admin@127.0.0.1
```

```bash
# 첫 번째 agent-admin SSH 세션에서 앱을 실행한 채로 둡니다.
source /etc/agent-app.env
install -m 0750 "$HOME/${AGENT_APP_BINARY##*/}" "$AGENT_APP_BINARY"
test "$AGENT_HOME/api_keys/secret.key" -ef "$AGENT_KEY_PATH"
"$AGENT_HOME/bin/run-app.sh"
```

```bash
# 두 번째 agent-admin SSH 세션
source /etc/agent-app.env
id agent-admin
id agent-dev
id agent-test
getfacl -p /home/agent-admin "$AGENT_UPLOAD_DIR" "$AGENT_HOME/api_keys" "$AGENT_LOG_DIR"
stat -c '%a %U:%G %n' "$AGENT_HOME/bin/monitor.sh"
ss -H -ltnp "sport = :$AGENT_PORT"

"$AGENT_HOME/bin/monitor.sh"
bash "$HOME/register-cron.sh"
crontab -l
systemctl is-active cron.service
wc -l "$AGENT_LOG_DIR/monitor.log"
# 1~2분 동안 수동 실행을 하지 않고 기다린 뒤 다시 확인합니다.
wc -l "$AGENT_LOG_DIR/monitor.log"
tail -n 5 "$AGENT_LOG_DIR/monitor.log"
"$AGENT_HOME/bin/report.sh"
"$AGENT_HOME/bin/retain-logs.sh"
```

기간을 확인하려면 `report.sh 'YYYY-MM-DD HH:MM:SS' 'YYYY-MM-DD HH:MM:SS'`에 해당 VM에서 수집한 구간의 시작과 끝을 넘깁니다.

관제는 매분, 보존은 VM 시간대 기준 매일 03:17에 실행합니다. 각 작업의 콘솔 출력은 `logger`로 시스템 로그에 기록합니다. 앱을 종료하는 시연은 첫 번째 SSH 세션에서 Ctrl+C를 사용합니다.

```cron
* * * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/monitor.sh 2>&1 | /usr/bin/logger -t agent-app-monitor'
17 3 * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/retain-logs.sh 2>&1 | /usr/bin/logger -t agent-app-retention'
```

## 동료평가에서 설명할 핵심

| 질문 | 이 실습에서의 답변 |
| --- | --- |
| 포트를 20022로 바꾼 이유는 무엇인가요? | 기본 22번을 대상으로 하는 자동 접속 시도를 줄입니다. 인증은 공개키 요구와 root 원격 차단으로 제어하고, UFW는 인바운드 도달 경로를 제한합니다. |
| QA는 왜 파일을 올릴 수 있고 키는 못 읽나요? | QA가 속한 `agent-common`에는 홈 통과와 업로드 폴더 접근을 허용했습니다. 키·로그 경로는 별도 그룹 `agent-core`가 접근할 수 있습니다. QA가 쓴 파일을 dev가 수정하고, QA에서 키 접근이 거부되는 것을 확인했습니다. |
| 왜 프로세스와 포트를 같이 보나요? | 프로세스가 있어도 바인딩에 실패할 수 있고, 다른 프로세스가 같은 포트를 열 수도 있습니다. 이번 모니터는 앱 바이너리의 PID와 소켓 소유 PID를 비교합니다. |
| 파일 전체 경로와 앱에 전달한 값이 왜 다른가요? | 과제는 `t_secret.key` 전체 경로를 지정하지만 바이너리는 디렉터리와 그 안의 `secret.key`를 요구합니다. 래퍼와 링크를 사용해 한 키 파일을 두 요구에 맞췄습니다. |
| crontab에 올린 것과 실제 실행의 차이는 어떻게 증명했나요? | `crontab -l`은 예약을 보여 줍니다. 서비스 활성 여부와 등록 전후 로그 줄 수를 확인해 40초 동안 수동 호출 없이 2줄 → 3줄이 된 것을 기록했습니다. |
| 다음 분에 로그가 늘지 않으면 어디를 보나요? | 앱·포트와 관제 수동 출력에서 실패 위치를 확인합니다. cron 서비스·사용자 crontab·로그 쓰기 권한을 확인하고, 시스템 저널 조회 권한이 있는 계정은 `journalctl -t agent-app-monitor`로 예약 작업 출력을 확인할 수 있습니다. |

## 소스와 추가 자료

| 파일 | 역할 |
| --- | --- |
| [monitor.sh](monitor.sh) | 프로세스·포트·UFW·자원 검사, 누적 기록과 크기 회전 |
| [run-app.sh](run-app.sh) · [agent-app.env](agent-app.env) | 원본 앱 실행, 공통 환경, 키 경로 호환 |
| [register-cron.sh](register-cron.sh) | `agent-admin` 사용자 crontab에 관리 블록 등록 |
| [report.sh](report.sh) · [retain-logs.sh](retain-logs.sh) | 현재 로그 통계, 7일 압축과 30일 아카이브 삭제 |
| [agent-lab-provision](agent-lab-provision) · [sshd-agent-lab.conf](sshd-agent-lab.conf) · [agent-lab.sudoers](agent-lab.sudoers) | 최초 SSH·계정·ACL 및 제한 sudo 구성 |

- [미션 수행 내역서](docs/mission-report.md) — 요구사항별 설정 명령과 결과
- [동료평가 개념 설명과 예시 문답 11개](docs/peer-review.md) — 상세 개념과 예상 질문
- [검증 로그 전체 목록](docs/evidence/README.md) — 역할별 SSH 출력, 부팅·cron·경계값 원본 증거
