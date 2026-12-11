# 동료평가 문항별 답변과 시연 가이드

제공된 평가표의 **필수 확인 8문항, 구현 설명 4문항, 보안·운영 원리 4문항, 응용 3문항, 보너스 1항목**을 순서대로 정리했습니다. 인용 블록은 구두 평가에서 읽을 수 있는 답변입니다. 코드와 실측 자료는 로컬 Ubuntu 22.04.5 LTS x86_64 VM에서 수집한 기록을 사용합니다. 응용 항목은 Nginx 전환과 운영 대응을 어떻게 설계할지 설명하는 시나리오입니다.

| 평가 항목 | 내용 |
| --- | --- |
| [항목 1](#항목-1-구현과-검증) | SSH·UFW·계정·부팅·실패 분기·로그·cron·회전 |
| [항목 2](#항목-2-구현-선택과-동작-원리) | 프로세스·포트 명령, 지표 파싱, 소유자와 실행자, 회전 구현 |
| [항목 3](#항목-3-보안과-운영의-근거) | 위협 모델, 최소 권한, 경고 분기, 셸 리다이렉션 |
| [항목 4](#항목-4-응용과-장애-대응) | Nginx 전환, 리스너 장애 진단, 로그 폭증 대응 |
| [항목 5](#항목-5-보너스-검증) | 통계, 7일 압축과 30일 아카이브 삭제 |

문항의 전체 맥락과 작업 이력은 [README](../README.md), 확인에 사용한 콘솔 출력은 [증적 목록](evidence/README.md)에 있습니다.

평가 전에 소리 내어 연습할 때는 [구두 답변과 실제 증거 연습](peer-review.md)에서 각 질문의 첫 문장과 보여 줄 로그를 확인할 수 있습니다.

## 계정 명령어 답변 한눈에 보기

**계정**은 명령을 시작하는 사용자입니다. `lab-operator`는 SSH로 접속한 일반 계정이며, 네트워크 확인은 허용된 `agent-lab-network-evidence` 도구를 sudo로 실행합니다. `AGENT_HOME` 같은 변수를 사용하는 명령은 실습 VM에서 먼저 `source /etc/agent-app.env`를 실행합니다. `4-1`~`4-3`의 명령은 운영 응용 질문에 답할 때 제시하는 예시입니다. 상세 원리와 실제 증적은 아래 문항별 답변에 있습니다.

| 문항 | 계정 | 보여 줄 명령어 | 말할 답변 |
| --- | --- | --- | --- |
| 1-1 SSH와 root 차단 | `lab-operator` / 로컬에서 root 접속 시험 | `sudo -n /usr/local/sbin/agent-lab-network-evidence` → `sshd -T`·`ss -tulnp` | “유효 설정에 20022와 `permitrootlogin no`가 있고, sshd가 실제 20022를 리슨합니다. root 접속 시도도 거부됐습니다.” |
| 1-2 방화벽 | `lab-operator` | 검증 도구 내부의 `ufw status verbose` | “UFW는 active이고 기본 인바운드는 deny입니다. IPv4·IPv6에서 TCP 20022와 15034를 허용했습니다.” |
| 1-3 계정과 그룹 | `agent-admin`, `agent-test`, `agent-dev` | `id agent-admin`, `id agent-dev`, `id agent-test`, `getfacl -p /home/agent-admin` | “admin과 dev는 common·core, test는 common입니다. QA의 업로드 파일을 dev가 수정했고 QA에서 키와 로그 접근이 거부됐습니다.” |
| 1-4 앱 부팅 | `agent-admin` | `"$AGENT_HOME/bin/run-app.sh"`, `ss -H -ltnp 'sport = :15034'` | “부팅 5단계가 모두 OK, `Agent READY`가 출력됐고 앱 프로세스가 15034를 리슨했습니다.” |
| 1-5 비정상 종료 | `agent-admin` | `"$AGENT_HOME/bin/monitor.sh"`, `printf '%s\n' "$?"`. 포트 실패는 임시 복사본으로 시험 | “앱 미기동과 앱 소유 리스너 불일치에서 종료 코드 1을 확인했습니다. 해당 실행은 정상 샘플을 남기지 않았습니다.” |
| 1-6 누적 로그 | `agent-admin` | `tail -n 3 /var/log/agent-app/monitor.log` | “시각, 리스너 PID, CPU, MEM, DISK_USED를 지정 형식의 한 줄로 이어 썼습니다.” |
| 1-7 자동 실행 | `agent-admin` | `crontab -l`, `systemctl is-active cron.service`, `wc -l /var/log/agent-app/monitor.log` | “매분 등록과 서비스 active를 확인했고, 수동 호출 없이 리허설에서 301줄이 302줄이 됐습니다.” |
| 1-8 회전 | `agent-admin` | 임시 경로에 `truncate -s 10485760`으로 활성 로그를 준비하고 관제 후 `stat -c '%s %n'` | “10 MiB를 넘기기 전에 회전했고, 활성 1개와 회전 9개를 합해 총 10개를 확인했습니다.” |
| 2-1 프로세스·포트 식별 | `agent-admin` | `ps -u "$EUID" -o pid=`, `ss -H -ltnp 'sport = :15034'` | “같은 실행 파일을 쓰는 PID와 실제 리스너 소유 PID를 대조해 다른 프로세스의 포트와 구분했습니다.” |
| 2-2 지표 파싱과 로그 형식 | `agent-admin` | `head -n 1 /proc/stat`, `grep -E -e '^MemTotal:' -e '^MemAvailable:' /proc/meminfo`, `df -P -- /` | “CPU는 1초 차이, MEM은 가용량 기준, 디스크는 루트 파일시스템의 사용률입니다. 필드 이름과 시각 형식을 고정해서 파싱했습니다.” |
| 2-3 소유자와 실행자 | `agent-admin`이 조회 | `stat -c '%a %U:%G %n' "$AGENT_HOME/bin/monitor.sh"`, `id` | “dev가 750 파일을 소유하고, core의 읽기·실행 권한으로 일반 계정 admin이 실행합니다.” |
| 2-4 회전 구현 | `agent-admin` | `stat -c %s`로 크기를 확인하는 `monitor.sh` 소스와 회전 출력 | “기존 크기에 다음 행과 줄바꿈을 더해 초과를 판단합니다. 잠금 안에서 9번을 정리하고 역순으로 번호를 옮깁니다.” |
| 3-1 SSH 위협 모델 | `lab-operator` | 네트워크 확인 도구의 `sshd -T` 결과 | “포트 변경으로 기본 포트를 향한 시도를 줄였습니다. 공개키, root 차단, 로그인 그룹, 위임 sudo가 각각 접근과 권한을 제어합니다.” |
| 3-2 최소 권한 | `agent-admin` 조회 / `agent-test` 접근 확인 | `getfacl -p "$AGENT_HOME/api_keys" /var/log/agent-app` | “QA에는 업로드 권한을 주고, 키와 로그의 읽기·쓰기는 core의 운영 역할에 한정했습니다.” |
| 3-3 경고와 실패 | `agent-admin` | `"$AGENT_HOME/bin/monitor.sh"`의 `[WARNING]`와 `[INFO] Log appended` | “앱이나 리스너를 확인하지 못하면 실패입니다. 앱이 실행되는 동안의 부하나 방화벽 경고는 기록을 이어가 장애 전후를 비교합니다.” |
| 3-4 리다이렉션 | `agent-admin` | `printf '%s\n' "$record" >> "$log_file"` | “`>`는 기존 내용을 비우고, `>>`는 끝에 보탭니다. 그래서 이전 수치를 유지하려고 `>>`를 사용합니다.” |
| 4-1 Nginx 전환 | 웹 서버의 운영 계정 예시 | `systemctl show nginx.service -p MainPID`, `ss -ltnp`, `curl --max-time 5 http://127.0.0.1/health` | “실제 마스터·워커, 배포 포트 및 HTTP 응답을 확인합니다. 로그 경로와 임계값은 서비스 트래픽과 운영 기준에 맞춥니다.” |
| 4-2 리스너 장애 | 앱을 운영하는 계정 | `ss -ltnp`, 앱 부팅 로그와 `/etc/agent-app.env` 확인 | “소켓 존재, 주소·포트·소유 PID, 바인딩 오류 순으로 보고 로컬이 정상이라면 UFW와 포워딩을 살핍니다.” |
| 4-3 로그 폭증 | 로그에 조회 권한이 있는 운영 계정 | `df -h /var/log/agent-app`, `df -i /var/log/agent-app`, `du -x -h -d 1 /var/log` | “단기에는 어느 마운트의 블록·inode가 부족한지 파악하고 증거를 보존합니다. 중기에는 급증 원인과 회전·보관·경보 정책을 개선합니다.” |
| 5 보너스 | `agent-admin` | `"$AGENT_HOME/bin/report.sh"` 및 임시 경로의 보존 시험 | “실제 로그의 평균·극값·건수를 확인했고, 임시 로그로 7일 압축과 30일 아카이브 삭제 조건을 검증했습니다.” |

직접 시연하기 어려우면 [수행 내역서의 계정·명령·출력](mission-report.md)과 [12월 11일 리허설 전체 로그](evidence/14-peer-demo-rehearsal.txt)를 사용하면 된다.

## 항목 1 구현과 검증

### 1-1. SSH 포트가 20022로 변경됐고 root 원격 접속이 차단됐나요?

> 네. 일반 운영 계정으로 20022에 실제 재접속했습니다. `sshd -T`의 유효 설정에서 `port 20022`와 `permitrootlogin no`를 확인했고, 같은 포트의 root 로그인 시도는 `Permission denied (publickey)`와 종료 코드 255를 반환했습니다.

**설정과 검증**

1. `/etc/ssh/sshd_config.d/00-agent-lab.conf`에 `Port 20022`와 `PermitRootLogin no`를 설정했습니다. 공개키 인증을 켜고 비밀번호와 키보드 대화형 인증을 껐습니다. `AllowGroups`로 `lab-operator`와 `agent-common` 구성원에 로그인 범위를 한정했습니다.
2. `sshd -t`로 설정 문법을 확인하고 `sshd -T`로 유효값을 확인했습니다. reload 후 기존 세션과 별도로 새 포트에 일반 계정으로 로그인했습니다.
3. `ss -tulnp`에서 IPv4 `0.0.0.0:20022`와 IPv6 `[::]:20022`의 `sshd`를 확인했습니다. 게스트의 22번 SSH 리스너는 보이지 않았습니다.

```bash
# 20022로 접속한 lab-operator
id -un
sudo -n /usr/local/sbin/agent-lab-network-evidence
```

**꼬리 질문** — root 접속 실패 한 줄로 차단 정책을 입증할 수 있나요? 접속 실패는 자격 증명 불일치로도 발생할 수 있습니다. 그래서 유효 설정에서 `permitrootlogin no`를 확인하고, root 접속 거부와 일반 계정 성공을 함께 제시합니다. [SSH 설정 파일](../sshd-agent-lab.conf) · [설정·리스너 증적](evidence/02-firewall-and-listeners.txt) · [root 거부 증적](evidence/03-root-login-denied.txt)

### 1-2. 방화벽이 활성화돼 있고 20022/tcp와 15034/tcp만 허용하나요?

> UFW를 선택했습니다. `Status: active`와 기본 인바운드 `deny`를 확인했습니다. 사용자 인바운드 허용 규칙은 SSH `20022/tcp`와 앱 `15034/tcp` 두 개이며 IPv4와 IPv6에 동일하게 설정했습니다.

```text
Status: active
Default: deny (incoming), allow (outgoing), disabled (routed)
20022/tcp       ALLOW IN    Anywhere
15034/tcp       ALLOW IN    Anywhere
20022/tcp (v6)  ALLOW IN    Anywhere (v6)
15034/tcp (v6)  ALLOW IN    Anywhere (v6)
```

운영 계정의 증적 도구가 `ufw status verbose`를 보여 줍니다. `agent-admin`에게 허용한 조회는 `sudo -n /usr/sbin/ufw status` 한 가지입니다. 방화벽 규칙의 허용 상태와 포트의 `LISTEN`은 각각 따로 확인합니다. UFW에서 포트를 허용해도 앱이 소켓을 열어야 연결할 수 있습니다. 이번 실습의 Windows 호스트 포워딩은 `127.0.0.1`에 바인딩했습니다. [UFW 실제 출력](evidence/02-firewall-and-listeners.txt) · [Ubuntu 방화벽 문서](https://ubuntu.com/server/docs/how-to/security/firewalls/)

### 1-3. 세 계정과 두 그룹이 요구사항대로 구성됐나요?

> `agent-admin`과 `agent-dev`는 `agent-common`·`agent-core`에, `agent-test`는 `agent-common`에 속합니다. 실제 QA 계정이 만든 업로드 파일을 개발 계정이 읽고 수정했고, QA에서 키·로그·관제 스크립트 접근이 거부됐습니다.

| 계정 | 보조 그룹 | 역할 |
| --- | --- | --- |
| `agent-admin` | common, core | 앱 기동, 관제 실행, 사용자 crontab 등록 |
| `agent-dev` | common, core | 스크립트 배치, 공유 파일 협업, 키·로그 관리 |
| `agent-test` | common | 업로드 테스트 및 보호 경로 접근 제어 확인 |

```bash
source /etc/agent-app.env
id agent-admin
id agent-dev
id agent-test
getent group agent-common
getent group agent-core
getfacl -p /home/agent-admin "$AGENT_UPLOAD_DIR" "$AGENT_HOME/api_keys" "$AGENT_LOG_DIR"
stat -c '%a %U:%G %n' "$AGENT_HOME/bin/monitor.sh"
```

`upload_files`는 `root:agent-common 2770`, 키·로그 디렉터리는 `root:agent-core 2770`입니다. `2`는 디렉터리의 setgid라 신규 항목이 디렉터리 그룹을 물려받습니다. 기본 ACL은 새 항목의 권한을 제어합니다. 상위 홈에 `agent-common:--x` ACL을 주어 경로 통과를 허용했습니다. QA가 생성한 `.peer-check`는 실제로 `agent-test:agent-common 0660`이었습니다. [소유권과 ACL](evidence/05-admin-ownership-and-acl.txt) · [QA 검증](evidence/06-qa-access.txt) · [dev 검증](evidence/07-developer-access.txt)

### 1-4. 앱이 Boot Sequence 5단계를 통과해 Agent READY를 출력하나요?

> `agent-admin` UID 1001로 제공 앱을 실행했습니다. 계정, 환경 변수, 필수 파일, 포트 가용성, 로그 권한 검사가 모두 `[OK]`였고 `Agent READY`가 출력됐습니다. 실제로 `0.0.0.0:15034`를 PID 2660이 리슨했습니다.

```text
[1/5] Checking User Account               [OK]
[2/5] Verifying Environment Variables     [OK]
[3/5] Checking Required Files             [OK]
[4/5] Checking Port Availability          [OK]
[5/5] Verifying Log Permission            [OK]
All Boot Checks Passed!
Agent READY
```

처음에는 `AGENT_KEY_PATH`에 명세의 파일 경로를 넘겨 2단계에서 `Key Path Mismatch`가 났습니다. 디렉터리를 넘긴 두 번째 실행에서는 3단계에서 `Missing File: secret.key`가 발생했습니다. `/etc/agent-app.env`에는 명세의 `api_keys/t_secret.key`를 두고, `run-app.sh`는 앱 프로세스에만 `api_keys` 디렉터리를 전달합니다. 바이너리가 여는 `secret.key`는 `t_secret.key`를 가리키는 상대 링크입니다.

```bash
# agent-admin
source /etc/agent-app.env
test "$AGENT_HOME/api_keys/secret.key" -ef "$AGENT_KEY_PATH"
sha256sum "$AGENT_APP_BINARY"
ss -H -ltnp "sport = :$AGENT_PORT"
```

**꼬리 질문** — 4단계 포트 가용성과 부팅 후 리슨은 어떻게 다른가요? 가용성 검사는 앱이 소켓을 열기 전에 포트가 비어 있는지 확인합니다. 부팅 후에는 `ss`로 앱이 그 포트를 실제 열었는지 확인합니다. [키 경로 오류](evidence/12-original-key-path-mismatch.txt) · [키 파일명 오류](evidence/13-original-key-name-mismatch.txt) · [최종 부팅 및 리스너](evidence/08-boot-and-inactive-warning.txt)

### 1-5. 프로세스와 포트 상태를 확인하고 비정상일 때 exit 1을 내나요?

> 네. `agent-admin`의 프로세스 중 원본 바이너리와 같은 실행 파일을 찾고, TCP 15034 리스너의 PID가 그 후보에 있는지 확인합니다. 앱 미기동과 포트 불일치 두 경우 모두 `exit 1`이고 정상 샘플을 추가하지 않았습니다.

| 사례 | 관측 결과 |
| --- | --- |
| 실습 VM에서 앱 시작 전 | `[FAIL] Process is not running: agent-app-linux-x86`, `Monitor exit: 1` |
| 앱이 살아 있고 임시 테스트에서 15035를 검사 | 프로세스 `[OK]` 뒤 `[FAIL] No TCP 15035 listener owned by the app.`, `Monitor exit: 1` |
| 실제 설정으로 정상 실행 | 후보 PID 2658·2660 가운데 소켓 소유 PID 2660과 대조해 `TCP 15034 LISTEN [OK]` |

평가에서는 정상인 상태의 콘솔과 실패 시 저장해 둔 출력, 종료 코드를 함께 보여 줄 수 있습니다. 실행 직후 `$?`를 읽어야 해당 명령의 종료 코드를 확인할 수 있습니다. [소스](../monitor.sh) · [미기동 검증](evidence/12-original-key-path-mismatch.txt) · [포트 불일치 검증](evidence/10-bonus-and-failure-tests.txt)

### 1-6. 지정 포맷으로 monitor.log에 누적 기록하나요?

> `/var/log/agent-app/monitor.log`에 시각, 리스너 PID, CPU, MEM, DISK_USED를 한 줄씩 기록합니다. Bash의 `>>`를 사용해 기존 기록 뒤에 추가합니다. 실제 파일은 `agent-admin:agent-core 0660`입니다.

```text
[2026-12-08 18:18:26] PID:2660 CPU:42.4% MEM:17.3% DISK_USED:18%
[2026-12-08 18:19:03] PID:2660 CPU:38.7% MEM:23.9% DISK_USED:18%
```

```bash
# agent-admin
tail -n 5 /var/log/agent-app/monitor.log
stat -c '%a %U:%G %n' /var/log/agent-app/monitor.log
```

시각은 VM의 KST로 기록했습니다. 한 줄은 프로세스와 리스너 확인 이후에 수집한 자원 샘플입니다. 임계값 경고는 콘솔과 cron의 시스템 로그에도 나타나며, 누적 파일의 수치 행은 지정 포맷을 유지합니다. [실제 누적 로그](evidence/09-cron-and-active-monitor.txt)

### 1-7. cron이 매분 실행되어 로그가 자동 증가하나요?

> `agent-admin`으로 등록한 사용자 crontab에서 `* * * * *`를 사용했습니다. `cron.service`가 active인 상태에서 수동 호출 없이 대기했고, 18:18:27에 2줄이던 로그가 18:19:07에 3줄이 됐습니다. 새 줄의 타임스탬프는 18:19:03 KST였습니다.

```cron
* * * * * /bin/bash -o pipefail -c '/home/agent-admin/agent-app/bin/monitor.sh 2>&1 | /usr/bin/logger -t agent-app-monitor'
```

```bash
# agent-admin의 SSH 세션에서 crontab과 직전 로그를 확인
crontab -l
systemctl is-active cron.service
date '+%F %T %Z'
wc -l /var/log/agent-app/monitor.log
tail -n 3 /var/log/agent-app/monitor.log
```

약 1~2분 기다린 뒤 마지막 세 명령을 다시 실행합니다. 회전과 겹치지 않은 이번 시연에서는 줄 수와 신규 시각으로 입증했습니다. 회전이 일어난 경우 현재 파일의 총 줄 수가 줄 수 있으므로, 신규 레코드의 시각과 회전 파일도 함께 봅니다. `* * * * *`는 매 분 경계에 실행되므로 첫 실행까지의 대기 시간은 등록 시각에 따라 달라집니다. [cron과 전후 출력](evidence/09-cron-and-active-monitor.txt)

### 1-8. 10MB·10개 용량 관리가 설정됐고 동작을 설명할 수 있나요?

> `monitor.sh`가 새 레코드 크기까지 더한 뒤 `10 × 1024 × 1024`바이트를 초과하는지 검사합니다. 초과하면 현재 로그를 1번으로 옮기고, 가장 오래된 회전분을 정리해 활성 파일 1개와 회전 파일 9개, 총 10개를 유지합니다.

미션의 표기는 10MB이고 코드가 적용하는 값은 **10 MiB = 10,485,760바이트**입니다. VM의 임시 경로에 정확히 10,485,760바이트인 활성 로그와 회전본 9개를 마련하고 다음 관제를 실행했습니다. 회전 후 총 10개, `monitor.1.log` 10,485,760바이트, 새 활성 파일의 새 레코드를 확인했습니다. 구체적인 순서와 잠금은 [2-4](#2-4-용량-기반-로그-관리를-어떤-방식으로-구현했나요)에 정리했습니다. [크기 회전 테스트 출력](evidence/10-bonus-and-failure-tests.txt)

## 항목 2 구현 선택과 동작 원리

### 2-1. 프로세스 식별과 포트 확인에 어떤 명령을 쓰고 왜 선택했나요?

> `ps -u "$EUID" -o pid=`로 실행 계정의 PID 목록을 얻습니다. `/proc/$pid/exe`와 원본 바이너리를 Bash `-ef`로 대조합니다. 그 다음 `ss -H -ltnp "sport = :$AGENT_PORT"`로 해당 포트의 TCP 리스너를 제한 조회한 뒤, 소유 PID가 앞서 찾은 후보 중 하나인지 확인합니다.

| 단계 | 코드와 의미 |
| --- | --- |
| 계정으로 좁히기 | `ps -u "$EUID" -o pid=`는 유효 UID가 현재 실행자와 같은 프로세스의 PID를 헤더 없이 출력합니다. |
| 실행 파일로 식별 | `[[ /proc/$pid/exe -ef $AGENT_APP_BINARY ]]`는 두 경로가 같은 장치의 같은 inode를 가리키는지 봅니다. 비슷한 이름을 가진 프로세스와 구분하고 같은 바이너리의 여러 PID도 후보로 모읍니다. |
| 소켓 조회 | `-H` 헤더 생략, `-l` 리슨만, `-t` TCP, `-n` 숫자 표시, `-p` 소유 프로세스 정보입니다. `sport = :15034`는 로컬 리슨 포트에 적용합니다. |
| 소유자 교차 확인 | `pid=2660,` 형식에서 PID와 뒤 구분자를 같이 봅니다. 이 검사는 포트 개방과 그 포트가 의도한 앱 소유인지 확인합니다. |

`pgrep`은 프로세스 이름을 빠르게 찾을 때 유용하고, `netstat`도 소켓 목록 조회에 쓰입니다. 이번 환경에서는 배포 실행 파일을 직접 대조하고 포트 자체를 필터링할 수 있도록 `ps`·`/proc`·`ss`를 조합했습니다. 앱과 관제가 같은 UID라 소유 PID를 확인할 수 있었습니다. 다른 계정의 데몬으로 대상을 바꾸면 리스너 정보의 가시성을 확인해야 합니다. [관제 코드](../monitor.sh) · [실제 PID 비교](evidence/09-cron-and-active-monitor.txt)

### 2-2. CPU·MEM·DISK를 어떻게 추출했고 로그 포맷은 왜 고정했나요?

> CPU는 `/proc/stat`을 1초 간격으로 읽어 누적 값의 차이를 사용했습니다. 메모리는 `/proc/meminfo`의 `MemTotal`·`MemAvailable`, 디스크는 `df -P -- /`의 두 번째 행 다섯 번째 필드에서 가져왔습니다. 시각과 키 이름, 출력 순서를 고정해 사람이 비교하기 쉽고 리포트가 일관되게 파싱하도록 했습니다.

| 지표 | 코드가 계산하는 값 | 해석 |
| --- | --- | --- |
| CPU | `100 × (Δtotal - Δidle) / Δtotal`. 전체 카운터는 `user + nice + system + idle + iowait + irq + softirq + steal`, 유휴는 `idle + iowait` | 첫 줄 `cpu`는 VM 전체의 누적 카운터입니다. 두 시점 차이로 1초 동안의 평균 사용률을 구합니다. `guest`·`guest_nice`는 이미 기존 필드에 포함돼 중복 합산하지 않습니다. |
| MEM | `100 × (MemTotal - MemAvailable) / MemTotal` | `MemAvailable`에는 회수 가능한 캐시 등을 고려한 가용량 추정이 반영됩니다. |
| DISK | `df -P -- /` → `awk 'NR == 2 { print $5 }'` → 끝 `%` 제거 | 루트 파일시스템의 저장 공간 사용률입니다. 개별 폴더의 크기와 inode 사용량은 별도입니다. |

CPU와 MEM은 소수 첫째 자리, 디스크는 정수로 기록합니다. `LC_ALL=C`와 고정 키 `PID:`, `CPU:`, `MEM:`, `DISK_USED:`를 사용합니다. 빈 값이나 구분자 변화로 보고서가 잘못 집계되는 것을 줄일 수 있습니다. `report.sh`는 항목 수와 형식을 검사해 깨진 행을 건너뛰고, 시각 문자열로 기간을 필터링합니다. `[YYYY-MM-DD HH:MM:SS]`는 같은 VM 시간대의 고정 폭 형식입니다.

**꼬리 질문** — CPU가 20%면 경고하나요? 조건은 `>`입니다. CPU·메모리는 표시한 소수 첫째 자리 값으로 비교합니다. 디스크는 80%일 때 기록만, 81%일 때 경고와 기록을 확인했습니다. [관제 코드](../monitor.sh) · [리포트 파서](../report.sh) · [경계값 증적](evidence/10-bonus-and-failure-tests.txt) · [Linux 커널 /proc 문서](https://docs.kernel.org/filesystems/proc.html)

### 2-3. 소유자와 실행자를 어떤 그룹·권한으로 구분했나요?

> `monitor.sh`는 개발자가 관리하도록 `agent-dev:agent-core 0750`으로 배치했습니다. 첫 자리 7은 개발자의 읽기·쓰기·실행, 둘째 자리 5는 core 그룹의 읽기·실행입니다. core 멤버인 `agent-admin`으로 직접 실행과 cron을 설정했습니다. 실제 SSH 세션에서도 admin의 실행 허용과 수정 거부를 확인했습니다.

| 권한 자리 | 실제 적용 |
| --- | --- |
| `7 = 4 + 2 + 1 = rwx` | 소유자 `agent-dev`가 읽고, 수정하고, 실행 |
| `5 = 4 + 1 = r-x` | 그룹 `agent-core`가 읽고 실행. `agent-admin`은 이 권한을 사용 |
| `0 = ---` | 기타 사용자에게 접근 권한 없음. `agent-test`는 core에 속하지 않음 |

**말로 풀어 보면** `stat`으로 파일에서 어떤 권한을 줄지 읽고, `id`로 현재 계정이 그중 어떤 자리를 쓸 수 있는지 확인합니다. `agent-admin`의 UID는 1001이고 보조 그룹에 `agent-core`가 있어 둘째 자리 `5`를 사용합니다. 일반 스크립트를 실행한 프로세스는 실행을 요청한 계정의 권한으로 동작합니다. 그래서 `agent-admin`으로 호출한 관제와 그 계정의 사용자 crontab은 모두 UID 1001로 실행합니다.

**화면에서는 세 가지를 이어서 보여 줍니다.** 12월 11일에 세 계정으로 각각 다시 SSH 접속해 다음 출력을 수집했습니다.

| 확인할 사실 | 실행 계정과 명령 | 평가자가 읽을 실제 출력 |
| --- | --- | --- |
| 관제 파일의 소유자·그룹·모드 | `agent-admin`에서 `stat -c '%a %U:%G %n' "$AGENT_HOME/bin/monitor.sh"` | `750 agent-dev:agent-core /home/agent-admin/agent-app/bin/monitor.sh` |
| admin이 그룹 권한으로 실행 가능하며 수정은 거부됨 | `agent-admin`에서 `id`와 `test -r "$monitor" && test -x "$monitor" && test ! -w "$monitor"` | `uid=1001(agent-admin)`과 `1002(agent-core)`, `[OK] agent-admin can read and execute monitor.sh. File write is denied.` |
| dev와 QA의 차이 | `agent-dev`에서 `test -w "$monitor" && test -x "$monitor"`, `agent-test`에서 `test ! -r "$monitor" && test ! -w "$monitor" && test ! -x "$monitor"` | dev 세션은 수정·실행 성공. QA 세션은 읽기·쓰기·실행이 모두 거부됐음을 출력. |
| 자동 실행 계정과 산출물 소유자 | `agent-admin` 세션에서 `crontab -l`과 `stat -c '%a %U:%G %n' /var/log/agent-app/monitor.log` | `* * * * *` 관제 등록, `660 agent-admin:agent-core /var/log/agent-app/monitor.log` |

현재 `$AGENT_HOME/bin`은 `root:agent-core 0750`이다. dev와 admin은 그룹의 `x`로 디렉터리를 통과한다. 파일 내용을 수정하는 데 필요한 쓰기 권한은 해당 파일에서 결정되고, 파일 이름을 바꾸거나 새 이름으로 교체하는 데 필요한 쓰기 권한은 상위 디렉터리에서 결정된다. dev는 기존 스크립트 내용을 고칠 수 있다. 실제 dev 세션에서 `test ! -w "$AGENT_HOME/bin"`도 통과했다.

**꼬리 질문 — “admin이 실행했는데 파일 소유자는 왜 dev예요?”**

> “파일 소유자는 누가 파일을 관리할지 정합니다. 실행할 때는 현재 SSH 계정의 권한을 확인하고, cron일 때는 작업을 등록한 계정의 UID로 실행됩니다. 그래서 파일은 dev 소유로 유지되고, 새 측정 로그의 소유자는 실행자인 admin입니다.”

**꼬리 질문 — “sudo를 쓴 다음에도 cron은 admin으로 실행된다고요?”**

> “관제 전체는 admin의 사용자 crontab에 있습니다. 스크립트 안에서 `sudo -n /usr/sbin/ufw status` 조회만 별도 명령으로 실행합니다. `sudo -n -l`의 허용 목록에도 그 조회만 있습니다.”

[세 계정 권한 재검증 원본](evidence/15-monitor-ownership-and-runner.txt) · [디렉터리 ACL](evidence/05-admin-ownership-and-acl.txt) · [cron 등록과 실제 후속 행](evidence/09-cron-and-active-monitor.txt)

### 2-4. 용량 기반 로그 관리를 어떤 방식으로 구현했나요?

> 크기 회전은 `monitor.sh` 안에서 합니다. `stat -c %s`로 기존 파일 바이트 수를 읽고, 새 로그의 길이와 줄바꿈 1바이트를 더해 10 MiB보다 큰지 봅니다. 회전과 기록을 하나의 잠금 구간에서 처리합니다.

1. `.monitor.lock`을 열고 `flock -x -w 10`으로 배타 잠금을 얻습니다.
2. `기존 바이트 + 새 레코드 길이 + 1 > 10 × 1024 × 1024`이면 `monitor.9.log`를 정리합니다.
3. `monitor.8.log`부터 `monitor.1.log`까지 큰 번호부터 하나씩 올립니다. 역순으로 이동하면 옮기기 전의 낮은 번호 파일을 덮어쓰지 않습니다.
4. `monitor.log`를 `monitor.1.log`로 이동시키고 새 `monitor.log`에 레코드를 추가합니다. 회전과 append가 끝나면 스크립트 종료 시 잠금이 풀립니다.

같은 잠금을 `retain-logs.sh`도 배타로 획득하고, `report.sh`는 공유로 읽습니다. 관제 스크립트가 1회 실행할 때마다 로그 파일을 열어 한 줄을 쓰므로 기록 직전에 크기를 판정할 수 있습니다. 시스템이나 다른 서비스가 계속 열어 둔 로그는 서비스의 로그 재오픈 방식까지 고려해야 합니다. [회전 코드](../monitor.sh) · [임시 회전 실험](evidence/10-bonus-and-failure-tests.txt)

## 항목 3 보안과 운영의 근거

### 3-1. 포트 변경과 root 접속 차단은 위협 모델에서 어떤 효과가 있나요?

> 기본 22번을 대상으로 하는 자동 접근 시도는 포트 변경으로 줄일 수 있습니다. 직접 root 로그인은 애초에 차단했고, 일반 계정에서 개인 공개키로 인증한 뒤 필요한 관리 명령만 sudo로 위임했습니다. 이 조합으로 접근 시도 빈도, 로그인 가능 계정, 로그인 직후 권한의 범위를 각각 관리했습니다.

| 가정한 위협 | 이 실습의 조치 | 남는 조건 |
| --- | --- | --- |
| SSH 기본 포트에 자동 접속 시도 | SSH 포트를 20022로 변경하고 게스트 22번 리스너 제거 | 범위를 넓게 확인하는 상대에게 포트 번호는 발견될 수 있습니다. |
| 잘 알려진 `root` 이름으로 직접 로그인 시도 | `PermitRootLogin no` | 일반 계정이나 인증 수단의 관리는 계속 필요합니다. |
| 로그인 수단 탈취 또는 일반 계정 오용 | 계정마다 공개키 인증, 비밀번호·키보드 대화형 인증 비활성화, 로그인 그룹 제한, 제한된 sudo | 예를 들어 `agent-dev`의 작업 권한은 배포 신뢰 경계에 포함됩니다. |
| 서비스에 불필요한 인바운드 접근 | 기본 거부와 20022·15034의 명시적 허용 | 허용 포트의 서비스 자체는 계속 관리 대상입니다. |

root 원격 로그인 차단은 운영 일반 계정의 sudo 정책과 별개입니다. 예를 들어 `lab-operator`는 관리 도구를 특정 명령으로 실행할 수 있고, `agent-admin`에게는 UFW 상태 조회만 열었습니다. 평가에서는 SSH 정책과 로그인 결과, 실제 위임 명령을 함께 보여 주면 됩니다. [OpenSSH 설정 매뉴얼](https://man.openbsd.org/sshd_config) · [이 실습의 sudo 범위](../agent-lab.sudoers)

### 3-2. api_keys와 로그 디렉터리를 agent-core로 제한한 이유는 무엇인가요?

> 최소 권한은 역할이 맡은 작업을 수행하는 데 필요한 접근만 부여하는 원칙입니다. QA의 역할은 업로드 검증이라 `agent-common`의 공유 디렉터리 접근만 줬습니다. 키와 운영 로그는 앱·관제 관리 역할인 admin·dev의 `agent-core`에 한정했습니다.

`api_keys` 읽기 권한은 키 내용의 노출 범위를, 쓰기 권한은 키 교체나 파일 변경 가능 범위를 결정합니다. 로그를 읽을 수 있으면 운영 상태와 실행 이력을 알 수 있고, 쓸 수 있으면 기록의 내용이나 보존에 영향을 줄 수 있습니다. 그래서 두 디렉터리를 `root:agent-core 2770`으로 만들고, `other::---`와 기본 ACL을 적용했습니다.

QA에게는 상위 홈의 `--x`와 공유 폴더의 그룹 권한을 부여해 작업 경로까지 통과하고 업로드하도록 했습니다. 실제 `agent-test`로 키·로그·실행 파일 접근이 거부됐고, `agent-dev`로 QA의 업로드 파일을 수정했습니다. `agent-core` 내부는 협업 정책에 따라 신뢰 역할이 함께 쓰는 범위입니다. [실제 ACL](evidence/05-admin-ownership-and-acl.txt) · [QA 접근 검증](evidence/06-qa-access.txt)

### 3-3. UFW 비활성이나 임계값 초과를 경고로 나눈 이유는 무엇인가요?

> 앱 프로세스나 소유 리스너를 확인하지 못하면 정상 서비스 샘플로 기록할 수 없어 `exit 1`로 종료합니다. UFW 비활성이나 자원 임계값 초과는 앱이 떠 있는 동안에도 발생합니다. 이때 관제는 경고를 표시하고 수치를 계속 남겨 이상 전후를 비교할 수 있게 합니다.

| 상황 | 이 스크립트의 동작 | 운영 해석 |
| --- | --- | --- |
| 앱 없음 또는 앱 소유 리스너 없음 | `[FAIL]`, 종료 코드 1, 정상 수치 행 추가 없음 | 실행 상태나 소켓 설정을 확인합니다. |
| UFW 비활성 또는 조회 실패 | `[WARNING]` 뒤 수집과 기록 계속 | 방화벽은 별도로 점검합니다. 조회 실패는 정책 상태를 확인하지 못한 사례로 봅니다. |
| CPU·MEM·DISK 임계값 초과 | `[WARNING]` 뒤 측정값 추가 | 장애 전후 시계열과 급증 구간을 보존합니다. |

UFW 활성화 전에 `[WARNING] UFW is inactive.` 뒤 로그가 추가됐습니다. 활성화 후에도 CPU 42.4%, MEM 17.3% 경고와 로그 추가를 동시에 확인했습니다. 예약 작업의 콘솔 메시지는 `logger -t agent-app-monitor`로 남고, `monitor.log`에는 수치 행이 누적됩니다. [UFW 비활성 시 출력](evidence/08-boot-and-inactive-warning.txt) · [임계값 경고와 기록](evidence/09-cron-and-active-monitor.txt)

### 3-4. 리다이렉션 >와 >>의 차이와 로그에 >>가 필요한 이유는 무엇인가요?

> `>`는 파일을 출력 대상으로 열면서 기존 내용을 비우고, `>>`는 파일 끝에 추가합니다. 관제는 매분 기록을 누적해야 해서 `printf '%s\n' "$record" >> "$log_file"`를 사용했습니다. 파일이 없으면 두 방식 모두 쓰기 권한이 있는 경로에서 파일을 만들 수 있습니다.

아래는 임시 디렉터리에서 실행할 수 있는 예입니다.

```bash
demo_dir=$(mktemp -d)
printf '%s\n' first > "$demo_dir/redirection.log"
printf '%s\n' second >> "$demo_dir/redirection.log"
cat "$demo_dir/redirection.log"  # first, second 두 줄
printf '%s\n' third > "$demo_dir/redirection.log"
cat "$demo_dir/redirection.log"  # third 한 줄
```

`>>`는 기존 줄을 보존합니다. 회전과 보존도 동시에 실행될 수 있으므로 실습에서는 크기 확인부터 회전·추가까지 `flock`으로 묶었습니다. crontab의 `2>&1`은 표준 오류를 표준 출력과 같은 곳으로 보내는 별도의 리다이렉션입니다. 이렇게 합친 콘솔 출력은 `logger`로 전달하고, 측정 파일의 append는 관제 코드 내부에서 수행합니다. [관제 기록 코드](../monitor.sh) · [GNU Bash 리다이렉션 문서](https://www.gnu.org/software/bash/manual/html_node/Redirections.html)

## 항목 4 응용과 장애 대응

### 4-1. 대상이 Nginx 웹 서버라면 프로세스·포트·로그·임계값을 어떻게 바꾸나요?

> 프로세스는 `nginx.service` 상태와 메인 PID, 실제 마스터·워커를 확인합니다. 포트는 Nginx 설정의 `listen` 주소와 80·443처럼 배포에 필요한 포트를 대조하고, 가능하면 HTTP 응답까지 검사합니다. 자체 관제 로그는 웹 서버의 접근·오류 로그와 경로를 분리하고, 트래픽과 운영 기준을 보고 임계값을 정합니다.

| 요소 | 현재 실습 | Nginx로 바꿀 때 |
| --- | --- | --- |
| **프로세스** | `agent-admin`의 PID와 제공 바이너리 inode 대조 | systemd 환경이면 `systemctl show nginx.service -p MainPID -p ActiveState -p SubState`와 `ps -C nginx -o pid,ppid,user,args`로 유닛·마스터·워커를 확인합니다. 데몬과 관제 UID가 다를 수 있어 현재 `ps -u "$EUID"` 필터를 그대로 쓰면 후보가 누락될 수 있습니다. |
| **포트·응답** | TCP 15034, 앱 PID와 소켓 PID 대조 | 실제 `listen` 설정의 주소·포트와 리스너 소유자를 확인합니다. HTTP 80, HTTPS 443은 예시입니다. 헬스 경로, 가상 호스트, TLS 이름을 배포에 맞춰 확인합니다. |
| **로그** | `/var/log/agent-app/monitor.log`, 측정 1회당 한 줄 | 관제의 자체 출력 경로·권한·회전을 정합니다. Nginx 접근 로그는 요청 흐름, 오류 로그는 서버·업스트림 오류를 확인합니다. 요청 처리 중 계속 열린 서버 로그는 회전 후 파일 재오픈을 고려합니다. |
| **임계값** | CPU 20%, MEM 10%, 루트 디스크 80% | 트래픽의 평시와 피크 기준을 구한 뒤 CPU·MEM 지속 시간과 해당 로그 파일시스템의 용량 한도를 설정합니다. 응답코드 5xx 비율, 응답시간, 응답 실패 연속 횟수를 함께 볼 수 있습니다. |

```bash
# systemd에서 Nginx를 운영하는 예시 서버의 읽기용 진단
systemctl show nginx.service -p ActiveState -p SubState -p MainPID
ps -C nginx -o pid,ppid,user,args
ss -ltnp '( sport = :80 or sport = :443 )'
nginx -t
# /health가 실제 구성에 있을 때만 실제 가상 호스트의 주소로 검사
curl --silent --show-error --max-time 5 -o /dev/null -w '%{http_code}\n' \
  http://127.0.0.1/health
```

HTTP 검사는 배포에서 정한 기대 응답코드와 비교합니다. 소유 PID와 Nginx 설정 파일 조회는 운영 계정에 부여된 적절한 범위에서 수행합니다. `nginx -t`는 설정 문법과 참조 파일 열기를 검사하고, `nginx -T`는 그 설정 내용도 출력합니다. `-T` 출력은 진단에 필요한 부분만 공유합니다. [Nginx 명령 옵션](https://nginx.org/en/docs/switches.html) · [Nginx 로그 회전과 재오픈](https://nginx.org/en/docs/control.html#logs)

### 4-2. 프로세스는 살아 있는데 포트가 안 열리면 무엇부터 확인하나요?

> 우선 `ss`로 서버 안에 리스너가 없는지, 다른 PID가 포트를 갖고 있는지, 주소나 포트가 다른지 구분합니다. 그다음 앱의 부팅 결과와 오류 로그, 실제 실행 환경을 대조합니다. 로컬에서 리슨과 응답이 확인되면 그때 UFW와 VM 포워딩을 확인합니다.

| 확인 순서 | 명령과 해석 |
| --- | --- |
| 1. 프로세스가 누구인지 | `ps -u "$(id -u)" -o pid,ppid,args`와 실행 경로를 확인합니다. 앱 부모가 남아 있어도 소켓을 열 워커가 아직 초기화 중이거나 종료됐을 수 있습니다. |
| 2. 소켓의 주소·포트·소유 PID | `ss -ltnp` 및 `ss -H -ltnp 'sport = :15034'`를 확인합니다. 리스너가 없다면 앱 바인딩을, 다른 PID가 같은 포트를 갖고 있으면 포트 충돌을 의심합니다. 앱의 포트가 15035로 바뀌었거나 `127.0.0.1`에만 바인딩했는지도 확인합니다. |
| 3. 실제 설정과 오류 | `/etc/agent-app.env`, 부팅 콘솔, 앱·서비스 로그를 확인합니다. 설정·필수 파일·권한 오류, `Address already in use`, 사용할 수 없는 로컬 주소와 초기화 실패를 후보로 봅니다. Nginx라면 `nginx -t`와 최근 유닛 로그를 확인합니다. |
| 4. 로컬과 외부 연결 경로 | 로컬 리스너와 서비스 응답이 정상일 때 UFW, IPv4·IPv6 대상 주소, 게스트와 호스트 포워딩, 상위 네트워크 정책을 점검합니다. |

**관측값에 따른 판단** — `LISTEN` 자체가 없으면 우선 앱이 소켓을 열지 못한 원인을 찾습니다. 다른 PID의 리스너가 있으면 해당 프로세스와 서비스 설정을 확인한 뒤 충돌을 조정합니다. `127.0.0.1:15034`에서만 정상이라면 외부 인터페이스 바인딩을 검토합니다. 로컬 정상·외부 실패일 때는 경로 문제를 좁힙니다. 이 실습에서는 실제 앱을 유지한 채 임시 검사 포트를 15035로 설정해 `Process [OK]` 뒤 리스너 실패와 `exit 1`을 확인했습니다. [실습 포트 실패 출력](evidence/10-bonus-and-failure-tests.txt) · [ss 매뉴얼](https://man7.org/linux/man-pages/man8/ss.8.html)

### 4-3. 로그가 급증해 디스크가 가득 찰 위험이 있으면 어떻게 대응하나요?

> 단기에는 실제 로그 파일시스템의 남은 블록과 inode, 가장 빠르게 커지는 파일과 열린 삭제 파일을 확인합니다. 필수 증적을 보존하고 정책상 정리 가능한 닫힌 회전 로그부터 처리해 여유 공간을 확보합니다. 중기에는 급증 원인을 해결하고, 로그 종류별 크기·개수·기간·압축·경보 정책을 정합니다.

**단기 — 상황 확인과 공간 복구**

1. `df -h /var/log/agent-app`와 `df -i /var/log/agent-app`로 해당 경로가 속한 파일시스템의 블록과 inode를 확인합니다. 현재 관제의 `df -P /`는 루트 파일시스템을 봅니다. 운영 서버에서 `/var/log`가 별도 마운트라면 로그 경로를 기준으로 점검해야 합니다.
2. `du -x -h -d 1 /var/log | sort -h`와 `ls -lh /var/log/agent-app`로 디렉터리와 파일 크기를 확인합니다. `df` 사용량과 `du` 합계 차이가 크면, 접근 권한이 있는 운영 계정에서 `lsof +L1`로 삭제했지만 열린 파일을 확인합니다. 파일 이름을 삭제한 상태에서도 프로세스가 파일 디스크립터를 닫을 때까지 공간이 남을 수 있습니다.
3. 최근 장애 구간은 별도로 보관하고, 보존 정책상 정리 가능한 닫힌 로그를 회전하거나 여유 있는 별도 저장소로 이동합니다. 여유 공간이 부족한 같은 볼륨에서 큰 압축 파일을 만들면 임시 공간이 추가로 필요하므로 압축 대상과 목적지의 여유를 확인합니다. 삭제된 채 열려 있는 로그는 서비스의 지원 절차에 따라 재오픈 또는 재시작 후 공간 회수를 확인합니다.
4. `df`와 신규 로그 시각을 다시 검사합니다. 상태 점검이 회복됐는지, 디스크 증가 속도가 줄었는지 확인합니다.

```bash
df -h /var/log/agent-app
df -i /var/log/agent-app
du -x -h -d 1 /var/log | sort -h
ls -lh /var/log/agent-app
# lsof가 설치되어 있고 운영 계정에 조회 권한이 있는 경우
lsof +L1
```

**중기 — 급증 원인과 정책 수정**

- 서비스별 요청량·오류율·재시도와 로그 수준을 비교해 증가 원인을 찾습니다. 예를 들어 디버그 수준이 장시간 적용됐는지, 특정 오류가 반복되거나 로그가 중복 수집되는지 봅니다.
- 관제 로그의 **10 MiB·10개** 제어와 별도로 앱 로그, 시스템 저널, 장기 아카이브 각각에 예산을 적용합니다. Nginx처럼 로그를 열어 두는 서버는 회전 뒤 로그 재오픈을 포함합니다. 아카이브를 분리 저장할 경우 압축·보존·삭제가 완료되는지 증적으로 확인합니다.
- 여유 바이트·inode와 로그 증가율에 경보를 두고, 실제 로그 마운트를 점검 대상으로 지정합니다. 장기 보존은 필요한 수집 기간을 먼저 정하고 피크 로그량으로 저장 공간을 산정합니다.

이 실습의 10개 한도는 `monitor.log`와 크기 회전본에 적용됩니다. 앱의 다른 로그나 `archive/*.gz` 유지량은 별도로 파악합니다. [실제 크기 회전과 7·30일 테스트](evidence/10-bonus-and-failure-tests.txt) · [Nginx 로그 재오픈](https://nginx.org/en/docs/control.html#logs)

## 항목 5 보너스 검증

### 5. 보너스 중 무엇을 구현했고 어떤 증거를 제시할 수 있나요?

> 두 가지를 구현했습니다. `report.sh`가 활성 로그의 CPU·MEM·DISK 통계와 요청한 기간의 샘플을 계산합니다. `retain-logs.sh`는 7일 이상 지난 로그를 압축·보관하고 생성 후 30일이 지난 압축 아카이브를 정리합니다. 실제 로그로 통계를 돌렸고, 시간 경계는 날짜를 설정한 임시 파일로 검증했습니다.

#### 보너스 1 통계와 시간 구간 필터

```bash
# agent-admin
source /etc/agent-app.env
"$AGENT_HOME/bin/report.sh"
"$AGENT_HOME/bin/report.sh" '2026-12-08 18:18:00' '2026-12-08 18:19:59'
```

| 지표 | 실측 3건 평균 | 최대 | 최소 |
| --- | ---: | ---: | ---: |
| CPU | 27.53% | 42.40% | 1.50% |
| MEM | 16.80% | 23.90% | 9.20% |
| DISK_USED | 18.00% | 18.00% | 18.00% |

리포트는 활성 `monitor.log`를 공유 잠금 상태에서 읽고, 최대·최소의 발생 시각과 샘플 수까지 출력합니다. 별도 임시 테스트에서 양끝을 포함한 구간에 2건이 선택됐고 CPU 20.00%, MEM 3.00%, 디스크 50.00%가 계산됐습니다. 형식이 잘못된 행 하나는 건너뛰었고, `2026-02-30`을 포함하는 입력은 `exit 2`로 거부했습니다. 예시 기간의 결과는 실행하는 VM에 해당 시각의 활성 로그가 남아 있는지에 따라 달라집니다. [스크립트](../report.sh) · [실측 통계](evidence/11-live-report-and-retention.txt) · [구간 경계 검증](evidence/10-bonus-and-failure-tests.txt)

#### 보너스 2 시간 기반 압축과 삭제

| 단계 | 구현과 검증 |
| --- | --- |
| 로그 선별 | `/var/log/agent-app/*.log`의 `mtime`(마지막 수정 시각)을 확인해 경과 7일 이상인 일반 파일을 선택합니다. 임시 7일 파일은 압축되고 6일 파일은 유지됐습니다. |
| 안전한 아카이브 게시 | `/var/log/monitor/agent-app/archive/`에 임시 gzip을 만든 뒤 `gzip -t`로 내용이 유효한지 확인합니다. 완성 이름으로 게시한 뒤 원본을 제거했고, 임시 시험에서 압축 해제 결과가 원문과 일치했습니다. |
| 삭제 기준 | `*.gz` 생성 후 30일에 해당하는 수정 시각을 기준으로 만료 파일을 제거합니다. 임시 30일 아카이브 삭제를 확인했습니다. |
| 예외 처리 | 대상이 없으면 `Compressed: 0, deleted: 0`. 경로가 없거나 접근할 수 없으면 `[WARNING]`과 `exit 1`을 확인했습니다. |
| 자동 등록 | `agent-admin` crontab의 `17 3 * * *`에 등록했습니다. 실제 경로에서 수동 실행했을 때 삭제·압축 대상이 0개였고, 시간 경계를 검증한 압축·삭제 출력은 임시 시험 로그에 있습니다. |

보너스의 크레딧은 평가표 항목입니다. 시연에서는 통계 출력, gzip 무결성, 7일·30일 경계 증적을 제시하면 됩니다. [보존 스크립트](../retain-logs.sh) · [실제 경로 확인](evidence/11-live-report-and-retention.txt) · [시간·예외 경계 증적](evidence/10-bonus-and-failure-tests.txt)
