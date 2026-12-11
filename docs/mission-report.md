# 리눅스 상태 점검 미션 수행 내역서

2026년 12월 8일 KST에 로컬 Ubuntu 22.04.5 LTS x86_64 VM을 구성하고, 역할별 일반 계정으로 SSH에 접속해 원본 Agent 앱과 Bash 관제 스크립트를 배포했다. 12월 11일 같은 VM에서 평가 순서대로 6단계를 다시 시연했다. 두 실행에서 앱의 Boot Sequence 5단계, TCP 15034 리스너, cron의 자동 누적을 확인했다. 보너스인 통계 리포트와 시간 기반 보존도 검증했다.

**평가에 필요한 결과를 본문에 싣는다.** 각 단계의 실행 계정, 명령, 실제 출력, 그 출력으로 확인한 조건을 연결했다. 최초 설치에서는 cron 로그가 **2줄 → 3줄**, 리허설에서는 **301줄 → 302줄**로 늘었다. [최초 자동 실행](evidence/09-cron-and-active-monitor.txt) · [6단계 리허설 원본](evidence/14-peer-demo-rehearsal.txt)

## 검증 환경과 범위

| 항목 | 실제 범위 |
| --- | --- |
| 게스트 | Ubuntu 22.04.5 LTS x86_64, QEMU VM, Asia/Seoul (KST) |
| 호스트 접속 | Windows의 `127.0.0.1`만 포워딩. 초기 SSH는 호스트 `22022 → 게스트 22`, 변경 후 `20022 → 20022`, 앱은 `15034 → 15034` |
| 로그인 | 계정별 공개키로 인증. 초기 시스템 구성은 일반 운영 계정 `lab-operator`에서 허용된 관리 명령 사용 |
| 제공 앱 | 제공 ZIP의 x86_64 바이너리를 그대로 배포하고 SHA-256 일치 확인. ARM64 바이너리는 실행 검증 범위 밖 |
| 실제 VM에서 검증 | SSH 유효 설정과 접속, UFW, 계정·ACL, 앱 부팅, PID·리스너, 자원 수집, 사용자 cron, 실제 로그 리포트 |
| 임시 입력으로 검증 | 검사 포트 15035, 10 MiB 크기 회전, 디스크 80%·81%, 구간 리포트의 양끝, 7일 압축과 30일 아카이브 삭제, 예외 분기 |

호스트 포워딩 범위와 게스트 리슨 주소는 각각 기록했다. `0.0.0.0:15034`는 게스트의 IPv4 인터페이스 전체에서 리슨한다는 뜻이다. 이번 검증의 호스트 측 접속 범위는 루프백이었다. [리스너와 방화벽 원본 출력](evidence/02-firewall-and-listeners.txt)

## 필수 증거 체크리스트

| 항목 | 실제 관측 | 증적 |
| --- | --- | --- |
| SSH 20022 및 root 원격 차단 | 일반 계정 접속 성공, TCP 20022 리슨, `permitrootlogin no`, root 접속 종료 코드 255 | [SSH 유효 설정](evidence/02-firewall-and-listeners.txt), [root 접속 거부](evidence/03-root-login-denied.txt) |
| UFW 활성 및 인바운드 제한 | IPv4·IPv6에서 TCP 20022·15034만 허용, 기본 인바운드 거부 | [UFW 출력](evidence/02-firewall-and-listeners.txt) |
| 역할 계정과 협업 그룹 | `agent-admin`·`agent-dev`·`agent-test`, `agent-common`·`agent-core` 확인 | [id와 소유권](evidence/05-admin-ownership-and-acl.txt) |
| 디렉터리·ACL | QA 업로드 성공, dev가 같은 파일 수정, QA의 키·로그·스크립트 접근 차단 | [QA](evidence/06-qa-access.txt), [dev](evidence/07-developer-access.txt) |
| 앱 일반 계정 실행 | UID 1001, 5단계 `[OK]`, `Agent READY`, `0.0.0.0:15034` | [원본 앱 부팅](evidence/08-boot-and-inactive-warning.txt) |
| 모니터 콘솔과 종료 상태 | 프로세스·포트·UFW·CPU·MEM·루트 디스크 검사. CPU·MEM 경고와 로그 추가 동시 확인. 미기동·포트 불일치 `exit 1` | [정상 수동 관제](evidence/09-cron-and-active-monitor.txt) · [미기동](evidence/12-original-key-path-mismatch.txt) · [포트 불일치](evidence/10-bonus-and-failure-tests.txt) |
| 누적 로그 | `/var/log/agent-app/monitor.log`에 지정 형식으로 누적, `0660 agent-admin:agent-core` | [최근 로그](evidence/11-live-report-and-retention.txt) |
| 매분 cron 자동 실행 | 12월 8일 18:18:27에 2줄, 18:19:07에 3줄. 12월 11일 16:34:05에 301줄, 16:35:06에 302줄 | [최초 검증](evidence/09-cron-and-active-monitor.txt) · [리허설](evidence/14-peer-demo-rehearsal.txt) |
| 회전 및 보너스 | 10 MiB·10개, 구간별 통계, 7일 압축 및 30일 아카이브 삭제 | [실패 조건·보너스 테스트](evidence/10-bonus-and-failure-tests.txt) |

