# 카로그 · 내 차 관리 (CarLog)

차량 소모품 교체 내역, 주유·실연비, 다음 교체 시기를 한 곳에서 관리하는 개인용 차량 관리 웹앱입니다.

- 단일 HTML 파일(`index.html`)로 동작하며, 설치나 빌드가 필요 없습니다.
- 이메일로 로그인하면 기록이 서버(Supabase)에 저장되어 여러 기기에서 같이 볼 수 있습니다. 브라우저에도 사본을 둬서 오프라인에서도 볼 수 있습니다.
- 서버 설정을 하지 않으면 예전처럼 브라우저 로컬 저장소(localStorage)에만 저장됩니다.
- JSON 백업/복원을 지원합니다.

웹에서 열기: https://heejinki.github.io/my-car-care/

## 서버 저장 설정 (Supabase)

1. [supabase.com](https://supabase.com)에서 프로젝트를 만듭니다 (무료 플랜으로 충분).
2. SQL Editor 에서 [`supabase/schema.sql`](supabase/schema.sql)을 실행합니다. 본인 행만 읽고 쓰도록 RLS가 걸린 테이블 `carlog_states` 하나가 생깁니다.
3. Authentication > URL Configuration 에서 **Site URL**을 `https://heejinki.github.io/my-car-care/` 로 바꾸고, 로컬에서도 쓰려면 Redirect URLs 에 로컬 주소를 추가합니다.
   - Redirect URLs 에 `https://heejinki.github.io/my-car-care/` 를 꼭 넣어 두세요 (로컬은 예: `http://localhost:8765/`).
4. **메일 링크를 어느 브라우저에서 열어도 로그인되게** Authentication > Emails > Templates 에서 **Magic Link** 와 **Confirm signup** 두 템플릿의 링크를 아래로 바꿉니다 (SMTP·플랜은 그대로).
   ```html
   <a href="{{ .RedirectTo }}?token_hash={{ .TokenHash }}&type=email">카로그에 로그인</a>
   ```
   링크가 Supabase 를 거치지 않고 앱으로 바로 와서, 앱이 `verifyOtp` 로 로그인합니다. 메일 보안 검사기가 링크를 미리 열어도 토큰이 소모되지 않습니다. 템플릿을 바꾸기 전 메일의 예전 링크도 계속 동작합니다.
5. Project Settings > API 의 **Project URL** 과 **anon public key**를 `index.html` 상단 `window.CARLOG_CONFIG` 에 넣습니다. anon key는 공개용 키라 저장소에 올려도 됩니다 (데이터는 RLS로 보호).
6. 앱의 설정 > 서버 저장에서 이메일로 로그인합니다. 이 기기 기록이 있고 서버가 비어 있으면 자동으로 올라갑니다. 기존 JSON 백업은 로그인 후 **JSON 불러오기**로 올리면 됩니다.
7. 여러 사람이 함께 쓸 수 있습니다. 로그인한 계정마다 기록이 따로 저장되고, 다른 사람의 기록은 볼 수 없습니다(RLS). 같은 기기에서 로그아웃하면 그 기기의 기록 사본도 지워집니다.
   - 혼자만 쓰려면 Authentication > Sign In / Providers > Email 에서 새 가입을 끄면 됩니다.
   - Supabase 기본 메일 발송은 시간당 몇 통으로 제한됩니다. 사용자가 많아지면 Authentication > Emails > SMTP Settings 에서 Resend 같은 메일 서비스를 연결하세요.
