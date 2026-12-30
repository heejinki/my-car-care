# 카로그 · 내 차 관리 (CarLog)

차량 소모품 교체 내역, 주유·실연비, 다음 교체 시기를 관리하는 개인용 웹앱입니다.

- 이메일 로그인 없이 기존 개인 기록을 불러오고 Supabase에 자동 저장합니다.
- `kimhijin1@naver.com` 계정의 기존 `carlog_states` 행을 그대로 사용합니다. 데이터를 옮기거나 새 계정을 만들지 않습니다.
- JSON 백업/복원과 오프라인 사본을 지원합니다.
- 공개 주소를 아는 누구나 기록을 보고 수정할 수 있습니다. 개인 인증이 필요한 데이터에는 이 모드를 사용하지 마세요.

웹에서 열기: https://heejinki.github.io/my-car-care/

## 기존 앱을 개인 모드로 전환

1. 기존 앱에서 JSON 백업을 내보냅니다. 기존 기기에 서버에 못 올린 변경이 있으면 먼저 동기화하거나 별도로 백업합니다.
2. 기존 Supabase 프로젝트의 SQL Editor에서 [`supabase/personal-mode.sql`](supabase/personal-mode.sql)을 실행합니다.
3. SQL 실행이 성공한 다음 이 버전의 `index.html`을 GitHub Pages에 배포합니다.
4. 로그인하지 않은 새 브라우저에서 기존 차량·정비·주유 기록이 표시되는지 확인합니다.

SQL은 대상 이메일 계정과 기존 데이터가 있는지 검사하고, 없으면 전체 작업을 중단합니다. 기존 데이터를 변경하지 않으며 기존 테이블 RLS도 유지합니다. 공개 RPC 두 개를 통해 지정 계정의 행만 읽고 수정합니다. 클라이언트에 비밀번호나 service-role 키를 넣지 않습니다.

앱은 기존 로그인용 localStorage를 보존하고 별도 개인 모드 캐시를 사용합니다. 첫 서버 조회가 성공하기 전에는 편집을 막아 빈 기기 데이터로 기존 기록을 덮어쓰지 않습니다. 이전 로그인 버전의 미동기화 변경은 자동 업로드하지 않으므로 필요하면 백업 JSON으로 복원하세요.

다른 기기에서 기록이 변경되면 저장을 중단하고 로컬 변경을 보관합니다. 설정에서 JSON을 내보낸 뒤 **서버 기록 불러오기**를 선택할 수 있습니다. 오래된 백업을 불러오면 현재 기록을 대체하므로 복원 전 현재 기록도 백업하세요.

서버 설정이 없는 별도 설치에서는 브라우저 로컬 저장만 사용합니다. 새 Supabase 프로젝트에는 `schema.sql`로 테이블을 만든 뒤 대상 계정과 데이터를 먼저 준비해야 합니다.

## 개인 모드 공개 접근 중단

Supabase SQL Editor에서 다음을 실행하면 로그인 없는 읽기/쓰기가 중단됩니다. 기존 데이터는 그대로 남습니다.

```sql
revoke execute on function public.carlog_personal_read() from anon, authenticated;
revoke execute on function public.carlog_personal_write(jsonb, timestamptz) from anon, authenticated;
```

## 검증

`node --test tests/personal-sync.test.cjs`로 로그인 없는 초기 로딩, 초기 오류 시 쓰기 차단, 저장 실패/충돌 시 로컬 변경 보존 등을 검사합니다. 실제 Supabase SQL 적용 및 GitHub Pages 확인은 별도로 수행해야 합니다.