## 작업 타임라인

| KST | 수행 및 관측 |
| --- | --- |
| 12월 8일 앱 기동 전 | SSH 20022로 변경해 일반 사용자 재접속 확인. 역할별 계정, 그룹, ACL과 승인된 sudo 범위를 구성 |
| 12월 8일 18:16:51 | 원본 앱 첫 부팅에서 `Key Path Mismatch` 발생. 바이너리가 키 디렉터리를 기대한다는 것을 확인 |
| 12월 8일 18:17:17 | 디렉터리를 넘긴 재시도에서 `Missing File: secret.key`가 발생해 요구 파일명 확인 |
| 12월 8일 18:18:01 | 래퍼와 상대 심볼릭 링크 적용 후 부팅 5단계 `[OK]`, `Agent READY`와 PID 2660의 15034 리슨 확인 |
| 12월 8일 18:18:04 이후 | UFW 비활성일 때 경고 후 로그를 남기는 동작 확인. 이후 UFW 활성화, CPU·MEM 경고와 정상 형식의 수치 행 기록 확인 |
| 12월 8일 18:18:27 → 18:19:07 | `agent-admin`의 매분 cron 등록 후 수동 호출 없이 2줄 → 3줄. 신규 레코드 시각은 18:19:03 |
| 12월 11일 16:34:05 → 16:35:06 | 리허설에서 PID 1056 리슨과 수동 관제 확인 후 301줄 → 302줄. 신규 레코드 시각은 16:35:03 |

[첫 번째 부팅 오류](evidence/12-original-key-path-mismatch.txt) · [두 번째 부팅 오류](evidence/13-original-key-name-mismatch.txt) · [최종 부팅](evidence/08-boot-and-inactive-warning.txt) · [리허설 전체](evidence/14-peer-demo-rehearsal.txt)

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

### 계정과 권한 위임

과제는 필요한 경우에만 sudo를 사용하고 가능한 한 일반 계정으로 진행하도록 요구한다. Windows에서 일반 계정 `lab-operator`로 SSH를 열었다. 관리 명령은 root 소유의 고정 도구 세 개로 한정했다. 앱 실행·로그 수집·회전·cron은 `agent-admin` UID 1001로 수행하며, 스크립트 안의 방화벽 상태 조회에만 `sudo -n /usr/sbin/ufw status`를 사용한다.

```sudoers
lab-operator ALL=(root) NOPASSWD: /usr/local/sbin/agent-lab-provision "", /usr/local/sbin/agent-lab-enable-firewall "", /usr/local/sbin/agent-lab-network-evidence ""
agent-admin ALL=(root) NOPASSWD: /usr/sbin/ufw status
```

`""`는 앞의 관리 도구를 인수 없이 실행하는 형식을 지정한다. `-n`은 비대화형 옵션으로, 인증에 비밀번호 입력이 필요하면 명령이 실패한다. 일반 관제 계정의 임의 sudo가 거부되는 것과 지정 UFW 조회만 허용되는 것을 확인했다. [sudoers 소스](../agent-lab.sudoers) · [실제 권한 출력](evidence/12-original-key-path-mismatch.txt)

### 설정 명령과 판정 증거

