# Agent App 리눅스 상태 점검 실습

Ubuntu 22.04 실습 VM에 원본 Agent 앱을 배포하고, Bash로 프로세스·포트·방화벽·자원 상태를 검사해 매분 기록했습니다. 운영·개발·QA 계정은 각자의 공개키로 **SSH 20022**에 접속했습니다. 앱과 cron은 일반 계정 `agent-admin`으로 실행했고, UFW 인바운드는 **TCP 20022와 15034**만 허용했습니다.

**실측 결과** — Boot Sequence 5단계 `[OK]`, `Agent READY`, `0.0.0.0:15034` 리슨을 확인했습니다. 최초 설정 후 cron이 40초 만에 로그를 **2줄 → 3줄**로 늘렸고, 12월 11일 리허설에서는 수동 실행 없이 **301줄 → 302줄**로 늘었습니다. 크기 회전, 기간별 통계, 7일 압축과 30일 아카이브 삭제도 검증했습니다. [단계별 명령과 실행 출력](#실제-실행-출력) · [리허설 전체 로그](docs/evidence/14-peer-demo-rehearsal.txt)

동료평가 문항은 항목 1의 검증 표와 항목 2~5의 답변에 순서대로 대응합니다. [사진의 19문항과 보너스 상세 답변](docs/peer-review-rubric.md)

| 환경 | 실제 구성 |
| --- | --- |
| 검증 일시 | 2026년 12월 8일 최초 구축, 12월 11일 리허설, Asia/Seoul (KST) |
| 서버 | Windows 호스트의 로컬 QEMU VM, Ubuntu 22.04.5 LTS x86_64 |
| 접속 범위 | Windows 호스트 포워딩은 `127.0.0.1`에 한정 |
| 실행 파일 | 과제 제공 `agent-app.zip`의 `agent-app-linux-x86`, 원본과 배포본 SHA-256 일치 |
| 검증 범위 | SSH·UFW·앱·cron은 실제 VM에서 확인. 장기 보존·디스크 경계값은 같은 VM의 임시 파일과 입력으로 검증. ARM64는 실행 미검증 |

## 평가 기준과 증거

평가표 **항목 1**의 여덟 가지 검증 순서입니다. [항목 1 시연 명령과 답변](docs/peer-review-rubric.md#항목-1-구현과-검증)

| 평가 항목 | 관측 결과 | 확인 자료 |
| --- | --- | --- |
| 1-1. SSH 변경과 root 원격 차단 | 일반 계정 20022 접속, `sshd -T`의 `port 20022`·`permitrootlogin no`, root 접속 거부 `exit 255` | [유효 설정](docs/evidence/02-firewall-and-listeners.txt) · [root 거부](docs/evidence/03-root-login-denied.txt) |
| 1-2. UFW 활성 및 허용 포트 | `Status: active`, 기본 인바운드 거부. IPv4·IPv6에서 SSH `20022/tcp`와 앱 `15034/tcp`를 허용 | [UFW 출력](docs/evidence/02-firewall-and-listeners.txt) |
| 1-3. 역할 계정과 그룹·ACL | admin·dev는 common·core, test는 common. QA가 만든 `0660` 파일을 dev가 수정하고 QA의 키·로그 접근은 거부됨 | [ACL](docs/evidence/05-admin-ownership-and-acl.txt) · [QA](docs/evidence/06-qa-access.txt) · [dev](docs/evidence/07-developer-access.txt) |
| 1-4. Boot Sequence 통과 | `agent-admin` UID 1001, 부팅 5단계 `[OK]`, `Agent READY`, 리스너 PID 2660 | [최종 부팅](docs/evidence/08-boot-and-inactive-warning.txt) |
| 1-5. 프로세스·포트 평가와 실패 코드 | PID와 리스너 소유자를 대조. 앱 미기동·포트 불일치는 `exit 1`, 정상 수치 행 추가 없음 | [미기동](docs/evidence/12-original-key-path-mismatch.txt) · [포트 실패](docs/evidence/10-bonus-and-failure-tests.txt) |
| 1-6. 지정 형식으로 누적 기록 | `/var/log/agent-app/monitor.log`에 시각·PID·CPU·MEM·DISK_USED를 `>>`로 누적. `0660 agent-admin:agent-core` | [누적 출력과 권한](docs/evidence/09-cron-and-active-monitor.txt) |
| 1-7. 매분 cron 자동 증가 | 18:18:27에 2줄, 18:19:07에 3줄. 수동 실행 없이 18:19:03에 신규 레코드 기록 | [crontab과 전후 로그](docs/evidence/09-cron-and-active-monitor.txt) |
| 1-8. 크기 회전 | 평가표의 10MB를 코드에서 10 MiB로 구현. 활성 로그 1개와 이전 로그 9개, 총 10개 유지 | [10,485,760바이트 회전 실험](docs/evidence/10-bonus-and-failure-tests.txt) |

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

같은 Ubuntu VM에서 **2026년 12월 11일 KST**에 시연 6단계를 다시 실행했습니다. 아래의 출력은 해당 리허설에서 발췌했고, PID와 사용률은 실행마다 달라질 수 있습니다. 최초 구축의 시각과 장애 해결 과정은 위 작업 히스토리에 있습니다. [12월 11일 리허설 전체 출력](docs/evidence/14-peer-demo-rehearsal.txt) · [12월 8일 최초 구축 증적](docs/evidence/README.md)

명령을 직접 재현할 때는 **로컬 Bash**와 **접속한 VM의 Bash**를 구분합니다. 로컬 Bash의 예시는 VM 포워딩 주소와 [SSH 준비 단계](#1-로컬에서-공개키와-설정-파일-전송)에서 만든 계정 키를 사용합니다. Windows에서는 Git Bash에서 로컬 명령을 실행할 수 있습니다. 새 VM에 배포하는 경우 [초기 구성](#새-실습-vm에서-재현)을 먼저 마칩니다.

```bash
# 로컬 Bash에서 한 번 설정
host=127.0.0.1
port=20022
key_dir="$HOME/.ssh/agent-lab"
```

### 1. SSH 20022와 root 차단, UFW 확인

**실행 명령** — 로컬 Bash에서 호스트 키를 확인한 서버에 접속합니다. `lab-operator`의 전용 검증 명령이 `sshd -t`, `sshd -T`, `ss -tulnp`, `ufw status verbose`, SSH·cron 서비스 상태를 조회합니다.

```bash
ssh -i "$key_dir/lab-operator" -o IdentitiesOnly=yes -p "$port" \
  "lab-operator@$host" 'id; sudo -n /usr/local/sbin/agent-lab-network-evidence'

# root 접속 차단을 확인하는 평가용 접속 시도
ssh -i "$key_dir/agent-admin" -o IdentitiesOnly=yes -o BatchMode=yes \
  -p "$port" "root@$host" true
printf 'SSH exit: %s\n' "$?"
```

**실제 출력**

```text
uid=1000(lab-operator) gid=1000(lab-operator) groups=1000(lab-operator)
port 20022
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
allowgroups lab-operator
allowgroups agent-common
tcp   LISTEN 0      128          0.0.0.0:20022      0.0.0.0:*    users:(("sshd",pid=347,fd=3))
tcp   LISTEN 0      128             [::]:20022         [::]:*    users:(("sshd",pid=347,fd=4))
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
20022/tcp                  ALLOW IN    Anywhere
15034/tcp                  ALLOW IN    Anywhere
20022/tcp (v6)             ALLOW IN    Anywhere (v6)
15034/tcp (v6)             ALLOW IN    Anywhere (v6)
root@127.0.0.1: Permission denied (publickey).
[OK] root 원격 접근 거부 (SSH exit 255)
```

유효 설정의 `permitrootlogin no`와 접속 거부를 함께 확인합니다. IPv4·IPv6 표는 같은 두 허용 포트에 대한 주소 체계별 규칙입니다. [전용 검증 명령 소스](agent-lab-network-evidence) · [최초 SSH·UFW 증적](docs/evidence/02-firewall-and-listeners.txt)

### 2. 역할별 SSH, ACL과 실제 공유 파일 검증

**실행 명령** — 로컬 Bash에서 계정별 공개키로 접속합니다. 첫 명령은 그룹과 ACL을 조회합니다. 두 번째와 세 번째 명령은 QA가 파일을 만들고 dev가 수정하는 과정입니다. 마지막 명령은 그 시연 파일을 정리합니다.

<details>
<summary>계정·ACL 조회와 QA·dev 재현 명령</summary>

```bash
ssh -i "$key_dir/agent-admin" -p "$port" "agent-admin@$host" 'bash -s' <<'ADMIN'
source /etc/agent-app.env
id agent-admin
id agent-dev
id agent-test
stat -c '%a %U:%G %n' "$AGENT_HOME/bin/monitor.sh"
getfacl -p /home/agent-admin "$AGENT_UPLOAD_DIR" "$AGENT_HOME/api_keys" "$AGENT_LOG_DIR"
ADMIN

probe=".peer-demo-$(date +%s)-$$"
ssh -i "$key_dir/agent-test" -p "$port" "agent-test@$host" "bash -s -- '$probe'" <<'QA'
set -e
source /etc/agent-app.env
file="$AGENT_UPLOAD_DIR/$1"
(set -o noclobber; printf 'Created by %s\n' "$(id -un)" > "$file")
stat -c '%a %U:%G %n' "$file"
for protected in "$AGENT_KEY_PATH" "$AGENT_LOG_DIR" "$AGENT_HOME/bin/monitor.sh"; do
  [[ ! -r $protected && ! -w $protected ]]
  printf '[OK] QA denied: %s\n' "$protected"
done
QA

ssh -i "$key_dir/agent-dev" -p "$port" "agent-dev@$host" "bash -s -- '$probe'" <<'DEV'
set -e
source /etc/agent-app.env
file="$AGENT_UPLOAD_DIR/$1"
[[ -f $file && ! -L $file && -w $file ]]
printf 'Updated by %s\n' "$(id -un)" >> "$file"
cat -- "$file"
DEV

ssh -i "$key_dir/agent-test" -p "$port" "agent-test@$host" "bash -s -- '$probe'" <<'CLEAN'
source /etc/agent-app.env
rm -f -- "$AGENT_UPLOAD_DIR/$1"
CLEAN
```

</details>

**실제 출력**

```text
uid=1001(agent-admin) gid=1003(agent-admin) groups=1003(agent-admin),1001(agent-common),1002(agent-core)
uid=1002(agent-dev) gid=1004(agent-dev) groups=1004(agent-dev),1001(agent-common),1002(agent-core)
uid=1003(agent-test) gid=1005(agent-test) groups=1005(agent-test),1001(agent-common)
750 agent-dev:agent-core /home/agent-admin/agent-app/bin/monitor.sh
[OK] QA denied: /home/agent-admin/agent-app/api_keys/t_secret.key
[OK] QA denied: /var/log/agent-app
[OK] QA denied: /home/agent-admin/agent-app/bin/monitor.sh
Created by agent-test
Updated by agent-dev
```

출력의 `getfacl`에는 홈의 `group:agent-common:--x`와 공유 폴더의 `group::rwx`·`other::---`가 나타났습니다. 시연용 공유 파일은 `660 agent-test:agent-common`으로 생성됐습니다. [ACL과 파일 권한 전체 출력](docs/evidence/14-peer-demo-rehearsal.txt) · [최초 권한 검사](docs/evidence/05-admin-ownership-and-acl.txt)

### 3. 일반 계정 앱 부팅과 현재 리스너

**실행 명령** — `agent-admin`으로 SSH 접속합니다. 기동 전이면 첫 번째 세션에서 `run-app.sh`를 실행하고, 두 번째 세션에서 리스너를 확인합니다. 이미 기동했다면 현재 리스너와 저장된 부팅 출력을 확인합니다.

```bash
# 로컬 Bash
ssh -i "$key_dir/agent-admin" -p "$port" "agent-admin@$host"

# VM의 첫 번째 agent-admin SSH 세션
source /etc/agent-app.env
id
test "$AGENT_HOME/api_keys/secret.key" -ef "$AGENT_KEY_PATH"
sha256sum "$AGENT_APP_BINARY"
"$AGENT_HOME/bin/run-app.sh"
```

```bash
# VM의 별도 agent-admin SSH 세션
source /etc/agent-app.env
ss -H -ltnp "sport = :$AGENT_PORT"

# Windows 시연 파일로 부팅한 VM에 부팅 기록이 남아 있는 경우
if test -r "$AGENT_LOG_DIR/boot-peer-demo.txt"; then
  sed -n '1,/Agent READY/p' "$AGENT_LOG_DIR/boot-peer-demo.txt"
fi
```

**실제 출력**

```text
[LIVE] Starting original app with run-app.sh
>>> Starting Agent Boot Sequence...
[1/5] Checking User Account               [OK]
   ... Running as service user 'agent-admin' (uid=1001)
[2/5] Verifying Environment Variables     [OK]
   ... All required Envs correct
[3/5] Checking Required Files             [OK]
   ... Verified 'secret.key' with correct key string.
[4/5] Checking Port Availability          [OK]
   ... Port 15034 is available.
[5/5] Verifying Log Permission            [OK]
   ... Log directory is writable: /var/log/agent-app
All Boot Checks Passed!
Agent READY
LISTEN 0      1      0.0.0.0:15034 0.0.0.0:* users:(("agent-app-linux",pid=1056,fd=4))
```

<details>
<summary>앱 환경 값, 키 파일 호환 및 원본 검증</summary>

```bash
AGENT_HOME=/home/agent-admin/agent-app
AGENT_PORT=15034
AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
AGENT_KEY_PATH=$AGENT_HOME/api_keys/t_secret.key
AGENT_LOG_DIR=/var/log/agent-app
```

테스트 문자열은 `t_secret.key`에 한 줄로 저장했습니다. 래퍼는 앱 프로세스에만 키 디렉터리 `$AGENT_HOME/api_keys`를 넘기고, 앱이 여는 `secret.key`는 `t_secret.key`를 가리킵니다. 배포한 x86_64 바이너리의 SHA-256은 `cdbae8c066e734916b7cd25dc9e651818acf63b2e6817125ede5e85a4de0ff5a`로 제공 원본과 일치했습니다. [키 경로 오류](docs/evidence/12-original-key-path-mismatch.txt) · [파일명 오류](docs/evidence/13-original-key-name-mismatch.txt) · [최초 부팅](docs/evidence/08-boot-and-inactive-warning.txt)

</details>

### 4. 수동 관제와 누적 로그

**실행 명령** — VM에 접속한 `agent-admin` 세션에서 한 번 실행합니다.

```bash
source /etc/agent-app.env
"$AGENT_HOME/bin/monitor.sh"
tail -n 3 "$AGENT_LOG_DIR/monitor.log"
stat -c '%a %U:%G %n' "$AGENT_LOG_DIR/monitor.log"
```

**실제 출력**

```text
====== SYSTEM MONITOR RESULT ======

[HEALTH CHECK]
Process agent-app-linux-x86 [OK] (candidate PIDs: 1054 1056)
TCP 15034 LISTEN [OK] (PID: 1056)
UFW [OK] (active)

[RESOURCE MONITORING]
CPU Usage : 22.8%
MEM Usage : 10.5%
DISK Used  : 22%
[WARNING] CPU threshold exceeded (22.8% > 20%)
[WARNING] MEM threshold exceeded (10.5% > 10%)

[INFO] Log appended: /var/log/agent-app/monitor.log
[2026-12-11 16:34:05] PID:1056 CPU:22.8% MEM:10.5% DISK_USED:22%
660 agent-admin:agent-core /var/log/agent-app/monitor.log
```

프로세스 후보 중 실제 리스너의 PID 1056을 기록했습니다. CPU와 메모리는 초과 경고가 있었고 측정 로그도 누적됐습니다. 최초 구축에서는 UFW 비활성 경고 뒤에도 수집을 계속하는 것을 확인했습니다. [12월 11일 수동 실행](docs/evidence/14-peer-demo-rehearsal.txt) · [최초 구축 UFW 비활성 경고](docs/evidence/08-boot-and-inactive-warning.txt)

### 5. cron에 의한 로그 자동 증가

**실행 명령** — VM의 `agent-admin` SSH 세션에서 등록 상태, 현재 시각, 줄 수, 마지막 레코드를 확인하고 기다립니다. 기다리는 동안 수동으로 `monitor.sh`를 실행하지 않습니다.

```bash
source /etc/agent-app.env
crontab -l
systemctl is-active cron.service
log="$AGENT_LOG_DIR/monitor.log"
before=$(tail -n 1 "$log")
printf 'Before  %s | lines: %s\n%s\n' "$(date '+%F %T %Z')" "$(wc -l < "$log")" "$before"
printf 'Waiting for the next cron run (up to 80 seconds)...\n'
after=$before
for ((attempt = 0; attempt < 20; attempt++)); do
  sleep 4
  after=$(tail -n 1 "$log")
  if [[ -n $after && $after != "$before" ]]; then
    break
  fi
done
printf 'After   %s | lines: %s\n%s\n' "$(date '+%F %T %Z')" "$(wc -l < "$log")" "$after"
[[ -n $after && $after != "$before" ]] && printf '[OK] New record arrived while waiting for cron.\n'
```

**실제 출력**

```text
# BEGIN agent-app tasks
* * * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/monitor.sh 2>&1 | /usr/bin/logger -t agent-app-monitor'
17 3 * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/retain-logs.sh 2>&1 | /usr/bin/logger -t agent-app-retention'
# END agent-app tasks
active
Before  2026-12-11 16:34:05 KST | lines: 301
[2026-12-11 16:34:05] PID:1056 CPU:22.8% MEM:10.5% DISK_USED:22%
Waiting for the next cron run (up to 80 seconds)...
After   2026-12-11 16:35:06 KST | lines: 302
[2026-12-11 16:35:03] PID:1056 CPU:37.7% MEM:23.6% DISK_USED:22%
[OK] New record arrived while waiting for cron.
```

`crontab -l`은 일정 등록을, `16:35:03` 신규 레코드는 실행 결과를 보여줍니다. 회전과 겹치면 총 줄 수가 줄어들 수 있어 마지막 레코드의 시각과 회전 파일도 확인합니다. 최초 설치 때도 18:18:27의 2줄이 18:19:07에 3줄로 늘었습니다. [12월 11일 자동 기록](docs/evidence/14-peer-demo-rehearsal.txt) · [12월 8일 최초 자동 기록](docs/evidence/09-cron-and-active-monitor.txt)

### 6. 실패 분기, 10 MiB 회전, 통계, 시간 보존

**실시간 통계 명령** — VM의 `agent-admin` SSH 세션에서 실행합니다. 기간 예시는 해당 날짜의 데이터가 활성 `monitor.log`에 있는 VM을 기준으로 합니다.

```bash
source /etc/agent-app.env
"$AGENT_HOME/bin/report.sh"
"$AGENT_HOME/bin/report.sh" '2026-12-11 16:34:00' '2026-12-11 16:35:59'
```

리허설의 활성 로그 전체 리포트 출력은 다음과 같습니다.

```text
====== STATISTICS REPORT ======
[CPU]
Average : 13.48%
Maximum : 100.00% at 2026-12-09 08:12:18
Minimum : 0.00% at 2026-12-08 19:19:03
[MEM]
Average : 24.95%
Maximum : 33.90% at 2026-12-09 08:18:04
Minimum : 9.20% at 2026-12-08 18:18:04
[DISK_USED]
Average : 18.84%
Maximum : 24.00% at 2026-12-09 08:22:04
Minimum : 18.00% at 2026-12-08 18:18:04
Samples: 302
```

**격리 시험 명령** — 실제 앱을 켜 둔 상태에서 실행합니다. 설치된 스크립트를 VM의 임시 디렉터리로 복사하고, 복사본의 로그·아카이브 경로와 검사용 포트만 변경합니다. 회전 크기, 디스크 사용률, 로그 날짜는 테스트 입력입니다.

<details>
<summary>리허설에서 실행한 Bash 전체 명령</summary>

아래 코드 전체를 `bash`의 표준 입력으로 전달하거나, 별도 파일에 저장한 뒤 `bash 파일명`으로 실행합니다. 종료 시 `mktemp`로 만든 시험 경로를 정리합니다.

```bash
#!/bin/bash
set -euo pipefail
source /etc/agent-app.env

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/log" "$scratch/archive"
for file in monitor.sh report.sh retain-logs.sh; do
    sed "/^source \/etc\/agent-app.env$/a AGENT_LOG_DIR=$scratch/log" \
        "$AGENT_HOME/bin/$file" > "$scratch/$file"
done
sed -i "s|^archive_dir=.*|archive_dir=$scratch/archive|" "$scratch/retain-logs.sh"

printf '[Wrong port with the original app process still running]\n'
sed "/^source \/etc\/agent-app.env$/a AGENT_PORT=15035" "$scratch/monitor.sh" > "$scratch/wrong-port.sh"
if bash "$scratch/wrong-port.sh"; then
    exit 1
else
    status=$?
    printf 'Monitor exit: %s\n' "$status"
    [[ $status == 1 ]]
fi
[[ ! -e $scratch/log/monitor.log ]]
printf '[OK] No healthy log line on port failure.\n'

printf '\n[10 MiB rotation and ten-file cap in a temporary directory]\n'
truncate -s 10485760 "$scratch/log/monitor.log"
for index in {1..9}; do
    printf 'rotation-probe-%s\n' "$index" > "$scratch/log/monitor.$index.log"
done
bash "$scratch/monitor.sh" >/dev/null
files=("$scratch"/log/monitor*.log)
[[ ${#files[@]} == 10 ]]
[[ $(stat -c %s "$scratch/log/monitor.1.log") == 10485760 ]]
grep -qxF rotation-probe-8 "$scratch/log/monitor.9.log"
grep -q DISK_USED "$scratch/log/monitor.log"
printf '[OK] %s log files, newest rotation %s bytes, active %s bytes.\n' \
    "${#files[@]}" "$(stat -c %s "$scratch/log/monitor.1.log")" "$(stat -c %s "$scratch/log/monitor.log")"

printf '\n[Strict disk threshold with a temporary df fixture]\n'
for value in 80 81; do
    printf '%s\n' "df() { printf '%s\\n' 'Filesystem Blocks Used Available Capacity Mounted' 'fixture 100 $value 0 $value% /'; }" > "$scratch/disk-fixture.sh"
    cat "$scratch/monitor.sh" >> "$scratch/disk-fixture.sh"
    result=$(bash "$scratch/disk-fixture.sh")
    grep -F "DISK Used  : $value%" <<< "$result"
    if (( value > 80 )); then
        grep -Fx "[WARNING] DISK_USED threshold exceeded ($value% > 80%)" <<< "$result"
    elif grep -q 'DISK_USED threshold exceeded' <<< "$result"; then
        exit 1
    fi
done
printf '[OK] At 80%% no disk warning, at 81%% the monitor warns and appends.\n'

printf '\n[Report interval and parse accuracy in a temporary directory]\n'
cat > "$scratch/log/monitor.log" <<'EOF'
[2026-02-25 10:00:00] PID:77 CPU:10.0% MEM:2.0% DISK_USED:40%
[2026-02-25 10:01:00] PID:77 CPU:30.0% MEM:4.0% DISK_USED:60%
[2026-02-25 10:02:00] PID:77 CPU:70.0% MEM:8.0% DISK_USED:90%
malformed record
EOF
report=$(bash "$scratch/report.sh" '2026-02-25 10:00:00' '2026-02-25 10:01:00')
printf '%s\n' "$report"
for expected in 'Average : 20.00%' 'Average : 3.00%' 'Average : 50.00%' 'Samples: 2'; do
    grep -qxF "$expected" <<< "$report"
done
if bash "$scratch/report.sh" '2026-02-30 10:00:00' '2026-03-01 10:00:00'; then
    exit 1
else
    [[ $? == 2 ]]
fi

printf '\n[7-day compression and 30-day deletion in a temporary directory]\n'
printf 'recent log\n' > "$scratch/log/recent.log"
touch -d '6 days ago' "$scratch/log/recent.log"
printf 'old log\n' > "$scratch/log/historical.log"
touch -d '7 days ago' "$scratch/log/historical.log"
printf 'expired archive\n' | gzip > "$scratch/archive/expired.gz"
touch -d '30 days ago' "$scratch/archive/expired.gz"
bash "$scratch/retain-logs.sh"
[[ ! -e $scratch/archive/expired.gz && -e $scratch/log/recent.log && ! -e $scratch/log/historical.log ]]
archives=("$scratch"/archive/historical.log.*.gz)
[[ ${#archives[@]} == 1 && $(gzip -cd -- "${archives[0]}") == 'old log' ]]
printf '[OK] Recent file kept, gzip content verified, expired archive removed.\n'
bash "$scratch/retain-logs.sh"
chmod 0500 "$scratch/archive"
if bash "$scratch/retain-logs.sh"; then
    exit 1
else
    [[ $? == 1 ]]
fi
chmod 0700 "$scratch/archive"
mv -- "$scratch/archive" "$scratch/archive-unavailable"
if bash "$scratch/retain-logs.sh"; then
    exit 1
else
    [[ $? == 1 ]]
fi
printf '[OK] No-target, permission-denied and missing-directory paths verified.\n'
```

</details>

**실제 격리 시험 출력**

```text
[Wrong port with the original app process still running]
Process agent-app-linux-x86 [OK] (candidate PIDs: 1054 1056)
[FAIL] No TCP 15035 listener owned by the app.
Monitor exit: 1
[OK] No healthy log line on port failure.

[10 MiB rotation and ten-file cap in a temporary directory]
[OK] 10 log files, newest rotation 10485760 bytes, active 65 bytes.

[Strict disk threshold with a temporary df fixture]
DISK Used  : 80%
DISK Used  : 81%
[WARNING] DISK_USED threshold exceeded (81% > 80%)
[OK] At 80% no disk warning, at 81% the monitor warns and appends.

[Report interval and parse accuracy in a temporary directory]
[WARNING] Skipped malformed records: 1
Samples: 2
[ERROR] Invalid timestamp: 2026-02-30 10:00:00

[7-day compression and 30-day deletion in a temporary directory]
[INFO] Compressed: 1, deleted: 1
[OK] Recent file kept, gzip content verified, expired archive removed.
[INFO] Compressed: 0, deleted: 0
[OK] No-target, permission-denied and missing-directory paths verified.
```

포트 불일치의 `[FAIL]`과 잘못된 날짜의 `[ERROR]`는 기대한 시험 출력입니다. 회전은 활성 파일 포함 총 10개를 검증했습니다. 시간 보존은 7일 된 시험 로그 압축, 6일 된 시험 로그 유지, 30일 된 시험 아카이브 삭제를 확인했습니다. [12월 11일 전체 출력](docs/evidence/14-peer-demo-rehearsal.txt) · [12월 8일 경계값 출력](docs/evidence/10-bonus-and-failure-tests.txt)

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

### 항목 2 구현 선택

| 문항 | 이 실습의 답변 |
| --- | --- |
| 2-1. 프로세스·포트 명령 | `ps -u "$EUID" -o pid=`로 계정을 좁히고 `/proc/$pid/exe -ef`로 실제 바이너리를 대조합니다. `ss -H -ltnp`에서 15034로 필터링해 리스너가 같은 앱 소유인지 확인합니다. |
| 2-2. CPU·MEM·DISK 추출과 포맷 | `/proc/stat` 1초 차이, `MemTotal`과 `MemAvailable`, `df -P /`의 `Use%`를 사용합니다. 키와 시각 형식을 고정해 각 줄을 비교하고 파싱할 수 있습니다. |
| 2-3. 개발자 소유와 admin 실행 | `0750 agent-dev:agent-core`라 개발자는 수정하고 admin은 그룹 권한으로 읽고 실행합니다. cron은 admin의 사용자 crontab으로 실행됩니다. |
| 2-4. 크기 회전 방식 | 스크립트가 기존 파일 크기와 새 레코드 길이를 검사합니다. 10 MiB를 넘기 전에 9번 정리, 8→1번 순차 이동, 현재 파일 이동과 새 줄 추가를 같은 배타 잠금에서 수행합니다. |

[항목 2 명령·계산식·권한 설명](docs/peer-review-rubric.md#항목-2-구현-선택과-동작-원리)

### 항목 3 보안과 운영 원리

| 문항 | 이 실습의 답변 |
| --- | --- |
| 3-1. SSH의 위협 모델 | 포트 변경은 기본 22번 자동 시도를 줄입니다. 공개키, root 원격 차단, 로그인 그룹과 제한 sudo가 접근 및 권한의 범위를 제어합니다. |
| 3-2. 키와 로그의 최소 권한 | QA에게는 업로드와 상위 경로 통과에 필요한 권한을 부여합니다. 키 노출과 운영 기록 변경 권한은 업무상 필요한 `agent-core`에 제한합니다. |
| 3-3. 경고와 실패 분리 | 미기동·리스너 없음은 `exit 1`입니다. UFW 비활성이나 자원 임계값 초과 시에도 값을 수집해 이상 전후의 기록을 보존합니다. |
| 3-4. `>`와 `>>` | `>`는 기존 내용을 비우고 씁니다. `>>`는 끝에 추가해 이전 샘플을 보존합니다. 회전·추가 동시 실행은 `flock`으로 조정합니다. |

[항목 3 위협 모델·접근권·리다이렉션 예시](docs/peer-review-rubric.md#항목-3-보안과-운영의-근거)

### 항목 4 운영 응용

| 문항 | 적용할 진단과 설계 |
| --- | --- |
| 4-1. Nginx로 변경 | `nginx.service`의 MainPID와 워커를 확인하고 실제 `listen` 주소·포트 및 HTTP 상태를 검사합니다. 관제·접근·오류 로그를 구분하고 피크 트래픽·응답시간·오류율을 기준으로 임계값을 정합니다. |
| 4-2. 프로세스는 실행 중인데 포트가 없을 때 | `ss`로 리스너의 존재·주소·소유 PID를 확인하고, 실행 설정과 오류 로그에서 바인딩·초기화·충돌을 점검합니다. 로컬 응답을 확인한 뒤 UFW·포워딩을 살핍니다. |
| 4-3. 로그 급증으로 디스크가 찰 때 | 단기는 `df -h`·`df -i`·`du`로 사용량을 파악하고 필요한 증거를 보존하며 닫힌 회전본을 정리합니다. 중기는 급증 원인을 고치고 로그별 회전·압축·보존·공간 경보를 적용합니다. |

Nginx 전환과 로그 폭증은 시나리오별 대응입니다. 현재 배포의 실제 실패 증거는 앱 프로세스를 유지한 상태에서 임시 검사 포트 15035를 사용해 `exit 1`을 확인한 기록입니다. [항목 4 상세 진단 순서](docs/peer-review-rubric.md#항목-4-응용과-장애-대응) · [포트 불일치 원본 출력](docs/evidence/10-bonus-and-failure-tests.txt)

### 항목 5 보너스

- **통계와 기간 필터** — 실제 샘플 3건에서 CPU 평균 27.53%, MEM 16.80%, DISK_USED 18.00%였습니다. 최대·최소와 발생 시각, 건수도 출력합니다. 양끝 포함과 잘못된 날짜 거부는 별도 구간 시험에서 확인했습니다. [실측 통계](docs/evidence/11-live-report-and-retention.txt)
- **시간 기반 보존** — 임시 로그에서 7일 압축·6일 유지·30일 아카이브 삭제를 확인했습니다. gzip 무결성과 원문 일치, 대상 없음, 권한 부족, 경로 없음도 확인했습니다. [시간·예외 경계 증적](docs/evidence/10-bonus-and-failure-tests.txt)

[항목 5 두 가지 보너스의 구현과 시연 명령](docs/peer-review-rubric.md#항목-5-보너스-검증)

## 소스와 추가 자료

| 파일 | 역할 |
| --- | --- |
| [monitor.sh](monitor.sh) | 프로세스·포트·UFW·자원 검사, 누적 기록과 크기 회전 |
| [run-app.sh](run-app.sh) · [agent-app.env](agent-app.env) | 원본 앱 실행, 공통 환경, 키 경로 호환 |
| [register-cron.sh](register-cron.sh) | `agent-admin` 사용자 crontab에 관리 블록 등록 |
| [report.sh](report.sh) · [retain-logs.sh](retain-logs.sh) | 현재 로그 통계, 7일 압축과 30일 아카이브 삭제 |
| [agent-lab-provision](agent-lab-provision) · [sshd-agent-lab.conf](sshd-agent-lab.conf) · [agent-lab.sudoers](agent-lab.sudoers) | 최초 SSH·계정·ACL 및 제한 sudo 구성 |

- [미션 수행 내역서](docs/mission-report.md) — 요구사항별 설정 명령과 결과
- [평가표 문항별 상세 답변](docs/peer-review-rubric.md) — 사진 속 19문항과 보너스, 구두 답변·확인 명령·실제 출력
- [동료평가 구두 답변 연습](docs/peer-review.md) — 19문항과 보너스를 짧게 답하고 실제 출력으로 증명하는 순서
- [검증 로그 전체 목록](docs/evidence/README.md) — 역할별 SSH 출력, 부팅·cron·경계값 원본 증거
