# SSH 및 실행 검증 로그

Ubuntu 22.04.5 LTS x86_64 실습 VM에서 2026년 12월 8일 KST에 수집한 출력이다. `10-bonus-and-failure-tests.txt`의 회전·통계·시간 경계 입력은 격리된 임시 디렉터리에서 실행했다. [수행 내역서](../mission-report.md)

## 12월 11일 동료평가 리허설

- [시연 6단계 전체 출력](14-peer-demo-rehearsal.txt) — 일반 계정 SSH·UFW, 역할별 ACL, 원본 앱의 부팅 5단계, 수동 관제, cron의 301줄 → 302줄 증가, 임시 로그 시험과 종료 결과
- [README의 단계별 명령과 출력](../../README.md#실제-실행-출력)

## SSH와 방화벽

- [SSH로 초기 시스템 구성](01-setup-ssh.txt)
- [20022 리슨, SSH 적용값 및 UFW 허용 규칙](02-firewall-and-listeners.txt)
- [root 원격 로그인 거부](03-root-login-denied.txt)

## 계정과 권한

- [agent-dev 스크립트 설치 및 0750](04-developer-install.txt)
- [agent-admin 권한, 세 계정의 그룹, ACL 출력](05-admin-ownership-and-acl.txt)
- [agent-test 업로드와 보호 경로 접근 차단](06-qa-access.txt)
- [agent-dev 공유 파일 수정](07-developer-access.txt)
- [12월 11일 관제 파일 소유자·실행자와 세 계정 권한 재검증](15-monitor-ownership-and-runner.txt) — `stat`, `id`, 세 계정의 파일 접근 검사, admin의 `crontab -l`과 허용 sudo 조회

## 앱 실행과 관제

- [원본 앱 Boot Sequence와 활성화 전 UFW 경고](08-boot-and-inactive-warning.txt)
- [수동 관제, UFW 활성 확인 및 cron 자동 추가](09-cron-and-active-monitor.txt)
- [포트 실패, 크기 회전·임계값·통계·보존 검증](10-bonus-and-failure-tests.txt)
- [실제 리포트, 보존 실행, 최근 로그, 배포본 해시](11-live-report-and-retention.txt)
- [원본 앱의 디렉터리 경로 요구 확인](12-original-key-path-mismatch.txt)
- [원본 앱의 키 파일명 요구 확인](13-original-key-name-mismatch.txt)