초기 패키지는 운영 권한으로 아래처럼 설치했다. 파일 배치와 계정 구성 후 `cron.service`를 활성화했다. SSH 변경 때는 기존 세션을 유지하고, 새 포트로 별도 접속을 확인한 후 UFW를 켰다. [설치 전체 기록](evidence/01-setup-ssh.txt) · [프로비저닝 소스](../agent-lab-provision)

```bash
apt-get update
apt-get install -y --no-install-recommends acl cron ufw openssh-server procps iproute2
timedatectl set-timezone Asia/Seoul
systemctl enable --now cron.service
sshd -t
sshd -T
systemctl reload ssh.service
```

`lab-operator`로 `sudo -n /usr/local/sbin/agent-lab-network-evidence`를 호출하면 내부에서 다음 확인 명령이 실행된다. 이 표의 출력 형식과 값을 비교하면 설정과 실행 상태를 각각 판정할 수 있다. [검증 도구](../agent-lab-network-evidence) · [네트워크 원본 출력](evidence/02-firewall-and-listeners.txt)

| 실행 명령 | 실제 결과 | 판정 |
| --- | --- | --- |
| `sshd -t` | 이후 검증 단계가 정상 수행됨 | SSH 설정과 호스트 키 검사 통과 |
| `sshd -T` | `port 20022`, `permitrootlogin no`, `pubkeyauthentication yes`, `passwordauthentication no` | 20022 설정, root 원격 차단, 공개키 인증 적용 |
| `ss -tulnp` | `sshd`가 `0.0.0.0:20022`, `[::]:20022`에서 리슨. 앱은 `0.0.0.0:15034`에서 리슨 | 게스트에서 두 서비스가 필요한 포트를 실제 열었음 |
| `ufw status verbose` | `Status: active`, `Default: deny (incoming)`, TCP 20022·15034의 IPv4·IPv6 허용 | 사용자 인바운드 허용 포트 2개와 기본 거부 확인 |
| 로컬 `ssh -p 20022 root@127.0.0.1` 접속 시도 | `Permission denied (publickey).`, `SSH exit: 255` | root 원격 접속 거부. 정책값도 `sshd -T`에서 별도로 확인 |

```text
port 20022
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
allowgroups lab-operator
allowgroups agent-common
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
20022/tcp                  ALLOW IN    Anywhere
15034/tcp                  ALLOW IN    Anywhere
20022/tcp (v6)             ALLOW IN    Anywhere (v6)
15034/tcp (v6)             ALLOW IN    Anywhere (v6)
```

IPv4·IPv6의 네 줄은 주소 체계별로 표시된 두 TCP 포트 규칙이다. 원본 로그에서 root 접속 종료 코드를 확인할 수 있다. [root 접속 거부](evidence/03-root-login-denied.txt)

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

### UID, 파일 소유권과 홈 통과 권한

```text
uid=1001(agent-admin) gid=1003(agent-admin) groups=1003(agent-admin),1001(agent-common),1002(agent-core)
uid=1002(agent-dev) gid=1004(agent-dev) groups=1004(agent-dev),1001(agent-common),1002(agent-core)
uid=1003(agent-test) gid=1005(agent-test) groups=1005(agent-test),1001(agent-common)
750 -rwxr-x--- agent-dev:agent-core /home/agent-admin/agent-app/bin/monitor.sh
```

`0750`은 파일 소유자 `agent-dev`의 읽기·쓰기·실행, 그룹 `agent-core`의 읽기·실행, 기타 사용자의 접근 차단을 뜻한다. 파일을 소유하는 개발 계정과 실행하는 `agent-admin`을 구분했다. 개발자는 기존 파일에 스크립트 내용을 배치하고, admin은 그룹 권한으로 수동 실행하거나 자신의 crontab에서 실행한다. [개발자 설치 기록](evidence/04-developer-install.txt) · [실제 소유권과 ACL](evidence/05-admin-ownership-and-acl.txt)

`getfacl -p /home/agent-admin`의 결과는 다음과 같다.

```text
# file: /home/agent-admin
# owner: agent-admin
# group: agent-admin
user::rwx
group::---
group:agent-common:--x
mask::--x
other::---
```

