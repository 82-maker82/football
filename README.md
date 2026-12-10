# ⚽ 언제 축구할까? v0.7 — 친구 공유 배포용

GitHub에 소스 저장 → Netlify에서 웹앱 배포 → Supabase에 친구들의 모임과 일정 저장.

## 1. Supabase 만들기

1. https://supabase.com/dashboard 에서 로그인하고 New project를 선택합니다. 새 전용 프로젝트를 사용하세요.
2. SQL Editor → New query에서 `supabase/setup.sql` 파일 내용을 전부 복사하여 붙여넣고 Run을 누릅니다. 기존 데이터 삭제 없이 재실행할 수 있습니다.
3. 프로젝트의 Connect 또는 Settings → API Keys에서 Project URL(`https://...supabase.co`)과 Publishable key(`sb_publishable_...`)를 확인합니다. 기존 anon key도 지원합니다.
4. `site/config.js`의 빈 따옴표 안에 각각 URL과 공개 키를 넣어 저장합니다. **secret key, service_role key, 데이터베이스 비밀번호는 절대 넣지 마세요.**

## 2. GitHub 저장소에 올리기

1. https://github.com/new 에서 새 저장소 `when-football`을 만듭니다. Private 권장(앱 공개 여부와는 별개입니다).
2. 저장소의 Add file → Upload files (빈 저장소에서는 uploading an existing file 링크)에서 압축을 푼 폴더 안의 `site`, `supabase`, `netlify.toml`, `README.md`를 업로드합니다. 폴더 구조가 유지되었는지 확인하고 Commit changes를 누릅니다.
3. 저장소 최상위에 `netlify.toml`이 있고 `site/index.html`, `site/config.js`가 있는지 확인하세요. ZIP 자체는 업로드하지 마세요.

## 3. Netlify 배포

1. https://app.netlify.com/ 에 로그인합니다.
2. Add new project → Import a Git repository → GitHub → 위 저장소를 선택합니다.
3. 브랜치 main, Base directory 비움, Build command 비움, Publish directory `site`로 설정합니다. `netlify.toml`에서도 publish directory를 지정합니다.
4. Deploy 후 발급된 `https://...netlify.app` 주소를 친구에게 보냅니다. 필요한 경우 프로젝트 접근 설정에서 사이트를 공개합니다.
5. 이후 GitHub에 변경 사항을 커밋하면 Netlify가 새 버전을 배포합니다.

## 4. 두 기기에서 확인하기

- 기기 A: 별명 A로 모임 생성, 비밀번호 설정, 날짜와 시간 선택 → 저장.
- 기기 B: 같은 사이트에서 활성 모임 선택, 별명 B와 모임 비밀번호 입력 → 기기 A의 일정 확인 → 내 일정 저장.
- 기기 A: 새로고침 또는 약 10초 후 기기 B의 일정 확인. 동일 시간에 2명 표시되는지 확인.
- 같은 기기에서도 '다른 사람으로 참여' 버튼으로 별명을 바꾸어 독립적으로 저장할 수 있습니다.
- 기존 별명은 동일 브라우저와 동일 사이트 주소에서 저장된 참여 토큰을 이용해 다시 참여할 수 있습니다. 다른 기기나 브라우저 저장 정보 삭제 후에는 동일 별명 복구 기능이 없습니다. 같은 별명을 새 기기에서 무단으로 인수하지 못하도록 제한했습니다.
- 모임을 생성한 사람이 비밀번호 변경 및 종료를 할 수 있습니다. 기존 참여자의 토큰은 비밀번호 변경으로 폐기되지 않습니다.

## 주의사항 및 현재 범위

- 기존 로컬 HTML의 모임/일정은 새 Supabase에 자동으로 옮겨지지 않습니다. 기존 HTML과 브라우저 데이터를 보관하고 공유 앱에서 모임을 다시 만들고 일정을 등록하세요.
- HTTPS에서 설정이 비어 있으면 공유 설정 필요 메시지를 표시하며 로컬 저장으로 몰래 전환하지 않습니다. 로컬 HTML은 체험 모드입니다.
- 모임 이름과 참여 인원은 비밀번호 입력 전 공개됩니다. 실제 이름, 학교/학급, 연락처, 주소 등 개인정보를 입력하지 말고 별명을 사용하세요. 모임에는 8자 이상의 추측하기 어려운 비밀번호를 권장합니다.
- DB의 비밀번호와 참여 토큰은 해시 저장되며, 직접 테이블 접근은 차단하고 승인된 RPC만 실행합니다. 사용자 인증, 계정 복구, 로그인 시도 제한/스팸 방지, 개인정보 삭제 기능은 아직 없습니다. 어린이 소규모 지인 테스트용이며 불특정 다수 공개 운영 전에는 보완해야 합니다.
- 실제 Supabase 프로젝트와 Netlify 계정에 아직 연결하지 않았습니다. SQL의 실제 실행 및 다른 기기 간 통합 테스트는 배포 후 직접 확인해야 합니다.
