# 동료평가에서 바로 말하는 답변

평가자가 “됐나요?”라고 물으면 **결론 한 문장 → 실제 출력 한 줄 → 그 줄의 의미** 순서로 답한다. “왜요?”라고 묻는 문항에서는 **선택한 방법 → 이유 → 이 프로젝트에서 어떻게 확인했는지** 순서로 말한다. 화면의 숫자를 외울 필요는 없다. 시연 중에는 지금 찍힌 PID·시각·줄 수를 읽고, 아래 숫자는 저장된 증적을 보여 줄 때 쓴다.

| 찾는 내용 | 바로가기 |
| --- | --- |
| 헷갈리기 쉬운 소유자·그룹·실행자 | [2-3. 누가 파일을 소유하고 누가 실행하나요?](#2-3-누가-파일을-소유하고-누가-실행하나요) |
| 실제 결과를 보여 주는 질문 8개 | [항목 1 결과를 증명하는 질문](#항목-1-결과를-증명하는-질문) |
| 구현과 보안 원리, 운영 응용, 보너스 | [항목 2 구현 설명](#항목-2-구현-설명) · [항목 3 보안과 운영](#항목-3-보안과-운영) · [항목 4 응용](#항목-4-응용) · [항목 5 보너스](#항목-5-보너스) |

[평가표 상세 답변](peer-review-rubric.md)에는 코드와 원리가, [수행 내역서](mission-report.md)에는 전체 실행 과정이 있다. 아래 명령어에서 `$AGENT_HOME`이나 `$monitor`를 사용하는 경우, 실습 VM에서 먼저 `source /etc/agent-app.env`, `monitor="$AGENT_HOME/bin/monitor.sh"`를 실행한다.

## 항목 1 결과를 증명하는 질문

### 1-1. SSH 20022와 root 차단이 됐나요?

> “`lab-operator`로 20022에 접속했습니다. `sshd -T`에 `port 20022`와 `permitrootlogin no`가 있고, `ss`에서도 sshd가 20022를 실제로 리슨합니다. root로 접속했을 때는 거부됐습니다.”

**보여 줄 명령어** — `lab-operator`에서 `sudo -n /usr/local/sbin/agent-lab-network-evidence`. 시연 1단계에는 아래 명령의 결과가 구분되어 나온다.

```text
port 20022
permitrootlogin no
tcp   LISTEN 0      128          0.0.0.0:20022      0.0.0.0:*    users:(("sshd",pid=347,fd=3))
root@127.0.0.1: Permission denied (publickey).
[OK] root 원격 접근 거부 (SSH exit 255)
```

**꼬리 질문** — `sshd -T`는 설정 파일로 계산한 적용값을, `ss`는 실행 중인 서버의 소켓 상태를 보여 준다. root 차단은 설정값과 실제 접속 결과를 함께 제시한다. [설정과 리스너 원본](evidence/02-firewall-and-listeners.txt) · [root 거부 원본](evidence/03-root-login-denied.txt)

### 1-2. UFW가 활성화됐고 두 포트만 허용하나요?

> “`Status: active`라 UFW가 작동하고, 기본 인바운드는 거부합니다. 허용 목록은 SSH용 20022/tcp와 앱용 15034/tcp입니다. IPv6에도 같은 규칙을 적용했습니다.”

**보여 줄 것** — 시연 1단계의 `ufw status verbose` 결과에서 아래 줄을 가리킨다. 이 조회는 `lab-operator`에게 허용된 검증 도구 안에서 실행된다.

```text
Status: active
Default: deny (incoming), allow (outgoing), disabled (routed)
20022/tcp                  ALLOW IN    Anywhere
15034/tcp                  ALLOW IN    Anywhere
20022/tcp (v6)             ALLOW IN    Anywhere (v6)
15034/tcp (v6)             ALLOW IN    Anywhere (v6)
```

**꼬리 질문** — `active`는 방화벽 활성 상태를 확인한다. “두 포트만”의 근거는 기본 거부 정책과 허용 목록이다. [UFW 원본](evidence/02-firewall-and-listeners.txt)

### 1-3. 세 계정과 그룹이 실제로 나뉘나요?

> “admin과 dev는 common·core, test는 common에 속합니다. QA가 업로드 파일을 만들고 dev가 내용을 추가했습니다. QA로 키와 로그에 접근했을 때는 거부됐습니다.”

**보여 줄 것** — 시연 2단계에서 먼저 `id agent-test` 결과에 common이 있는지 보고, 이어지는 실제 접근 결과를 가리킨다.

```text
[OK] QA denied: /home/agent-admin/agent-app/api_keys/t_secret.key
[OK] QA denied: /var/log/agent-app
Created by agent-test
Updated by agent-dev
```

**꼬리 질문** — QA는 홈에서 목록을 읽을 권한이 없어도 ACL의 `--x`로 이미 아는 업로드 경로까지 통과할 수 있다. 쓰기는 업로드 폴더의 `agent-common` 권한으로 가능하다. [그룹·ACL 원본](evidence/05-admin-ownership-and-acl.txt) · [실제 공유 파일 결과](evidence/14-peer-demo-rehearsal.txt)

### 1-4. 앱이 5단계를 통과했나요?

> “일반 계정 `agent-admin`으로 실행했고 5단계가 모두 OK였습니다. 마지막 `Agent READY`와 TCP 15034 리스너까지 확인했습니다.”

**보여 줄 것** — 시연 3단계의 부팅 기록과 `ss -H -ltnp 'sport = :15034'` 결과를 차례로 보여 준다.

```text
[1/5] Checking User Account               [OK]
[2/5] Verifying Environment Variables     [OK]
[3/5] Checking Required Files             [OK]
[4/5] Checking Port Availability          [OK]
[5/5] Verifying Log Permission            [OK]
Agent READY
```

**꼬리 질문** — 첫 시도에서는 키 경로가, 두 번째는 키 파일명이 달라 실패했다. 실행 래퍼가 원본 앱에 키 디렉터리를 전달하고 `secret.key` 링크가 명세의 `t_secret.key`를 가리키도록 했다. 원본 바이너리 해시는 일치했다. [부팅 원본](evidence/08-boot-and-inactive-warning.txt) · [오류와 조치](mission-report.md#부팅-오류와-조치의-근거)

### 1-5. 앱이나 리스너가 없으면 실패하나요?

> “정상 상태에서는 앱 프로세스의 PID가 TCP 15034를 소유하는지 확인합니다. 앱을 띄우기 전에는 프로세스 검사에서, 앱을 켜 둔 채 15035를 검사한 임시 시험에서는 포트 검사에서 각각 종료 코드 1이 나왔습니다.”

**보여 줄 것** — 시연 4단계의 정상 리스너 출력과 6단계의 실패 출력을 비교한다. 아래는 포트 불일치 시험이다.

```text
Process agent-app-linux-x86 [OK] (candidate PIDs: 1054 1056)
[FAIL] No TCP 15035 listener owned by the app.
Monitor exit: 1
[OK] No healthy log line on port failure.
```

**꼬리 질문** — 15035는 임시 복사본의 검사 포트다. 실제 앱은 15034에서 계속 실행 중이었다. [미기동 원본](evidence/12-original-key-path-mismatch.txt) · [리스너 실패 원본](evidence/14-peer-demo-rehearsal.txt)

### 1-6. 정해진 형식으로 로그를 이어 쓰나요?

> “`monitor.log`에 시각, 실제 리스너 PID, CPU, 메모리, 디스크를 한 줄로 기록했습니다. `tail`에서 앞선 줄과 새 줄이 같이 남은 것을 확인할 수 있습니다.”

**보여 줄 명령어** — `agent-admin`에서 `tail -n 3 /var/log/agent-app/monitor.log`를 실행한다. 아래 두 줄은 12월 11일 리허설의 실제 샘플이다.

```text
[2026-12-11 16:34:05] PID:1056 CPU:22.8% MEM:10.5% DISK_USED:22%
[2026-12-11 16:35:03] PID:1056 CPU:37.7% MEM:23.6% DISK_USED:22%
```

**꼬리 질문** — PID는 `ss`에서 확인한 앱의 리스너 PID를 뜻한다. [실제 누적 로그](evidence/14-peer-demo-rehearsal.txt)

### 1-7. cron이 실제로 자동 실행됐나요?

> “`agent-admin`의 `crontab -l`에서 매분 실행을 확인했습니다. 이후 수동 실행 없이 기다렸고, 301줄이 302줄로 늘면서 16:35:03의 새 샘플이 추가됐습니다.”

**보여 줄 것** — 시연 5단계에서 `crontab -l`, `systemctl is-active cron.service`, 대기 전후 `wc -l`과 `tail -n 1`을 차례로 보여 준다.

```text
Before  2026-12-11 16:34:05 KST | lines: 301
After   2026-12-11 16:35:06 KST | lines: 302
[2026-12-11 16:35:03] PID:1056 CPU:37.7% MEM:23.6% DISK_USED:22%
[OK] New record arrived while waiting for cron.
```

**꼬리 질문** — 등록은 `crontab -l`로, 실행 결과는 대기 중 추가된 행으로 증명한다. 평가 당일 실행한다면 화면에 찍힌 실제 줄 수와 타임스탬프를 읽으면 된다. [리허설 원본](evidence/14-peer-demo-rehearsal.txt)

### 1-8. 10MB·10개 크기 제한이 작동하나요?

> “10 MiB로 만든 임시 로그에 다음 줄을 추가했더니 기존 파일이 `monitor.1.log`로 옮겨졌습니다. 첫 회전본은 10,485,760바이트였고, 새 활성 파일을 포함해 총 10개였습니다.”

**보여 줄 것** — 시연 6단계에서 `truncate -s 10485760`으로 만든 임시 로그와 회전 결과를 보여 준다.

```text
[OK] 10 log files, newest rotation 10485760 bytes, active 65 bytes.
```

**꼬리 질문** — 활성 파일 1개와 번호 회전본 9개를 합쳐 총 10개다. 10 MiB는 `10 × 1024 × 1024`바이트다. [회전 결과 원본](evidence/14-peer-demo-rehearsal.txt)

## 항목 2 구현 설명

### 2-1. 프로세스와 포트를 왜 둘 다 보나요?

> “`ps`로 관제 계정의 프로세스를 찾고 `/proc/<PID>/exe`로 앱 실행 파일을 확인합니다. `ss`로 15034 리스너의 소유 PID를 읽어 앞에서 찾은 앱 PID인지 대조합니다.”

**붙여 말하기** — 프로세스 기동 중에 바인딩에 실패할 수 있다. 포트를 열고 있는 다른 프로세스도 있을 수 있다. 이번 출력은 후보 `1054 1056` 중 실제 리스너가 `1056`인 경우였다. [수동 관제 원본](evidence/14-peer-demo-rehearsal.txt)

### 2-2. CPU·MEM·DISK를 어떻게 계산했나요?

> “CPU는 `/proc/stat` 누적 카운터를 1초 간격으로 두 번 읽어서 사용한 비율을 계산했습니다. 메모리는 전체 RAM에서 사용 가능 메모리를 뺀 비율, 디스크는 `df -P /`의 루트 파일시스템 사용률입니다.”

**붙여 말하기** — 카운터 자체는 부팅 후 누적 수치라 **두 번의 차이**를 본다. 로그의 시각과 필드명을 고정해 `report.sh`가 줄마다 같은 위치에서 수치를 찾아 집계한다. [측정 코드](../monitor.sh) · [실측 출력](evidence/09-cron-and-active-monitor.txt)

### 2-3. 누가 파일을 소유하고 누가 실행하나요?

> “`monitor.sh`는 `agent-dev:agent-core 0750`입니다. 개발자는 소유자 권한 7로 내용을 수정할 수 있습니다. `agent-admin`은 core 그룹 권한 5로 읽고 실행하고, 파일 쓰기는 거부됩니다. cron도 `agent-admin` 계정에 등록했으니 실행자는 admin입니다.”

숫자는 **읽기 4 + 쓰기 2 + 실행 1**로 읽는다. `750`의 7은 dev의 읽기·쓰기·실행, 5는 core의 읽기·실행, 0은 기타 사용자의 권한 없음이다. `agent-admin`은 `id`에 `agent-core`가 있으므로 5의 권한을 사용한다.

**평가자에게 보여 줄 순서**

| 먼저 볼 것 | 실제 출력과 읽는 법 |
| --- | --- |
| `stat`의 소유와 권한 | `750 agent-dev:agent-core /home/agent-admin/agent-app/bin/monitor.sh`. 파일을 수정하는 소유자는 dev다. |
| admin SSH에서 `id`와 접근 시험 | `uid=1001(agent-admin)`, `1002(agent-core)`. `test -r "$monitor" && test -x "$monitor" && test ! -w "$monitor"` 통과. |
| dev·QA의 접근 시험 | dev는 파일 수정·실행 허용. QA는 파일 읽기·수정·실행이 모두 거부됨. |
| admin SSH에서 `crontab -l`과 로그의 `stat` | admin의 매분 작업 등록, `660 agent-admin:agent-core /var/log/agent-app/monitor.log`. |

```text
750 agent-dev:agent-core /home/agent-admin/agent-app/bin/monitor.sh
660 agent-admin:agent-core /var/log/agent-app/monitor.log
[OK] agent-admin can read and execute monitor.sh. File write is denied.
[OK] agent-dev can edit and execute monitor.sh. Directory entry write is denied.
[OK] agent-test cannot read, write or execute monitor.sh.
```

**꼬리 질문 — “파일은 왜 dev 소유인데 기록은 admin 소유예요?”** 파일을 누가 수정할 수 있는지는 파일의 소유권이 결정한다. 누가 실행했는지는 그 프로세스를 시작한 계정에 따라 결정된다. admin의 cron이 측정 파일을 만들었으므로 로그 소유자는 admin, 그룹은 로그 디렉터리에서 상속받은 core다.

**꼬리 질문 — “cron이 sudo로 도나요?”** cron의 실제 실행 계정은 admin이다. 스크립트 안의 `sudo -n /usr/sbin/ufw status`만 조회를 위임했다. `sudo -n -l`에 이 명령만 표시된다. [세 계정 권한 검사 원본](evidence/15-monitor-ownership-and-runner.txt) · [자동 누적 원본](evidence/14-peer-demo-rehearsal.txt) · [2-3 상세 근거](peer-review-rubric.md#2-3-소유자와-실행자를-어떤-그룹권한으로-구분했나요)

### 2-4. 로그 회전은 어느 순간 시작하나요?

> “`stat`으로 현재 파일 크기를 읽고 다음 행과 줄바꿈의 길이를 더합니다. 10 MiB를 넘기면 오래된 9번을 정리하고, 큰 번호부터 옮겨서 현재 파일을 1번에 보냅니다. 같은 잠금 안에서 새 파일에 기록합니다.”

**붙여 말하기** — 번호가 큰 것부터 한 칸씩 옮기면, 아직 보존해야 할 작은 번호의 파일을 먼저 덮어쓰는 상황을 피한다. 크기 확인부터 쓰기까지 `flock` 배타 잠금을 사용한다. [코드와 회전 결과](../monitor.sh) · [검증 원본](evidence/10-bonus-and-failure-tests.txt)

## 항목 3 보안과 운영

### 3-1. SSH 포트와 root 제한은 무슨 도움이 되나요?

> “포트를 바꾸면 기본 22번을 향하는 자동 접근 시도를 줄입니다. 공개키 요구와 root 원격 로그인 차단으로 로그인 경로를 제어했습니다. 로그인 후 필요한 작업만 일반 계정의 sudo로 위임했습니다.”

**이어 보여 줄 것** — `sshd -T`의 `permitrootlogin no`·`pubkeyauthentication yes`와 실제 root SSH 거부. 포트를 광범위하게 조회하는 상대라면 다른 TCP 포트도 찾을 수 있다. [SSH 유효 설정](evidence/02-firewall-and-listeners.txt) · [위임 정책](../agent-lab.sudoers)

### 3-2. QA 권한을 왜 공유 폴더로 제한했나요?

> “QA가 해야 할 일은 업로드 테스트라 공유 폴더 권한을 줬습니다. 키와 운영 로그는 admin·dev의 업무에 필요해서 core로 한정했습니다. QA 계정으로 키·로그 접근을 시도했을 때 거부됨을 확인했습니다.”

**이어 보여 줄 것** — 시연 2단계의 `[OK] QA denied`와 `getfacl`의 두 그룹 이름. 이름을 아는 공유 경로까지 통과할 수 있도록 홈에는 `--x`를 별도로 적용했다. [QA 결과](evidence/06-qa-access.txt)

### 3-3. 왜 경고가 떠도 기록하나요?

> “부하가 높아진 시점의 수치를 남겨야 전후 상황을 비교할 수 있습니다. 앱은 계속 리슨하므로 CPU·메모리·디스크나 UFW 이상은 경고 후 기록합니다. 앱이나 그 앱의 포트를 확인하지 못하면 1로 종료합니다.”

**이어 보여 줄 것** — 실제 수동 실행에서 CPU 42.4%, MEM 17.3% 경고 뒤 `[INFO] Log appended`가 나왔다. 별도 실행에서는 `UFW is inactive`가 나와도 기록했다. [자원 경고](evidence/09-cron-and-active-monitor.txt) · [UFW 경고](evidence/08-boot-and-inactive-warning.txt)

### 3-4. 왜 로그에 >>를 사용했나요?

> “`>`는 기존 내용을 비우고 씁니다. `>>`는 파일 끝에 추가하므로 1분 전 기록을 유지할 수 있습니다. 관제 로그는 시간이 지날수록 샘플이 쌓여야 해서 `>>`를 사용했습니다.”

**이어 보여 줄 것** — `monitor.sh`의 `printf '%s\n' "$record" >> "$log_file"`와 여러 시각이 남은 `tail` 출력. `2>&1`은 cron 콘솔에서 표준 오류와 표준 출력을 함께 보내는 별도의 동작이다. [기록 코드](../monitor.sh) · [누적 증거](evidence/14-peer-demo-rehearsal.txt)

## 항목 4 응용

이 항목은 평가용 상황 질문이다. 아래 답은 문제를 받았을 때의 운영 판단 순서다.

### 4-1. 대상을 Nginx로 바꾸면 무엇을 고치나요?

> “Nginx가 실행 중인지 보고, 포트는 실제 웹 설정에 맞춰 80이나 443을 확인합니다. 요청은 접근 로그, 실패 원인은 오류 로그에서 봅니다. 관제 결과는 따로 저장하고, 평소 부하와 HTTP 오류율·응답시간에 맞춰 경고 기준을 정합니다.”

**생각할 순서** — Nginx가 켜졌나 → 어떤 포트를 열었나 → 어떤 로그를 보나 → 언제 경고하나. [확인 명령 예시](peer-review-rubric.md#4-1-대상이-nginx-웹-서버라면-프로세스포트로그임계값을-어떻게-바꾸나요)

### 4-2. 프로세스는 떠 있는데 외부에서 접속이 안 되면요?

> “서버 안에서 `ss`로 리스너가 있는지, 주소와 포트가 맞는지, 그 소켓이 앱 소유인지 먼저 봅니다. 리스너가 없거나 소유자가 다르면 앱 로그, 초기화 오류와 포트 충돌을 확인합니다. 로컬에서 응답하면 UFW와 VM 포워딩을 확인합니다.”

**이어 보여 줄 것** — 임시 시험에서 `Process [OK]` 뒤 `No TCP 15035 listener`가 나온 장면을 예시로 든다. [실제 실패 로그](evidence/10-bonus-and-failure-tests.txt)

### 4-3. 로그 때문에 디스크가 차기 시작하면요?

> “먼저 `df -h`와 `df -i`로 어느 파일시스템의 공간이나 inode가 부족한지 봅니다. `du`로 큰 로그를 확인하고 최근 장애 증거를 보존한 뒤 처리 가능한 회전분부터 정리합니다. 장기적으로는 급증 원인을 해결하고 파일별 용량·보존 기간·경보를 잡습니다.”

**생각할 순서** — 사용량 확인 → 증거 보존 → 안전한 공간 확보 → 증가 원인 해결. 열린 삭제 파일이 의심될 때 운영 계정에서 `lsof +L1`로 확인할 수 있다. [상세 시나리오](peer-review-rubric.md#항목-4-응용과-장애-대응)

## 항목 5 보너스

### 5. 무엇을 더 구현했고 어떻게 검증했나요?

> “`report.sh`로 CPU·MEM·디스크의 평균, 최대·최소와 시각, 건수를 계산했습니다. 두 시각을 넘기면 해당 구간만 집계합니다. 로그 보존은 7일 된 임시 로그를 압축하고 30일 된 임시 아카이브를 삭제하는 것까지 검증했습니다.”

**보여 줄 것** — 시연 6단계에서 실제 리포트의 `Samples: 302`와 별도 날짜 시험의 `Compressed: 1, deleted: 1`을 보여 준다. 302는 저장된 리허설 숫자이며, 현재 로그로 다시 실행하면 건수가 달라질 수 있다.

```text
Samples: 302
[INFO] Compressed: 1, deleted: 1
[OK] Recent file kept, gzip content verified, expired archive removed.
```

[실제 통계와 임시 보존 결과](evidence/14-peer-demo-rehearsal.txt) · [기간 필터와 날짜 경계 상세 로그](evidence/10-bonus-and-failure-tests.txt)