디렉터리의 `x`는 하위 항목 이름을 아는 사용자의 경로 통과 권한이다. QA는 홈 목록을 읽을 권한 없이 공유 폴더까지 이동할 수 있다. 공유 폴더에서 신규 파일에 적용되는 그룹과 기본 ACL은 다음과 같이 확인했다. [ACL 원본](evidence/05-admin-ownership-and-acl.txt)

```text
# file: /home/agent-admin/agent-app/upload_files
# owner: root
# group: agent-common
# flags: -s-
user::rwx
group::rwx
other::---
default:user::rwx
default:group::rwx
default:mask::rwx
default:other::---
```

### 접근 권한을 실제로 사용한 시험

| 실행 계정 | 확인에 사용한 명령 | 관측과 판정 |
| --- | --- | --- |
| `agent-test` | 공유 폴더에 `printf … > "$probe"`, `stat -c '%a %U:%G %n' "$probe"` | 파일 생성 성공, `660 agent-test:agent-common` |
| `agent-test` | 키·로그·스크립트의 `test ! -r "$path"`와 `test ! -w "$path"` | 묻는 조건이 ‘권한 없음’이므로 테스트 코드 0은 읽기·쓰기 차단 확인을 뜻함 |
| `agent-dev` | QA 파일에 `printf … >> "$probe"` 뒤 `cat "$probe"` | `Created by agent-test`와 `Updated by agent-dev`를 함께 확인. 기존 줄과 추가 줄이 모두 존재 |

```text
[OK] QA denied: /home/agent-admin/agent-app/api_keys/t_secret.key
[OK] QA denied: /var/log/agent-app
[OK] QA denied: /home/agent-admin/agent-app/bin/monitor.sh
Created by agent-test
Updated by agent-dev
```

[QA 세션 원본](evidence/06-qa-access.txt) · [개발자 세션 원본](evidence/07-developer-access.txt) · [12월 11일 재검증](evidence/14-peer-demo-rehearsal.txt)

## 3. 원본 앱과 실행 환경

```bash
AGENT_HOME=/home/agent-admin/agent-app
AGENT_PORT=15034
AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
AGENT_KEY_PATH=$AGENT_HOME/api_keys/t_secret.key
AGENT_LOG_DIR=/var/log/agent-app
```

실습 x86_64의 `AGENT_APP_BINARY`는 `/home/agent-admin/agent-app/app/agent-app-linux-x86`다. 실행 래퍼는 환경을 읽고 실행 계정과 키 파일을 확인한 뒤, 필요한 변수를 앱 프로세스에 전달한다. [환경 파일](../agent-app.env) · [실행 래퍼](../run-app.sh)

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

### 부팅 오류와 조치의 근거

| 시도 | 실제 오류·결과 | 조치 |
| --- | --- | --- |
| 첫 실행 | 2단계 `[FAIL]`, `Key Path Mismatch. Expected: /home/agent-admin/agent-app/api_keys` | 설정에는 명세의 키 파일 경로를 유지하고 실행 래퍼에서 앱에만 디렉터리를 전달 |
| 두 번째 실행 | 2단계 `[OK]`, 3단계 `[FAIL]`, `Missing File: secret.key` | `secret.key` 상대 심볼릭 링크를 `t_secret.key`에 연결 |
| 세 번째 실행 | 부트 5단계 모두 `[OK]`, `All Boot Checks Passed!`, `Agent READY` | `ss -H -ltnp 'sport = :15034'`에서 게스트의 IPv4 리스너와 앱 PID 확인 |

키 파일은 한 벌이다. `test … -ef …`로 두 경로가 같은 파일을 가리키는지 확인했고, 라이브 15034 검사는 부팅 로그와 별도로 실행했다. 최초 리스너 PID는 2660, 12월 11일 리허설 PID는 1056이었다. [키 경로 오류](evidence/12-original-key-path-mismatch.txt) · [키 파일명 오류](evidence/13-original-key-name-mismatch.txt) · [리허설 부팅·리스너](evidence/14-peer-demo-rehearsal.txt)

## 4. 수동 관제, 누적 로그, cron

