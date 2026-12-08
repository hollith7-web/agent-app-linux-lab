# Agent App 상태 점검 실습

Ubuntu 22.04 LTS에서 일반 계정으로 SSH 접속해 원본 Agent 앱을 배포하고, Bash로 상태를 수집해 매분 기록하는 실습입니다. Windows의 로컬 Ubuntu 22.04.5 LTS x86_64 VM에서 실제 실행을 확인했습니다. 애플리케이션은 과제에서 제공한 `agent-app.zip`을 사용합니다.

- [미션 수행 내역서](docs/mission-report.md)
- [동료평가 개념 설명과 예시 문답 11개](docs/peer-review.md)
- [검증 로그 목록](docs/evidence/README.md)

## 파일

| 파일 | 용도 |
| --- | --- |
| `monitor.sh` | 앱 프로세스 및 리스너, UFW, 자원 지표, 누적 로그 및 크기 회전 |
| `report.sh` | 현재 `monitor.log`의 평균·최대·최소·건수, 선택 범위 |
| `retain-logs.sh` | 7일 경과 로그 압축, 30일 경과 아카이브 삭제 |
| `run-app.sh` | 원본 앱을 일반 계정으로 시작하고 파일 경로 설정을 앱에 맞게 전달 |
| `register-cron.sh` | `agent-admin` crontab의 관리 블록 등록 |
| `agent-lab-*`, `agent-app.env`, `sshd-agent-lab.conf` | 최초 운영 권한, SSH와 UFW, 디렉터리 및 환경 구성 |
| `docs/evidence/` | 실제 SSH 세션의 검증 출력 |

## 최초 준비

새 Ubuntu 22.04 실습 VM의 기존 운영 일반 계정으로 SSH 접속합니다. 그 계정의 제한된 관리 절차를 통해 `lab-operator`와 서비스 계정에 각자 사용할 공개키를 준비합니다. 실습 VM에서 `lab-operator`의 기본 또는 보조 그룹 이름은 `lab-operator`여야 합니다. `agent-admin.pub`, `agent-dev.pub`, `agent-test.pub`에는 해당 계정의 공개키 한 줄을 둡니다. 처음 배포할 때에만 기존 운영 일반 계정의 `sudo`를 사용하여 아래 파일을 설치합니다.

```bash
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

기존 SSH 세션에서 일반 계정 `lab-operator`로 접속하고 `sudo -n /usr/local/sbin/agent-lab-provision`을 실행합니다. 포트 전환 후 새 세션을 열어 `ssh -p 20022 lab-operator@서버주소`로 접속합니다. 실습 VM의 상위 방화벽이나 포트 포워딩을 사용 중이면 새 포트가 VM까지 도달할 수 있어야 합니다. SSH 검증 뒤 두 번째 세션에서 `sudo -n /usr/local/sbin/agent-lab-enable-firewall`을 실행합니다. `sudo -n /usr/local/sbin/agent-lab-network-evidence`가 실제 적용 상태를 보여 줍니다.

## SSH에서 개발 및 실행

개발자 키로 `agent-dev`에 스크립트 네 개를 복사한 뒤 아래를 실행합니다. 임시 파일을 생성하고 이름을 바꾸는 편집기는 상위 폴더 쓰기 권한이 필요하므로, 여기서는 이미 준비된 파일의 내용을 교체합니다.

```bash
for file in run-app.sh monitor.sh report.sh retain-logs.sh; do
  bash -n "$file" || exit 1
  cat "$file" > "/home/agent-admin/agent-app/bin/$file" || exit 1
done
stat -c '%a %U:%G %n' /home/agent-admin/agent-app/bin/monitor.sh
```

`agent-admin`에 원본 `agent-app-linux-x86` 또는 `agent-app-linux-arm64`와 `register-cron.sh`를 복사합니다. SSH 세션에서 환경 설정을 읽고 현재 아키텍처에 맞는 원본을 넣습니다. 앱 종료는 실행 세션에서 Ctrl+C를 사용합니다.

```bash
source /etc/agent-app.env
install -m 0750 "${AGENT_APP_BINARY##*/}" "$AGENT_APP_BINARY"
"$AGENT_HOME/bin/run-app.sh"
```

`/etc/agent-app.env`의 `AGENT_KEY_PATH`는 미션 명세의 `t_secret.key`를 가리킵니다. 제공 바이너리에만 디렉터리 경로를 넘깁니다. 바이너리가 요구하는 `secret.key`는 동일한 파일을 가리키는 상대 심볼릭 링크입니다.

두 번째 `agent-admin` SSH 세션에서 아래를 실행합니다.

```bash
source /etc/agent-app.env
"$AGENT_HOME/bin/monitor.sh"
bash ./register-cron.sh
wc -l "$AGENT_LOG_DIR/monitor.log"
# 1~2분 동안 monitor.sh를 수동 실행하지 않은 뒤 아래를 확인합니다.
wc -l "$AGENT_LOG_DIR/monitor.log"
tail -n 5 "$AGENT_LOG_DIR/monitor.log"
"$AGENT_HOME/bin/report.sh"
"$AGENT_HOME/bin/report.sh" '2026-12-08 18:00:00' '2026-12-08 19:00:00'
"$AGENT_HOME/bin/retain-logs.sh"
```

관리 권한은 `lab-operator`의 인수 없는 관리 명령 세 개, `agent-admin`의 `ufw status`에 한정했습니다. 부팅과 모니터링은 `agent-admin` UID로 실행합니다. 정기 보존은 VM 시간대 기준 매일 03:17에 같은 계정으로 동작합니다. `report.sh`는 현재 활성 로그를 읽고, 회전분과 압축 아카이브는 디스크에 남습니다.
