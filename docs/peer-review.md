# 동료평가 개념 설명과 예시 문답

실습은 **역할별 SSH 접속 → 파일 권한 설정 → 원본 앱 실행 → 상태 수집 → cron 기록 → 보존** 순서로 진행했다. 평가에서는 설정의 이유와 확인 명령, 실제 관측값을 이어서 답하면 된다. [수행 내역서](mission-report.md) · [검증 로그](evidence/README.md)

실제 평가표의 항목 1~5와 일치하는 구두 답변·확인 명령은 [평가표 문항별 답변과 시연 가이드](peer-review-rubric.md)에 있다. 이 문서의 11문답은 보충 연습용이다.

## 1. SSH와 호스트 방화벽

**SSH 공개키 인증.** 서버 호스트 키는 접속 대상 서버의 신원을 확인하고, 사용자 키는 로그인할 계정의 신원을 증명한다. 실습에서는 게스트 콘솔에서 확인한 호스트 키로 접속 대상을 고정했다. 일반 계정마다 서로 다른 공개키를 등록했다.

**SSH 설정과 방화벽의 역할.** SSH를 20022에서 리슨하게 하면 기본 22번을 겨냥하는 자동 접속 시도가 줄어든다. `PermitRootLogin no`와 공개키 인증은 로그인 정책을 강제한다. UFW는 인바운드 패킷을 제어하며 실습에서는 TCP 20022·15034만 허용했다. 데몬이 실제로 포트를 열었는지는 `ss -ltnp`로, 방화벽 정책은 `ufw status verbose`로 확인한다. [OpenSSH 매뉴얼](https://man.openbsd.org/sshd_config) · [Ubuntu 방화벽 문서](https://ubuntu.com/server/docs/how-to/security/firewalls/)

### Q1. SSH 포트를 바꾸면 보안 설정이 끝나나요?

포트 변경은 기본 22번을 겨냥하는 자동 시도를 줄입니다. 저는 공개키 인증, root 원격 로그인 차단, UFW 허용 목록을 함께 적용했습니다. `sshd -T`에서 `port 20022`와 `permitrootlogin no`를 확인했고, 실제 root 접속 시도에서도 종료 코드 255가 나왔습니다. [증적](evidence/02-firewall-and-listeners.txt)

### Q2. SSH 접근을 잃지 않고 포트를 어떻게 바꿨나요?

기존 세션을 유지한 상태에서 `sshd -t`로 문법을 검사하고, `sshd -T`로 유효 설정을 확인한 후 서비스를 reload했습니다. 다른 터미널에서 20022로 일반 계정 접속에 성공한 뒤 그 세션에서 UFW를 활성화하고 다시 확인했습니다. 상위 방화벽이나 포트 포워딩이 있다면 새 포트가 게스트까지 도달해야 합니다.

### Q3. 방화벽에 15034를 허용했는데도 연결이 실패하면 무엇부터 확인하나요?

`ss -ltnp`로 15034가 실제로 리슨 중인지, 리스너가 원본 앱 소유인지 확인합니다. 리슨 중이면 바인딩 주소, 게스트 UFW 규칙, VM 포워딩을 순서대로 확인합니다. 이번 앱의 `0.0.0.0:15034`는 게스트의 모든 IPv4 인터페이스에서 연결을 수신하는 상태입니다. [실제 리스너](evidence/08-boot-and-inactive-warning.txt)

## 2. 계정, 그룹과 ACL

**역할 기반 접근 제어.** UID로 실행자를 구분하고 보조 그룹으로 파일 공유 범위를 정했다. `agent-common`은 admin·dev·test의 업로드 협업에, `agent-core`는 admin·dev의 키·로그·실행 파일 접근에 사용했다.

| 설정 | 의미 | 실습 적용 |
| --- | --- | --- |
| 파일 `r/w/x` | 읽기·내용 수정·실행 | `0750`은 소유자 rwx, 그룹 r-x, 기타 사용자 --- |
| 디렉터리 `r/w/x` | 목록·항목 생성/삭제·경로 통과 | 홈의 `--x` ACL로 경로를 아는 그룹 사용자가 하위 공유 폴더까지 이동 |
| 디렉터리 setgid | 새 항목의 그룹 상속 | QA가 만든 업로드 파일도 `agent-common` 그룹 |
| 접근 ACL과 기본 ACL | 현재 항목의 접근 제어와 신규 항목의 권한 상속 | 홈에 접근 ACL, 공유·보호 폴더에 기본 ACL |
| ACL mask | 소유 그룹과 이름을 지정한 사용자·그룹 ACL 항목의 유효 권한 상한 | `getfacl`의 `mask::` 및 `#effective:`로 확인 |

`2770`은 setgid와 소유자·그룹의 디렉터리 읽기·쓰기·통과 권한을 결합한다. 새 파일에 실행권이 생기는지는 파일 생성 시 요청한 권한에도 좌우된다. 협업 테스트에서 QA가 만든 업로드 파일은 `0660`이었다. [Linux setfacl 매뉴얼](https://man7.org/linux/man-pages/man1/setfacl.1.html) · [권한 증적](evidence/05-admin-ownership-and-acl.txt)

### Q4. upload_files 하나를 2770으로 설정하면 공유가 되나요?

상위 디렉터리를 통과할 수 있어야 하고, 새로 만든 파일의 그룹에도 쓰기 권한이 필요합니다. 저는 admin 홈을 지나갈 수 있도록 `agent-common:--x`를 부여하고, 업로드 디렉터리에 setgid와 기본 ACL을 적용했습니다. QA가 쓴 문장을 dev가 읽고 같은 파일에 추가해 검증했습니다. [QA](evidence/06-qa-access.txt) · [dev](evidence/07-developer-access.txt)

### Q5. agent-admin은 개발자 소유의 monitor.sh를 어떻게 실행하나요?

`agent-dev:agent-core` 소유와 `0750`을 적용했습니다. 개발자의 `7`은 읽기·수정·실행, 그룹의 `5`는 읽기·실행입니다. `agent-admin`은 agent-core에 속해 실행할 수 있습니다. `agent-test`에는 이 스크립트를 실행할 권한이 없습니다. [스크립트 배치 증적](evidence/04-developer-install.txt)

### Q6. cron 실행자에게 sudo를 어디까지 허용했나요?

`agent-admin`에는 인수가 `status`로 고정된 `/usr/sbin/ufw status`만 비대화식으로 허용했습니다. 앱과 관제, 로그 기록·압축은 UID 1001에서 실행합니다. `sudo -n -l`로 허용 목록을 보고 임의 sudo 명령이 거부되는 것도 확인했습니다. [실제 허용 범위](evidence/12-original-key-path-mismatch.txt)

## 3. 실행 환경과 상태 점검

**환경 변수.** SSH 세션과 cron은 실행 환경이 다를 수 있다. 공통 경로와 포트를 `/etc/agent-app.env`에서 읽으면 실행 위치와 계정 로그인 설정에 좌우되는 부분이 줄어든다. `source`는 현재 셸의 설정을 읽고 `export`는 앱과 같은 자식 프로세스에도 전달한다. `ss`와 부팅 출력으로 설정이 실제 동작에 이어졌는지 검증한다.

**프로세스와 포트.** 프로세스가 떠 있는 상태에서도 바인딩 오류가 날 수 있고, 검사 대상 포트를 별도 프로세스가 열 수도 있다. 모니터는 `agent-admin` 프로세스의 실행 파일을 대조한 뒤 15034 리스너의 소유 PID가 그 후보에 포함되는지 확인한다. 실습에서는 후보 PID 2658·2660 중 실제 소켓을 소유한 2660을 기록했다. [수동 실행](evidence/09-cron-and-active-monitor.txt)

| 지표 | 계산 | 해석 |
| --- | --- | --- |
| CPU | `/proc/stat` 두 시점의 전체 차이와 유휴 차이를 이용해 `100 × (전체차이 - 유휴차이) / 전체차이` | 1초 동안의 VM 전체 CPU 사용률. 유휴에는 idle과 iowait를 포함 |
| MEM | `100 × (MemTotal - MemAvailable) / MemTotal` | 회수 가능한 캐시 등을 고려한 가용 메모리 기반 사용률 |
| DISK_USED | `df -P /`의 `Use%` | 루트 파일시스템의 저장 공간 사용률 |

CPU는 20%, 메모리는 10%, 디스크는 80%를 **초과**하면 경고한다. 예를 들어 디스크가 정확히 80%면 해당 경고가 없고, 81%면 경고와 기록이 함께 나온다. [Linux 커널 /proc 문서](https://docs.kernel.org/filesystems/proc.html) · [경계값 증적](evidence/10-bonus-and-failure-tests.txt)

### Q7. 명세와 원본 앱의 키 경로 차이를 어떻게 해결했나요?

`AGENT_KEY_PATH`의 미션 값은 `api_keys/t_secret.key`의 전체 경로입니다. 바이너리는 `api_keys` 디렉터리 값을 받고 `secret.key`를 열었습니다. 실행 래퍼에서 이 앱의 환경에만 디렉터리를 전달하고 `secret.key` 링크가 동일한 `t_secret.key`를 가리키게 했습니다. 해시가 제공 원본과 일치하며 Boot Sequence가 5단계 모두 `[OK]`를 출력했습니다. [부팅 증적](evidence/08-boot-and-inactive-warning.txt)

### Q8. 언제 exit 1을 하고, 언제 수집을 계속하나요?

앱 프로세스가 없거나 그 앱이 TCP 15034를 리슨하지 않으면 `exit 1`로 종료하고 정상 상태 로그를 추가하지 않습니다. UFW 비활성이나 사용률 임계값 초과는 `[WARNING]`을 출력하고 기록을 계속합니다. 실제로 CPU 42.4%, MEM 17.3%에서 경고와 로그 추가를 확인했습니다. [활성 UFW 상태에서 실행](evidence/09-cron-and-active-monitor.txt)

## 4. cron, 리포트와 로그 보존

**cron 시간표.** 사용자 crontab 앞의 다섯 필드는 분, 시, 일, 월, 요일이다. `* * * * *`는 매분, `17 3 * * *`는 매일 03:17이다. cron은 SSH 로그인 셸의 환경에 기대지 않도록 절대경로를 사용하고 스크립트가 공통 환경 파일을 읽게 했다.

**회전과 보존.** 용량 기반 회전은 현재 로그에 한 줄을 더해 10 MiB를 넘기기 전에 파일을 넘기며 현재 파일을 포함해 최대 10개를 유지한다. 시간 기반 보존은 7일 이상 수정되지 않은 `*.log`를 압축하고, 아카이브 생성 시점부터 30일이 지난 `*.gz`를 삭제한다. 사용량이 빠르게 늘면 크기 회전의 개수 한도가 먼저 적용될 수 있다.

**동시 실행.** 파일 잠금인 `flock`으로 같은 로그의 추가·회전·아카이브 이동을 한 번에 한 프로세스씩 진행한다. 리포트는 공유 잠금으로 읽는다. 압축 파일의 무결성과 게시를 확인한 뒤 원본 로그를 삭제한다. [경계값 및 보존 테스트](evidence/10-bonus-and-failure-tests.txt)

### Q9. crontab 등록이 아니라 자동 실행을 어떻게 증명했나요?

`crontab -l`로 매분 실행을 확인하고, `systemctl is-active cron.service`로 데몬이 활성 상태인지 봤습니다. 수동 실행 없이 18:18:27 KST의 2줄이 18:19:07 KST에 3줄이 됐습니다. 새 줄의 시각은 18:19:03 KST였습니다. [등록과 신규 로그](evidence/09-cron-and-active-monitor.txt)

### Q10. 기간 리포트와 보존 작업의 대상은 각각 무엇인가요?

`report.sh`는 현재 `monitor.log`에서 시작과 종료를 모두 포함하는 구간을 읽고 세 지표의 평균·최대·최소·건수와 극값 시각을 보여 줍니다. `retain-logs.sh`는 오래된 `*.log`를 압축하고 오래된 아카이브 `*.gz`를 삭제합니다. 실제 로그로 리포트를 돌렸고 임시 파일로 7일과 30일 경계를 검증했습니다. [실제 리포트](evidence/11-live-report-and-retention.txt) · [보존 테스트](evidence/10-bonus-and-failure-tests.txt)

### Q11. 다음 분에 로그가 늘지 않으면 어떻게 진단하나요?

앱 프로세스와 15034 리스너부터 확인하고 `agent-admin`으로 모니터를 직접 실행해 오류를 읽습니다. 이어서 cron 서비스, 사용자 crontab, 스크립트 실행권, 로그 폴더 쓰기권을 확인합니다. 시스템 저널 조회 권한이 있는 운영 계정에서는 `journalctl -t agent-app-monitor`로 예약 작업의 출력도 확인할 수 있습니다.