[monitor.sh](../monitor.sh)는 동일 바이너리를 실행하는 `agent-admin`의 PID를 찾아 TCP 15034 리스너 소유 PID와 대조한다. 프로세스나 포트가 비정상이면 `exit 1`로 중단하며 건강 로그는 남지 않는다. UFW 비활성과 자원 임계값 초과는 `[WARNING]`을 출력한 뒤 기록을 계속한다.

| 지표 | 수집 방법 | 경고 |
| --- | --- | --- |
| CPU | `/proc/stat`의 1초 간격 카운터 차이 | 20% 초과 |
| 메모리 | `(MemTotal - MemAvailable) / MemTotal × 100` | 10% 초과 |
| 루트 파일시스템 디스크 | `df -P /`의 `Use%` | 80% 초과 |

### 판별·수집·기록 순서

1. `ps -u "$EUID" -o pid=`로 관제 계정의 프로세스 후보를 얻고, `/proc/$pid/exe -ef "$AGENT_APP_BINARY"`로 실제 배포 실행 파일과 같은지 검사한다.
2. `ss -H -ltnp "sport = :$AGENT_PORT"`의 TCP 리스너 PID를 후보들과 대조한다. 최초 실행에서는 후보 2658·2660 가운데 실제 리스너의 PID 2660을 기록했다.
3. `sudo -n /usr/sbin/ufw status`의 첫 줄이 활성인지 점검한다. 비활성 또는 조회 실패는 경고로 표시한 뒤 자원을 수집한다.
4. CPU는 `/proc/stat`을 1초 간격으로 읽어 `100 × (전체 카운터 차이 - 유휴 카운터 차이) / 전체 카운터 차이`로 계산한다. 유휴는 `idle + iowait`다. MEM은 회수 가능한 캐시 등을 고려한 `MemAvailable`, 디스크는 `df -P -- /`의 두 번째 행 다섯 번째 필드를 사용한다.
5. CPU·MEM은 소수 첫째 자리, 디스크는 정수로 기록한다. 임계값 비교는 **초과(`>`)** 기준이다. 정상 측정 행은 `>>`로 로그 끝에 추가한다.

```text
[YYYY-MM-DD HH:MM:SS] PID:<리스너 PID> CPU:<수치>% MEM:<수치>% DISK_USED:<수치>%
```

실제 수동 관제는 `agent-admin`으로 접속해 아래를 실행했다.

```bash
source /etc/agent-app.env
"$AGENT_HOME/bin/monitor.sh"
tail -n 3 "$AGENT_LOG_DIR/monitor.log"
stat -c '%a %U:%G %n' "$AGENT_LOG_DIR/monitor.log"
```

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

CPU 42.4%와 MEM 17.3%는 각각 20%와 10%를 초과했다. 디스크 18%는 경고 기준 이내였다. CPU·MEM 경고 후에도 수치 행이 추가됐다. 실제 로그 파일 모드는 `660 agent-admin:agent-core /var/log/agent-app/monitor.log`다. [수동 실행 원본](evidence/09-cron-and-active-monitor.txt)

### 정상·경고·실패 시험

| 상황과 환경 | 실제 출력 | 판정 |
| --- | --- | --- |
| 원본 앱 기동 전, 실제 VM | `[FAIL] Process is not running: agent-app-linux-x86`, `Monitor exit: 1` | 정상 측정 행이 생성되지 않았다. |
| 앱 실행 중, 임시 복사본에서 15035 검사 | 프로세스 `[OK]`, `[FAIL] No TCP 15035 listener owned by the app.`, `Monitor exit: 1` | 살아 있는 프로세스의 앱 소유 리스너가 필요하다. 이 시험에서 정상 행이 생성되지 않았다. |
| UFW 활성화 전, 실제 VM | `[WARNING] UFW is inactive.` 이후 `[INFO] Log appended` | 방화벽 경고와 자원 기록을 함께 확인했다. |
| CPU 또는 MEM 기준 초과, 실제 VM | CPU·MEM `[WARNING]` 이후 `[INFO] Log appended` | 리스너가 정상일 때 이상 지표도 기록한다. |
| 디스크 80%와 81%, 임시 `df` 입력 | 80% 경고 없음, 81% 경고 후에도 기록 | 임계값은 `> 80`이다. |

[앱 기동 전](evidence/12-original-key-path-mismatch.txt) · [UFW 활성화 전](evidence/08-boot-and-inactive-warning.txt) · [포트와 디스크 경계 시험](evidence/10-bonus-and-failure-tests.txt)

