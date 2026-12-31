# 카로그 · 내 차 관리

[카로그 열기](https://heejinki.github.io/my-car-care/)

차량 정비와 주유 기록을 관리하는 개인용 웹앱입니다. 페이지를 열거나 새로고침할 때 네 자리 비밀번호로 잠금을 해제합니다. 이메일 인증은 필요하지 않습니다.

비밀번호는 Supabase에서 확인합니다. 연속 5회 실패하면 5분간 잠깁니다. 서버가 발급하는 임시 접근 키는 페이지 메모리에만 남으며 최대 12시간 유효합니다. 잠금 해제에는 인터넷 연결이 필요합니다. 사용 중에는 브라우저에 로컬 사본을 보관하므로 신뢰하는 기기에서 사용하세요.

## 서버 구성

기존 carlog_states 행과 RLS를 유지합니다. 기존 공개 조회 및 저장 함수는 외부에서 호출할 수 없는 carlog_private 스키마로 이동했습니다. 공개 호출은 carlog_unlock, carlog_read_locked, carlog_write_locked 세 가지입니다. 이전 버전의 공개 접근 SQL을 다시 실행하지 마세요.

기존 개인 모드 DB의 전환 스크립트는 supabase/personal-mode.sql에 있습니다. 운영 DB에는 이미 적용했습니다. 비밀번호나 실제 검증값을 저장소에 넣지 마세요.

## 검증

`node --test tests/personal-sync.test.cjs`