### cron 등록과 자동 실행 증명

`agent-admin` SSH 세션에서 `bash ./register-cron.sh`를 실행하고 `crontab -l`로 확인했다.

```bash
# agent-admin 세션
bash ./register-cron.sh
crontab -l
systemctl is-active cron.service
date '+%F %T %Z'
wc -l /var/log/agent-app/monitor.log
tail -n 1 /var/log/agent-app/monitor.log
```

등록 스크립트는 사용자 crontab의 관리 마커 사이에 작업을 등록하고 다른 항목을 유지한다. Bash의 `pipefail`로 로그 전송 파이프라인에도 관제 실패가 반영된다. `logger`가 콘솔 출력과 오류를 작업별 시스템 로그 태그로 보낸다. 실제 측정 행은 관제 코드가 `monitor.log`에 추가한다. [cron 등록 코드](../register-cron.sh)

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

12월 11일에는 crontab과 `cron.service` 활성 상태를 확인하고, 수동 관제 없이 마지막 레코드가 바뀔 때까지 기다렸다.

```text
Before  2026-12-11 16:34:05 KST | lines: 301
[2026-12-11 16:34:05] PID:1056 CPU:22.8% MEM:10.5% DISK_USED:22%
Waiting for the next cron run (up to 80 seconds)...
After   2026-12-11 16:35:06 KST | lines: 302
[2026-12-11 16:35:03] PID:1056 CPU:37.7% MEM:23.6% DISK_USED:22%
[OK] New record arrived while waiting for cron.
```

`crontab -l`은 등록 증거다. 수동 호출 없이 대기한 동안 늘어난 줄 수와 새 레코드의 시각은 실행 증거다. 회전과 대기가 겹치면 활성 파일의 줄 수가 줄 수도 있어 신규 레코드 시각과 회전 파일을 함께 확인한다. [리허설 전체 출력](evidence/14-peer-demo-rehearsal.txt)

## 5. 크기 회전과 보너스

**크기 회전.** 새 줄을 더해 10 MiB를 넘기기 전에 `monitor.log`를 `monitor.1.log`로 옮긴다. 현재 파일과 이전 파일 9개를 유지한다. 임시 환경에 10,485,760바이트 파일과 회전본 9개를 준비한 뒤 실행해 총 10개와 첫 회전본의 크기를 확인했다.

### 크기 회전의 동작과 경계 결과

1. `.monitor.lock`에서 `flock -x -w 10`으로 배타 잠금을 획득한다.
2. `stat -c %s`의 기존 크기에 새 행의 길이와 줄바꿈 1바이트를 더한다. 과제 표기의 10MB는 `10 × 1024 × 1024 = 10,485,760`바이트로 구현했다.
3. 초과하면 `monitor.9.log`를 정리하고 8번부터 1번까지 역순으로 이동한 뒤, 활성 파일을 `monitor.1.log`로 옮긴다.
4. 새 활성 파일에 기록을 추가한다. 활성 파일 1개와 회전분 9개가 이 한도에 포함된다.

```text
[10 MiB rotation and ten-file cap in a temporary directory]
[OK] 10 log files, newest rotation 10485760 bytes, active 65 bytes.
```

리허설에서는 첫 회전본 10,485,760바이트와 새 활성 파일 65바이트를 확인했다. 최초 시험에서 새 활성 파일은 64바이트였으며, 레코드의 숫자 길이에 따라 값이 달라질 수 있다. [회전 코드](../monitor.sh) · [최초 회전](evidence/10-bonus-and-failure-tests.txt) · [리허설](evidence/14-peer-demo-rehearsal.txt)

### 보너스 1 통계와 기간 필터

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

12월 11일 리허설 직후 활성 로그 **302건**을 집계한 결과도 저장했다.

| 지표 | 평균 | 최대 | 최소 |
| --- | ---: | ---: | ---: |
| CPU | 13.48% | 100.00% | 0.00% |
| MEM | 24.95% | 33.90% | 9.20% |
| DISK_USED | 18.84% | 24.00% | 18.00% |

시각을 지정하면 구간의 시작·종료가 모두 포함된다. 세 유효 행과 깨진 행 하나가 있는 임시 로그에서 `10:00:00`~`10:01:00`의 두 샘플을 선택해 CPU 20.00%, MEM 3.00%, DISK_USED 50.00%를 얻었다. 깨진 한 행은 경고 후 건너뛰었고 `2026-02-30`은 입력 오류로 거부했다. [최초 3건 통계](evidence/11-live-report-and-retention.txt) · [302건 통계](evidence/14-peer-demo-rehearsal.txt) · [기간 시험](evidence/10-bonus-and-failure-tests.txt)

### 보너스 2 시간 기반 압축과 삭제

**시간 기반 보존.** `retain-logs.sh`를 같은 계정의 03:17 KST cron에 등록했다. 7일 이상 수정하지 않은 `/var/log/agent-app/*.log`를 압축하고 무결성 확인 후 `/var/log/monitor/agent-app/archive/`에 보관한다. 아카이브 생성 후 30일이 지나면 `*.gz`를 삭제한다.

| 단계 | 구현과 판정 |
| --- | --- |
| 후보 선택 | `stat -c %Y`의 수정 시각을 기준으로 7×24시간 이상 지난 일반 `*.log`를 선택한다. 심볼릭 링크는 건너뛴다. |
| 압축 게시 | 아카이브 디렉터리에 임시 gzip을 만들고 `gzip -t`를 확인한다. 완료 파일을 게시한 후 원본을 제거한다. |
| 만료 처리 | 아카이브의 파일 수정 시각을 기준으로 30×24시간 이상 지난 일반 `*.gz`를 제거한다. |
| 잠금 | 관제와 보존 작업은 배타 잠금을 사용하고, 통계는 공유 잠금으로 활성 파일을 읽는다. |
| 일정과 실측 범위 | `17 3 * * *` 등록을 확인했다. 실제 경로에서 수동 실행했을 때 압축·삭제 대상은 0개였다. 7일·30일 기준에서의 동작은 임시 로그로 검증했다. |

```text
[INFO] Compressed: 1, deleted: 1
[OK] Recent file kept, gzip content verified, expired archive removed.
[INFO] Compressed: 0, deleted: 0
[OK] No-target, permission-denied and missing-directory paths verified.
```

6일 로그 유지, 7일 로그 압축, 압축 해제 내용 일치, 30일 아카이브 삭제를 확인했다. 경로가 없거나 권한이 없으면 `[WARNING]`과 `exit 1`, 대상이 없을 때는 0건으로 종료했다. [보존 코드](../retain-logs.sh) · [경계값 시험](evidence/10-bonus-and-failure-tests.txt) · [실제 경로 수동 점검](evidence/11-live-report-and-retention.txt)

## 평가 시 판독 기준과 적용 범위

- **설정과 실행 상태** — `sshd -T`는 유효 설정, `ss`는 실제 리스너, root 접속 시도는 인증 결과를 보여 준다. UFW는 패킷 정책의 증거다.
- **소유자와 실행자** — `750 agent-dev:agent-core`는 개발자가 파일을 관리하고 core 그룹의 `agent-admin`이 실행할 수 있다는 증거다. `id`와 사용자 crontab으로 실제 실행 역할을 확인한다.
- **경고와 실패** — UFW 비활성·자원 초과는 경고와 정상 수치 기록을 함께 확인했다. 앱 미기동·소유 포트 불일치에서는 종료 코드 1과 정상 샘플 추가가 없음을 확인했다.
- **파일 개수 한도** — 10 MiB·10개 한도는 활성 관제 로그와 번호 회전본에 적용된다. 앱의 별도 로그와 압축 아카이브는 각자의 정책 범위다. 회전본 개수 한도가 먼저 적용되면 이전 기록이 시간 기반 압축 대상이 되기 전에 정리될 수 있다.
- **검증의 범위** — 앱 부팅·cron 대기는 실제 VM에서, 디스크 경계와 시간 기반 삭제는 임시 입력에서 검증했다. Nginx 전환과 로그 포화 대응은 동료평가의 응용 시나리오에 있다.

[동료평가 문항별 답변](peer-review-rubric.md) · [전체 원본 로그 목록](evidence/README.md) · [시연 단계별 명령](../README.md#실제-실행-출력)
