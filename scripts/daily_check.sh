#!/usr/bin/env bash
#
# daily_check.sh
#
# 매일 사이트 점검을 위해 아래 스크립트를 순서대로 실행하는 통합 스크립트다.
#   1) validate_posts.sh   - posts/ 글 규칙(파일명, frontmatter, 면책 문구) 검증
#   2) generate_sitemap.sh - sitemap.xml / robots.txt 생성
#   3) generate_jsonld.sh  - 글별 JSON-LD(구조화 데이터) 생성
#   4) JSON-LD 유효성 검증 - 3)에서 생성된 seo/jsonld/*.json 각각이
#      실제로 파싱 가능한 유효한 JSON인지 검증(python3 json 모듈 사용)
#   5) sitemap.xml 유효성 검증 - 2)에서 생성된 seo/sitemap.xml이
#      실제로 파싱 가능한 well-formed XML인지 검증(python3 xml.etree.ElementTree 사용)
#   6) JSON-LD 필수 필드 검증 - 3)에서 생성된 seo/jsonld/*.json 각각이
#      schema.org BlogPosting에 필요한 필수 필드(@context, @type, headline,
#      description, datePublished, url, author.name, publisher.name,
#      mainEntityOfPage.@id)를 모두 갖추고 값이 비어있지 않은지 검증
#      (python3 json 모듈 사용). "파싱 가능한 JSON"인지만 보는 4)와 달리,
#      실제로 필요한 필드가 채워져 있는지까지 확인한다.
#   7) 도메인 일관성 검증 - seo/sitemap.xml의 모든 <loc> 값과
#      seo/jsonld/*.json 각각의 url, mainEntityOfPage.@id 값, 그리고
#      seo/robots.txt의 "Sitemap: " 줄에 적힌 URL에서 스킴+호스트(예:
#      https://example.com) 부분만 추출해, 이 값들이 전부 하나의 동일한
#      도메인인지 검증한다(python3 xml.etree.ElementTree, json,
#      urllib.parse.urlsplit 사용). generate_sitemap.sh와 generate_jsonld.sh는
#      각각 BASE_URL을 독립적으로 하드코딩하고 있고 robots.txt도 별도로
#      수정될 수 있어, 어느 한쪽만 바꾸고 나머지를 깜빡하는 실수를 잡아내기
#      위한 단계다.
#   8) posts ↔ sitemap 글 목록 일치 검증 - posts/ 디렉터리의 실제 글
#      파일명(YYYY-MM-DD-슬러그.md)에서 추출한 슬러그 목록과, seo/sitemap.xml의
#      <loc>{BASE_URL}/posts/{슬러그}</loc> 항목(홈페이지 <loc> 제외)에서
#      추출한 슬러그 목록이 1:1로 일치하는지 검증한다(python3
#      xml.etree.ElementTree, re 사용). posts/에는 있는데 sitemap에 없거나,
#      sitemap에는 있는데 posts/에 없는 슬러그가 하나라도 있으면 실패 처리한다.
#   9) robots.txt 기본 구조 검증 - seo/robots.txt가 (a) 비어있지 않고
#      (b) "User-agent:"로 시작하는 줄을 포함하고 (c) "Sitemap:"으로 시작하는
#      줄을 포함하며 (d) 그 Sitemap 줄의 URL이 "/sitemap.xml"로 끝나는지
#      확인한다. 7)의 도메인 일관성 검증은 robots.txt의 Sitemap 줄에서
#      스킴+호스트만 비교하고 User-agent 줄 존재 여부는 보지 않으므로,
#      robots.txt 자체의 기본 구조가 깨졌는지는 이 단계에서 별도로 확인한다.
#  10) 색상 팔레트 일치 회귀 테스트 - scripts/test_color_palette.sh를 실행해
#      design/site.css의 :root 색상 변수 9개와 design/color-palette.md
#      표의 hex 값이 서로 일치하는지 검증한다.
#  11) split_keywords_items() 복붙 함수 동일성 회귀 테스트 -
#      scripts/test_split_keywords.sh를 실행해 scripts/generate_jsonld.sh와
#      scripts/validate_posts.sh에 복붙되어 있는 split_keywords_items()
#      함수가 두 파일에서 바이트 단위로 동일한지, 그리고 실제로 올바르게
#      동작하는지 검증한다.
#  12) sitemap '--' 제목 주석 생략 회귀 테스트 - scripts/test_sitemap_dash_title.sh를
#      실행해, title에 XML 주석에서 금지된 "--" 시퀀스가 포함된 글이 있을 때
#      generate_sitemap.sh가 해당 글의 XML 주석 생성을 안전하게 건너뛰면서도
#      그 글의 <url><loc>은 정상적으로 sitemap.xml에 포함하는지 검증한다.
#      (posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다.)
#  13) 슬러그 중복 검출 회귀 테스트 - scripts/test_duplicate_slug.sh를 실행해,
#      validate_posts.sh에 추가된 슬러그 중복 검사(파일명 YYYY-MM-DD-슬러그.md에서
#      날짜 접두어를 뗀 나머지가 같은 파일이 2개 이상이면 FAIL)가 실제로
#      동작하는지 검증한다. generate_sitemap.sh/generate_jsonld.sh는 최종
#      URL/출력 파일명에 날짜 없이 슬러그만 쓰므로, 슬러그 중복은 서로 다른
#      날짜의 글이 같은 URL/JSON-LD 파일로 충돌하는 문제로 이어진다
#      (posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다).
#  14) date 필드 필수 검출 회귀 테스트 - scripts/test_required_date_field.sh를
#      실행해, validate_posts.sh의 REQUIRED_FIELDS에 추가된 date 필드 검사
#      (frontmatter에 date 필드가 아예 없으면 FAIL)가 실제로 동작하는지
#      검증한다. design/style-guide.md의 "작성일 표시" 규칙과
#      generate_sitemap.sh/generate_jsonld.sh의 lastmod/datePublished 우선
#      사용 로직이 모두 frontmatter의 date 값 존재를 전제로 하므로, date
#      필드가 통째로 빠진 글이 조용히 PASS 되는 공백을 막기 위한 단계다
#      (posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다,
#      2026-10-17 마스터 지시).
#  15) img alt 속성 필수 검출 회귀 테스트 - scripts/test_img_alt_required.sh를
#      실행해, validate_posts.sh에 추가된 이미지 alt 속성 검사(본문에
#      <img ...> 태그가 있는데 alt 속성이 전혀 없으면 FAIL)가 실제로
#      동작하는지 검증한다. design/style-guide.md 8번(접근성)이 2026-10-12부터
#      정의하고 있는 alt 규칙을 강제하는 검사가 없던 공백을 막기 위한
#      단계다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다,
#      2026-10-18 마스터 지시).
#  16) title/meta_description 길이 검사 회귀 테스트 - scripts/test_meta_length.sh를
#      실행해, validate_posts.sh에 추가된 title(60자)/meta_description(160자)
#      길이 검사(초과하면 FAIL)가 실제로 동작하는지 검증한다. 구글 검색결과
#      스니펫 기준 가이드라인(title 약 60자, meta_description 약 155~160자)을
#      넘으면 검색 노출 품질이 떨어질 수 있어 2026-10-23 마스터 지시로 추가했다.
#      한글 등 멀티바이트 문자를 바이트가 아닌 글자 수로 세는지, 기준치와 같은
#      경계값은 초과로 보지 않는지까지 함께 검증한다(posts/의 실제 파일은
#      건드리지 않고 임시 디렉터리에서 검증한다).
#  17) category → articleSection 매핑 회귀 테스트 - scripts/test_category_article_section.sh를
#      실행해, generate_jsonld.sh에 추가된 category(frontmatter) →
#      articleSection(JSON-LD) 매핑 로직이 실제로 동작하는지 검증한다.
#      frontmatter에 category가 있으면 articleSection이 생성되고, category가
#      없으면 articleSection 자체가 생성되지 않는지(빈 문자열로도 채워지지
#      않는지)까지 함께 검증한다. blog-writer가 성실히 채우던 category 값이
#      실제로는 어떤 산출물에도 반영되지 않던 죽은 필드였던 공백을 막기 위한
#      단계다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다,
#      2026-10-24 마스터 지시).
#  18) category 빈 값/공백 검출 회귀 테스트 - scripts/test_category_empty_field.sh를
#      실행해, validate_posts.sh에 추가된 category 필드 빈 값/공백 검사
#      (frontmatter에 category 필드가 있는데 값이 비어있거나 공백뿐이면 FAIL)가
#      실제로 동작하는지 검증한다. category 필드 자체가 없는 경우(선택적 필드라
#      허용)와 정상 값이 있는 경우는 PASS되는지까지 함께 검증한다(posts/의
#      실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다, 2026-10-28
#      조사 확인되고 이 저장소 git 기록상 커밋 26ea819(실제 커밋일시
#      2026-11-16)로 validate_posts.sh에 포함된 검사의 회귀 테스트 공백을
#      메우기 위해 2026-10-29 마스터 지시로 추가).
#  19) 면책 문구 필수 검출 회귀 테스트 - scripts/test_disclaimer_required.sh를
#      실행해, validate_posts.sh의 "4) 면책 문구 검사"(본문에 이탤릭(*...*)
#      처리된 줄 중 면책성 키워드(책임/투자/권장/대출 등)를 포함한 줄이
#      하나라도 있어야 PASS, 없으면 FAIL 처리하는 로직)가 실제로 동작하는지
#      검증한다. date 필드 필수, category 빈 값 등 다른 검사들과 달리 이
#      검사에는 그동안 전용 회귀 테스트가 없던 공백이었다(2026-10-30 조사
#      확인). 면책 키워드를 포함한 이탤릭 줄이 있는 경우(PASS), 본문에
#      이탤릭 처리가 전혀 없는 경우(FAIL), 이탤릭 처리는 있지만 면책
#      키워드가 전혀 없는 경우(FAIL), 그리고 굵게(**...**) 처리된 줄만
#      있고 실제 이탤릭 처리는 없는 경우(FAIL, 굵게를 이탤릭으로 오탐하지
#      않는지 확인하는 회귀 방지 케이스)까지 함께 검증한다(posts/의 실제
#      파일은 건드리지 않고 임시 디렉터리에서 검증한다, 2026-10-30 커밋
#      e91e2ab로 추가).
#  20) date 필드/파일명 날짜 불일치 검출 회귀 테스트 - scripts/test_date_filename_mismatch.sh를
#      실행해, validate_posts.sh의 3-2 검사(frontmatter의 date 필드가 파일명의
#      날짜와 일치하는지 검사)가 실제로 동작하는지 검증한다. date가 파일명과
#      정확히 일치하는 경우(PASS), 다른 경우(FAIL), 그리고 date 값이 따옴표로
#      감싸여 있어도 파일명과 일치하면 정상적으로 PASS 처리되는지까지 함께
#      검증한다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다,
#      2026-10-31 마스터 지시로 회귀 테스트 공백을 메우기 위해 추가).
#  21) title/meta_description 빈 값(따옴표 안 공백) 검출 회귀 테스트 -
#      scripts/test_title_meta_empty_quoted.sh를 실행해, validate_posts.sh의
#      3-4 검사(title, meta_description 필드가 따옴표로는 감싸여 있지만
#      그 안이 빈 문자열("")이거나 공백만("   ")인 경우 FAIL 처리하는 로직)가
#      실제로 동작하는지 검증한다. title/meta_description이 정상적으로
#      채워진 경우는 PASS, 빈 문자열이나 공백만 있는 경우는 FAIL 되는지까지
#      함께 검증한다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서
#      검증한다, 2026-11-01 마스터 지시로 회귀 테스트 공백을 메우기 위해 추가).
#  22) title/meta_description/keywords 필드 누락 검출 회귀 테스트 -
#      scripts/test_required_title_meta_keywords_field.sh를 실행해,
#      validate_posts.sh의 REQUIRED_FIELDS(41행) 공통 루프(172~178행)가
#      title/meta_description/keywords 필드가 frontmatter에 "아예 없는"
#      경우도 FAIL 처리하는지 검증한다. 기존에는 이 4개 필드 중 date 필드만
#      "필드 자체가 없는 경우"를 다루는 전용 회귀 테스트
#      (test_required_date_field.sh)가 있었고, title/meta_description/
#      keywords가 아예 없는 경우를 다루는 전용 회귀 테스트는 없던 공백을
#      메우기 위해 2026-11-02 마스터 지시로 추가했다. 4개 필드가 모두
#      정상인 경우는 PASS 되는지까지 함께 검증한다(posts/의 실제 파일은
#      건드리지 않고 임시 디렉터리에서 검증한다).
#  23) keywords 빈 배열 검출 회귀 테스트 - scripts/test_keywords_empty_array.sh를
#      실행해, validate_posts.sh의 3-3 검사(keywords 필드가 배열 형식([...])일
#      때, 대괄호 안이 공백뿐인 "빈 배열"이면 FAIL 처리하는 로직, 185~191행)가
#      실제로 동작하는지 검증한다. 다른 검사들(date 필드 필수, category 빈 값,
#      title/meta_description 빈 값 등)은 모두 전용 회귀 테스트가 있었지만
#      keywords 빈 배열 검사에는 없었고, test_split_keywords.sh는
#      split_keywords_items() 함수 자체만 테스트할 뿐 validate_posts.sh의
#      3-3번 검사를 직접 테스트하지 않던 공백을 메우기 위해 2026-11-04 마스터
#      지시로 추가했다. keywords: [](완전히 빈 배열), keywords: [   ](공백뿐
#      배열)는 FAIL, keywords: ["금리", "물가"]처럼 정상 값이 있는 경우는
#      PASS 되는지까지 함께 검증한다(posts/의 실제 파일은 건드리지 않고
#      임시 디렉터리에서 검증한다).
#  24) keywords 배열 항목 따옴표 검출 회귀 테스트 - scripts/test_keywords_unquoted_items.sh를
#      실행해, validate_posts.sh의 3-5 검사(keywords 필드가 배열 형식([...])일
#      때, 그 안의 각 항목이 따옴표(쌍따옴표 또는 홑따옴표)로 감싸여 있는지
#      검사하고 감싸여 있지 않으면 FAIL 처리하는 로직, 200~212행)가 실제로
#      동작하는지 검증한다. test_split_keywords.sh는 split_keywords_items()
#      함수 자체의 동작(쉼표 분리 로직)만 테스트할 뿐 validate_posts.sh의
#      3-5번 검사(따옴표 유무 판정)를 직접 테스트하지 않던 공백을 메우기
#      위해 2026-11-05 마스터 지시로 추가했다. 따옴표 없는 배열 항목은 FAIL,
#      따옴표로 감싸진 정상 배열 항목은 PASS, 배열 형식이 아닌 콤마 구분
#      문자열은 이 검사의 대상이 아니므로 FAIL 메시지가 나오지 않는지까지
#      함께 검증한다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서
#      검증한다).
#  25) 파일명 형식 검출 회귀 테스트 - scripts/test_filename_format.sh를
#      실행해, validate_posts.sh의 "1) 파일명 형식 검사"(FILENAME_REGEX='^[0-9]{4}-
#      [0-9]{2}-[0-9]{2}-.+\.md$'로 파일명이 YYYY-MM-DD-슬러그.md 형식인지만
#      보는 검사, 157~160행)가 실제로 동작하는지 검증한다. 이 검사는 3-2
#      검사(frontmatter의 date가 파일명 날짜와 일치하는지)와는 별개로,
#      파일명 문자열 자체의 구조만 본다. 기존에는 3-2(test_date_filename_mismatch.sh),
#      3-3(test_keywords_empty_array.sh), 3-5(test_keywords_unquoted_items.sh)와
#      같은 다른 검사들은 전용 회귀 테스트가 있었지만 1번 검사 자체를 전용으로
#      검증하는 회귀 테스트는 없던 공백을 메우기 위해 2026-11-06 마스터
#      지시로 추가했다. 정상 형식(PASS), 날짜 부분의 자리수/구분자 구조가
#      깨진 경우와 슬러그가 없는 경우(FAIL)까지 함께 검증하며, 확장자가
#      .md가 아닌 파일은 posts/*.md 글롭 단계에서 이미 걸러져 이 검사
#      루프에 도달하지 못하는 현재 동작도 별도로 확인해 기록한다(posts/의
#      실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다).
#  26) posts/ 안 비-.md 파일 검출 회귀 테스트 - scripts/test_non_md_extension.sh를
#      실행해, validate_posts.sh에 새로 추가된 "7) posts/ 디렉터리 안에
#      .md가 아닌 파일 검사"가 실제로 동작하는지 검증한다. 25)의
#      test_filename_format.sh가 2026-11-06에 발견해 "추후 개발팀 작업
#      후보"로 남긴 공백(post_files=("${POSTS_DIR}"/*.md) 글롭이 .md가 아닌
#      파일을 조용히 걸러내 1)~6) 검사에 전혀 도달하지 못하던 문제)을 메우기
#      위해 2026-11-07 마스터 지시로 추가했다. .md 파일만 있는 경우(PASS),
#      .txt 파일이나 확장자 없는 파일이 .md 파일과 섞여 있는 경우(FAIL),
#      .md 파일이 하나도 없고 비-.md 파일만 있는 경우(FAIL)까지 함께
#      검증한다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서
#      검증한다).
#  27) frontmatter 자체가 없는 글 검출 회귀 테스트 - scripts/test_missing_frontmatter.sh를
#      실행해, validate_posts.sh의 "2) frontmatter 추출" 검사(파일 첫 줄이
#      "---"가 아니면 "파일 시작 부분에 frontmatter(---)가 없습니다"로
#      FAIL 처리하는 로직, 그리고 이 경우 이어지는 "3) 필수 필드 검사"를
#      중복 실행하지 않고 건너뛰는 가드)가 실제로 동작하는지 검증한다.
#      다른 검사들(date 필드 필수, title/meta_description/keywords 필드
#      필수, category 빈 값, keywords 빈 배열 등)은 모두 frontmatter가
#      "존재하되 특정 필드/값이 문제"인 경우를 다루는 전용 회귀 테스트가
#      있었지만, frontmatter 블록 자체가 통째로 없는 글을 다루는 전용
#      회귀 테스트는 없던 공백을 메우기 위해 2026-11-08 마스터 지시로
#      추가했다. 파일이 "---"로 시작하지 않는 경우(FAIL, 중복 메시지
#      없음), 정상적으로 "---"로 시작하는 경우(PASS)까지 함께 검증한다
#      (posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다).
#  28) 홈 <lastmod>(HOME_LASTMOD) 계산 로직 회귀 테스트 - scripts/test_home_lastmod.sh를
#      실행해, generate_sitemap.sh의 HOME_LASTMOD 계산 로직(66~87행, posts/
#      전체 글의 lastmod 중 가장 최근 날짜를 홈페이지 <lastmod>로 쓰는 로직)이
#      실제로 "가장 최근 날짜를 추적"하는지(단순히 마지막으로 처리한 글의
#      값을 덮어쓰는 것이 아닌지) 검증한다. 2026-11-08 test_missing_frontmatter.sh
#      조사 과정에서 전용 회귀 테스트가 약한 후보로 참고 남겨진 4가지
#      (author Person/Organization 분기, dateModified/updated 필드 분기,
#      keywords 콤마-문자열 분기, HOME_LASTMOD 계산 로직) 중, 각 글 URL의
#      lastmod 계산과 별개로 중복 수행되는 독립적인 계산 블록이라 가장
#      명확하게 분리해 검증할 수 있는 이 항목을 메우기 위해 2026-11-09
#      마스터 지시로 추가했다. 파일명 순서상 마지막이 아닌 중간 글의
#      frontmatter date 덮어쓰기가 전체 최댓값이 되는 경우(FAIL을 유발할
#      수 있는 분기 발동 케이스)와, frontmatter 덮어쓰기 없이 파일명 날짜만
#      오름차순인 단순한 경우(정상 케이스)까지 함께 검증한다(posts/의
#      실제 파일은 건드리지 않고 임시 디렉터리에서 검증한다).
#  29) author Person/Organization 분기 회귀 테스트 - scripts/test_author_person_organization.sh를
#      실행해, generate_jsonld.sh의 author 분기(frontmatter에 author 필드가
#      있으면 "@type": "Person"으로, 없으면 기본값 "@type": "Organization",
#      "name": "최신경제"로 채우는 로직)가 실제로 동작하는지 검증한다.
#      28)에서 메운 HOME_LASTMOD 계산 로직과 함께 2026-11-08
#      test_missing_frontmatter.sh 조사 과정에서 전용 회귀 테스트가 약한
#      후보로 남겨진 4가지(author Person/Organization 분기,
#      dateModified/updated 필드 분기, keywords 콤마-문자열 분기,
#      HOME_LASTMOD 계산 로직) 중 남은 세 후보를 다시 검토해, 2026-10-24
#      test_category_article_section.sh의 "선택적 frontmatter 필드가
#      있을 때/없을 때" 패턴과 동일하게 가장 단순하고 단독으로 분리된 분기인
#      author 분기를 메우기 위해 2026-11-10 마스터 지시로 추가했다. author가
#      있는 글은 "@type": "Person"과 그 값이, author가 없는 글은 기본
#      "@type": "Organization", "name": "최신경제"가 생성되는지(그리고 반대
#      케이스로 잘못 생성되지 않는지)까지 함께 검증한다(posts/의 실제 파일은
#      건드리지 않고 임시 디렉터리에서 검증한다).
#  30) dateModified/updated 필드 분기 회귀 테스트 - scripts/test_date_modified_updated.sh를
#      실행해, generate_jsonld.sh의 dateModified/updated 필드 분기(frontmatter에
#      updated: 필드가 있으면 그 값을 dateModified로 사용하고, 없으면
#      datePublished와 동일한 값을 dateModified로 사용하는 로직, 150~154행)가
#      실제로 동작하는지 검증한다. 29)에서 메운 author 분기와 함께 2026-11-08
#      test_missing_frontmatter.sh 조사 과정에서 전용 회귀 테스트가 약한
#      후보로 남겨진 4가지(author Person/Organization 분기,
#      dateModified/updated 필드 분기, keywords 콤마-문자열 분기,
#      HOME_LASTMOD 계산 로직) 중 남은 두 후보를 다시 검토해, author
#      분기·category→articleSection 매핑과 완전히 같은 "선택적 frontmatter
#      필드가 있을 때/없을 때" 단순 if/else 패턴으로 가장 단순하고 단독으로
#      분리된 분기인 dateModified/updated 필드 분기를 메우기 위해 2026-11-11
#      마스터 지시로 추가했다. keywords 콤마-문자열 분기는 아직 전용 회귀
#      테스트가 없는 공백으로 남아 있다(참고용). updated가 있는 글은
#      dateModified가 updated 값으로(datePublished와 다르게), updated가
#      없는 글은 dateModified가 datePublished와 동일한 값으로 채워지는지까지
#      함께 검증한다(posts/의 실제 파일은 건드리지 않고 임시 디렉터리에서
#      검증한다).
#  31) keywords 콤마-문자열 분기 회귀 테스트 - scripts/test_keywords_comma_separated.sh를
#      실행해, generate_jsonld.sh의 keywords 분기 중 keywords가 YAML 배열이
#      아니라 콤마로 구분된 문자열로 주어지는 경우를 처리하는 분기(195~211행)가
#      실제로 동작하는지 검증한다. 30)에서 메운 dateModified/updated 분기와
#      함께 2026-11-08 test_missing_frontmatter.sh 조사 과정에서 전용 회귀
#      테스트가 약한 후보로 남겨진 4가지(author Person/Organization 분기,
#      dateModified/updated 필드 분기, keywords 콤마-문자열 분기,
#      HOME_LASTMOD 계산 로직) 중 2026-10-10/11-11에 걸쳐 "참고용 공백"으로
#      남아 있던 마지막 후보를 메우기 위해 2026-11-12 마스터 지시로 추가했다.
#      대괄호/바깥 따옴표 없는 콤마 구분 문자열(keywords: 금리, 물가, 환율)과
#      전체를 쌍따옴표로 감싼 콤마 구분 문자열(keywords: "금리, 물가, 환율")
#      모두 각 항목이 올바르게 분리되어 배열로 채워지는지, 바깥 따옴표가
#      항목 안에 섞여 들어가지 않는지까지 함께 검증한다(posts/의 실제 파일은
#      건드리지 않고 임시 디렉터리에서 검증한다).
#  32) 320px 리플로우(WCAG 1.4.10) 회귀 테스트 - scripts/test_reflow_320px.sh를
#      실행해, design/mockup-2026-09-13-interest-rate-impact.html을
#      Playwright(headless Chromium)로 CSS 뷰포트 320px 폭으로 렌더링했을 때
#      가로 스크롤이 없는지(scrollWidth===clientWidth), H1/H2/본문 단락/
#      .table-wrapper/.disclaimer가 뷰포트를 오른쪽으로 넘치지 않는지
#      (overflowsRight: false), 형제 블록 간 겹침이 없는지(overlapPairs: [])를
#      2026-11-18 개발팀이 실측한 기준값과 비교해 검증한다. 2026-11-18에는
#      이 점검이 한 번만 수행된 수동(one-off) 점검이었고(daily-logs/2026-11-18.md)
#      daily_check.sh에 등록된 회귀 테스트에는 포함되지 않아, 이후
#      design/mockup-*.html·design/site.css가 바뀌어도 자동으로 잡아내는
#      수단이 없던 공백을 메우기 위해 2026-11-20 마스터 지시로 추가했다
#      (design/mockup-*.html, design/site.css는 읽기만 하고 수정하지 않는다).
#  33) JSON-LD 핵심 필드 값 검증(실제 산출물) - scripts/test_jsonld_valid_schema.sh를
#      실행해, 3)에서 생성된 seo/jsonld/*.json 실제 산출물을 python3 json
#      모듈로 파싱해 유효한 JSON인지 확인하고, schema.org Article/BlogPosting에
#      필요한 핵심 필드(@type, headline, description, datePublished,
#      dateModified, author.@type, author.name)가 실제로 존재하고 값이
#      비어있지 않은지, 그 실제 값까지 출력해 검증한다. 6)의 "JSON-LD 필수
#      필드 검증"은 @context/@type/headline/description/datePublished/url/
#      author.name/publisher.name/mainEntityOfPage.@id만 보고 dateModified는
#      보지 않던 공백이 있었고, 지금까지는 "exit 0으로 끝나는지"·"기존
#      산출물과 해시가 같은지" 정도로만 검증해 JSON-LD 산출물 자체를 파서로
#      파싱해 핵심 필드 값까지 확인한 적이 없던 공백을 메우기 위해 2026-11-28
#      마스터 지시로 추가했다. 다른 test_*.sh와 달리 임시 디렉터리의 가짜
#      글이 아니라 seo/jsonld/ 안의 실제 산출물을 그대로 검사 대상으로 한다.
#  34) git 브랜치 상태 점검 - scripts/check_git_branch_state.sh를 실행해,
#      HEAD가 detached 상태가 아닌지(git symbolic-ref -q HEAD 성공 여부)
#      확인한다. 2026-12-22 하루치 작업 전체가 detached HEAD 상태에서
#      커밋되어 main 브랜치에 연결되지 않은 채 원격에도 반영되지 않고
#      하루 이상 방치된 사고(daily-logs/2026-12-23.md에 기록, 발견이
#      늦었으면 영구 유실될 뻔함)의 재발을 막기 위해 2026-12-24 마스터
#      지시로 추가했다. 현재 브랜치가 main이 아니거나 로컬 main이
#      origin/main보다 뒤처져 있는 경우는 경고만 출력하고 통과시키며,
#      detached HEAD인 경우만 실패(exit 1) 처리한다(근거는
#      scripts/check_git_branch_state.sh 상단 주석 참고). 네트워크 작업인
#      git fetch는 직접 실행하지 않고 이미 로컬에 있는 fetch 정보만 쓴다.
#
# 이 스크립트는 기존 세 스크립트(validate_posts.sh, generate_sitemap.sh,
# generate_jsonld.sh)의 내용을 절대 수정하지 않고, 그대로 호출만 한다.
# 4번째, 5번째, 6번째, 7번째, 8번째, 9번째, 10번째, 11번째, 12번째, 13번째,
# 14번째, 15번째, 16번째, 17번째, 18번째, 19번째, 20번째, 21번째, 22번째, 23번째,
# 24번째, 25번째, 26번째, 27번째, 28번째, 29번째, 30번째, 31번째, 32번째, 33번째,
# 34번째 검증 단계는 daily_check.sh 자체에 추가된 로직이며, 기존 스물여섯
# 스크립트(validate_posts.sh, generate_sitemap.sh, generate_jsonld.sh,
# test_color_palette.sh, test_split_keywords.sh, test_sitemap_dash_title.sh,
# test_duplicate_slug.sh, test_required_date_field.sh, test_img_alt_required.sh,
# test_meta_length.sh, test_category_article_section.sh,
# test_category_empty_field.sh, test_disclaimer_required.sh,
# test_date_filename_mismatch.sh, test_title_meta_empty_quoted.sh,
# test_required_title_meta_keywords_field.sh, test_keywords_empty_array.sh,
# test_keywords_unquoted_items.sh, test_filename_format.sh,
# test_non_md_extension.sh, test_missing_frontmatter.sh, test_home_lastmod.sh,
# test_author_person_organization.sh, test_date_modified_updated.sh,
# test_keywords_comma_separated.sh, test_reflow_320px.sh)의 내용을 건드리지
# 않는다. 33번째 검증 단계는 신규 작성한 scripts/test_jsonld_valid_schema.sh를,
# 34번째 검증 단계는 신규 작성한 scripts/check_git_branch_state.sh를 그대로
# 호출만 한다.
#
# 1단계(validate_posts.sh)가 실패하면 그 뒤의 글 내용 자체가 문제인 상태이므로
# 2~34단계를 실행하지 않고 즉시 중단한다(exit 1). 1단계가 성공한 뒤에는, 그
# 이후 단계 중 하나가 실패(exit 1)해도 나머지 단계는 계속 진행한다. 다만
# 하나라도 실패한 단계가 있으면 이 스크립트도 최종적으로 exit 1로 끝난다
# (2026-12-12 마스터 지시로 1단계 실패 시 조기 중단 로직 추가).
#
# 사용법:
#   bash scripts/daily_check.sh

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

VALIDATE_SCRIPT="${SCRIPT_DIR}/validate_posts.sh"
SITEMAP_SCRIPT="${SCRIPT_DIR}/generate_sitemap.sh"
JSONLD_SCRIPT="${SCRIPT_DIR}/generate_jsonld.sh"
COLOR_PALETTE_TEST_SCRIPT="${SCRIPT_DIR}/test_color_palette.sh"
SPLIT_KEYWORDS_TEST_SCRIPT="${SCRIPT_DIR}/test_split_keywords.sh"
SITEMAP_DASH_TITLE_TEST_SCRIPT="${SCRIPT_DIR}/test_sitemap_dash_title.sh"
DUPLICATE_SLUG_TEST_SCRIPT="${SCRIPT_DIR}/test_duplicate_slug.sh"
REQUIRED_DATE_FIELD_TEST_SCRIPT="${SCRIPT_DIR}/test_required_date_field.sh"
IMG_ALT_REQUIRED_TEST_SCRIPT="${SCRIPT_DIR}/test_img_alt_required.sh"
META_LENGTH_TEST_SCRIPT="${SCRIPT_DIR}/test_meta_length.sh"
CATEGORY_ARTICLE_SECTION_TEST_SCRIPT="${SCRIPT_DIR}/test_category_article_section.sh"
CATEGORY_EMPTY_FIELD_TEST_SCRIPT="${SCRIPT_DIR}/test_category_empty_field.sh"
DISCLAIMER_REQUIRED_TEST_SCRIPT="${SCRIPT_DIR}/test_disclaimer_required.sh"
DATE_FILENAME_MISMATCH_TEST_SCRIPT="${SCRIPT_DIR}/test_date_filename_mismatch.sh"
TITLE_META_EMPTY_QUOTED_TEST_SCRIPT="${SCRIPT_DIR}/test_title_meta_empty_quoted.sh"
REQUIRED_TITLE_META_KEYWORDS_FIELD_TEST_SCRIPT="${SCRIPT_DIR}/test_required_title_meta_keywords_field.sh"
KEYWORDS_EMPTY_ARRAY_TEST_SCRIPT="${SCRIPT_DIR}/test_keywords_empty_array.sh"
KEYWORDS_UNQUOTED_ITEMS_TEST_SCRIPT="${SCRIPT_DIR}/test_keywords_unquoted_items.sh"
FILENAME_FORMAT_TEST_SCRIPT="${SCRIPT_DIR}/test_filename_format.sh"
NON_MD_EXTENSION_TEST_SCRIPT="${SCRIPT_DIR}/test_non_md_extension.sh"
MISSING_FRONTMATTER_TEST_SCRIPT="${SCRIPT_DIR}/test_missing_frontmatter.sh"
HOME_LASTMOD_TEST_SCRIPT="${SCRIPT_DIR}/test_home_lastmod.sh"
AUTHOR_PERSON_ORGANIZATION_TEST_SCRIPT="${SCRIPT_DIR}/test_author_person_organization.sh"
DATE_MODIFIED_UPDATED_TEST_SCRIPT="${SCRIPT_DIR}/test_date_modified_updated.sh"
KEYWORDS_COMMA_SEPARATED_TEST_SCRIPT="${SCRIPT_DIR}/test_keywords_comma_separated.sh"
REFLOW_320PX_TEST_SCRIPT="${SCRIPT_DIR}/test_reflow_320px.sh"
JSONLD_VALID_SCHEMA_TEST_SCRIPT="${SCRIPT_DIR}/test_jsonld_valid_schema.sh"
GIT_BRANCH_STATE_CHECK_SCRIPT="${SCRIPT_DIR}/check_git_branch_state.sh"
JSONLD_DIR="${REPO_ROOT}/seo/jsonld"
SITEMAP_FILE="${REPO_ROOT}/seo/sitemap.xml"
POSTS_DIR="${REPO_ROOT}/posts"

overall_status=0

echo "=========================================="
echo "[1/34] 글 규칙 검증을 실행합니다: validate_posts.sh"
echo "=========================================="
bash "${VALIDATE_SCRIPT}"
validate_status=$?

if [ ${validate_status} -ne 0 ]; then
  echo ""
  echo "=========================================="
  echo "전체 결과: 1단계(validate_posts.sh)가 실패해 이후 2~34단계를 실행하지 않고 즉시 중단합니다."
  echo "=========================================="
  echo "1) 글 규칙 검증 (validate_posts.sh) : $(if [ ${validate_status} -eq 0 ]; then echo 성공; else echo "실패 (exit ${validate_status})"; fi)"
  exit 1
fi

echo ""
echo "=========================================="
echo "[2/34] sitemap.xml / robots.txt 생성을 실행합니다: generate_sitemap.sh"
echo "=========================================="
bash "${SITEMAP_SCRIPT}"
sitemap_status=$?

echo ""
echo "=========================================="
echo "[3/34] JSON-LD 생성을 실행합니다: generate_jsonld.sh"
echo "=========================================="
bash "${JSONLD_SCRIPT}"
jsonld_status=$?

echo ""
echo "=========================================="
echo "[4/34] JSON-LD 유효성 검증을 실행합니다: seo/jsonld/*.json"
echo "=========================================="
jsonld_validate_status=0
if [ ! -d "${JSONLD_DIR}" ]; then
  echo "경고: ${JSONLD_DIR} 디렉터리를 찾을 수 없어 유효성 검증을 건너뜁니다."
elif ! command -v python3 >/dev/null 2>&1; then
  echo "오류: python3 명령을 찾을 수 없어 JSON-LD 유효성을 검증할 수 없습니다."
  jsonld_validate_status=1
else
  shopt -s nullglob
  jsonld_files=("${JSONLD_DIR}"/*.json)
  shopt -u nullglob

  if [ ${#jsonld_files[@]} -eq 0 ]; then
    echo "경고: ${JSONLD_DIR} 안에 검사할 .json 파일이 없습니다."
  else
    for jsonld_file in "${jsonld_files[@]}"; do
      jsonld_filename="$(basename "${jsonld_file}")"
      json_error="$(python3 -c "import json, sys; json.load(open(sys.argv[1]))" "${jsonld_file}" 2>&1 1>/dev/null)"
      if [ $? -eq 0 ]; then
        echo "[PASS] ${jsonld_filename}"
      else
        jsonld_validate_status=1
        echo "[FAIL] ${jsonld_filename}"
        echo "        - 유효한 JSON이 아닙니다: ${json_error}"
      fi
    done
  fi
fi

echo ""
echo "=========================================="
echo "[5/34] sitemap.xml 유효성 검증을 실행합니다: seo/sitemap.xml"
echo "=========================================="
sitemap_validate_status=0
if [ ! -f "${SITEMAP_FILE}" ]; then
  echo "경고: ${SITEMAP_FILE} 파일을 찾을 수 없어 유효성 검증을 건너뜁니다."
elif ! command -v python3 >/dev/null 2>&1; then
  echo "오류: python3 명령을 찾을 수 없어 sitemap.xml 유효성을 검증할 수 없습니다."
  sitemap_validate_status=1
else
  sitemap_filename="$(basename "${SITEMAP_FILE}")"
  xml_error="$(python3 -c "import xml.etree.ElementTree as ET, sys; ET.parse(sys.argv[1])" "${SITEMAP_FILE}" 2>&1 1>/dev/null)"
  if [ $? -eq 0 ]; then
    echo "[PASS] ${sitemap_filename}"
  else
    sitemap_validate_status=1
    echo "[FAIL] ${sitemap_filename}"
    echo "        - 유효한 XML이 아닙니다: ${xml_error}"
  fi
fi

echo ""
echo "=========================================="
echo "[6/34] JSON-LD 필수 필드 검증을 실행합니다: seo/jsonld/*.json"
echo "=========================================="
jsonld_required_fields_status=0
if [ ! -d "${JSONLD_DIR}" ]; then
  echo "경고: ${JSONLD_DIR} 디렉터리를 찾을 수 없어 필수 필드 검증을 건너뜁니다."
elif ! command -v python3 >/dev/null 2>&1; then
  echo "오류: python3 명령을 찾을 수 없어 JSON-LD 필수 필드를 검증할 수 없습니다."
  jsonld_required_fields_status=1
else
  shopt -s nullglob
  jsonld_files_for_fields=("${JSONLD_DIR}"/*.json)
  shopt -u nullglob

  if [ ${#jsonld_files_for_fields[@]} -eq 0 ]; then
    echo "경고: ${JSONLD_DIR} 안에 검사할 .json 파일이 없습니다."
  else
    for jsonld_file in "${jsonld_files_for_fields[@]}"; do
      jsonld_filename="$(basename "${jsonld_file}")"
      field_check_output="$(python3 - "${jsonld_file}" <<'PYEOF'
import json
import sys

path = sys.argv[1]

try:
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
except Exception as e:
    print(f"JSON 파싱 실패: {e}")
    sys.exit(1)

def is_blank(value):
    if value is None:
        return True
    if isinstance(value, str) and value.strip() == "":
        return True
    return False

required_simple_fields = [
    "@context",
    "@type",
    "headline",
    "description",
    "datePublished",
    "url",
]
required_object_fields = {
    "author": "name",
    "publisher": "name",
    "mainEntityOfPage": "@id",
}

problems = []

for field in required_simple_fields:
    if field not in data:
        problems.append(f"{field} 필드가 없습니다")
    elif is_blank(data[field]):
        problems.append(f"{field} 값이 비어 있습니다")

for field, subkey in required_object_fields.items():
    if field not in data:
        problems.append(f"{field} 필드가 없습니다")
        continue
    obj = data[field]
    if not isinstance(obj, dict):
        problems.append(f"{field} 필드가 객체가 아닙니다")
        continue
    if subkey not in obj:
        problems.append(f"{field}.{subkey} 필드가 없습니다")
    elif is_blank(obj[subkey]):
        problems.append(f"{field}.{subkey} 값이 비어 있습니다")

if problems:
    for p in problems:
        print(p)
    sys.exit(1)

sys.exit(0)
PYEOF
)"
      field_check_status=$?
      if [ ${field_check_status} -eq 0 ]; then
        echo "[PASS] ${jsonld_filename}"
      else
        jsonld_required_fields_status=1
        echo "[FAIL] ${jsonld_filename}"
        while IFS= read -r problem_line; do
          if [ -n "${problem_line}" ]; then
            echo "        - ${problem_line}"
          fi
        done <<< "${field_check_output}"
      fi
    done
  fi
fi

echo ""
echo "=========================================="
echo "[7/34] 도메인 일관성 검증을 실행합니다: seo/sitemap.xml ↔ seo/jsonld/*.json ↔ seo/robots.txt"
echo "=========================================="
domain_consistency_status=0
ROBOTS_FILE="${REPO_ROOT}/seo/robots.txt"
if [ ! -f "${SITEMAP_FILE}" ]; then
  echo "경고: ${SITEMAP_FILE} 파일을 찾을 수 없어 도메인 일관성 검증을 건너뜁니다."
elif [ ! -d "${JSONLD_DIR}" ]; then
  echo "경고: ${JSONLD_DIR} 디렉터리를 찾을 수 없어 도메인 일관성 검증을 건너뜁니다."
elif [ ! -f "${ROBOTS_FILE}" ]; then
  echo "경고: ${ROBOTS_FILE} 파일을 찾을 수 없어 도메인 일관성 검증을 건너뜁니다."
elif ! command -v python3 >/dev/null 2>&1; then
  echo "오류: python3 명령을 찾을 수 없어 도메인 일관성을 검증할 수 없습니다."
  domain_consistency_status=1
else
  shopt -s nullglob
  jsonld_files_for_domain=("${JSONLD_DIR}"/*.json)
  shopt -u nullglob

  if [ ${#jsonld_files_for_domain[@]} -eq 0 ]; then
    echo "경고: ${JSONLD_DIR} 안에 검사할 .json 파일이 없습니다."
  else
    domain_check_output="$(python3 - "${SITEMAP_FILE}" "${ROBOTS_FILE}" "${jsonld_files_for_domain[@]}" <<'PYEOF'
import json
import sys
import xml.etree.ElementTree as ET
from urllib.parse import urlsplit

sitemap_path = sys.argv[1]
robots_path = sys.argv[2]
jsonld_paths = sys.argv[3:]

# domain(scheme+netloc) -> [출처 설명, ...]
domains = {}

def add_domain(url, source):
    if url is None:
        return
    url = str(url).strip()
    if url == "":
        return
    parts = urlsplit(url)
    domain = f"{parts.scheme}://{parts.netloc}"
    domains.setdefault(domain, []).append(source)

try:
    tree = ET.parse(sitemap_path)
    root = tree.getroot()
except Exception as e:
    print(f"sitemap.xml 파싱 실패: {e}")
    sys.exit(1)

for elem in root.iter():
    local_tag = elem.tag.split("}")[-1] if "}" in elem.tag else elem.tag
    if local_tag == "loc":
        add_domain(elem.text, f"sitemap.xml <loc>{elem.text}</loc>")

try:
    with open(robots_path, "r", encoding="utf-8") as f:
        robots_lines = f.readlines()
except Exception as e:
    print(f"robots.txt 파싱 실패: {e}")
    sys.exit(1)

for line in robots_lines:
    stripped = line.strip()
    if stripped.startswith("Sitemap:"):
        sitemap_url = stripped[len("Sitemap:"):].strip()
        add_domain(sitemap_url, f"robots.txt \"{stripped}\"")

for jsonld_path in jsonld_paths:
    filename = jsonld_path.rsplit("/", 1)[-1]
    try:
        with open(jsonld_path, "r", encoding="utf-8") as f:
            data = json.load(f)
    except Exception as e:
        print(f"{filename} 파싱 실패: {e}")
        sys.exit(1)

    if "url" in data:
        add_domain(data.get("url"), f"{filename} url={data.get('url')}")

    main_entity = data.get("mainEntityOfPage")
    if isinstance(main_entity, dict) and "@id" in main_entity:
        add_domain(
            main_entity.get("@id"),
            f"{filename} mainEntityOfPage.@id={main_entity.get('@id')}",
        )

if len(domains) <= 1:
    if domains:
        (only_domain,) = domains.keys()
        print(f"도메인: {only_domain}")
    sys.exit(0)

for domain, sources in domains.items():
    print(f"도메인 {domain}:")
    for source in sources:
        print(f"  {source}")
sys.exit(1)
PYEOF
)"
    domain_check_status=$?
    if [ ${domain_check_status} -eq 0 ]; then
      echo "[PASS] seo/sitemap.xml, seo/jsonld/*.json, seo/robots.txt 모두 동일한 도메인을 사용합니다."
      if [ -n "${domain_check_output}" ]; then
        echo "        - ${domain_check_output}"
      fi
    else
      domain_consistency_status=1
      echo "[FAIL] seo/sitemap.xml ↔ seo/jsonld/*.json ↔ seo/robots.txt 도메인이 서로 다릅니다."
      while IFS= read -r problem_line; do
        if [ -n "${problem_line}" ]; then
          echo "        - ${problem_line}"
        fi
      done <<< "${domain_check_output}"
    fi
  fi
fi

echo ""
echo "=========================================="
echo "[8/34] posts ↔ sitemap 글 목록 일치 검증을 실행합니다: posts/ ↔ seo/sitemap.xml"
echo "=========================================="
posts_sitemap_status=0
if [ ! -d "${POSTS_DIR}" ]; then
  echo "경고: ${POSTS_DIR} 디렉터리를 찾을 수 없어 posts ↔ sitemap 일치 검증을 건너뜁니다."
elif [ ! -f "${SITEMAP_FILE}" ]; then
  echo "경고: ${SITEMAP_FILE} 파일을 찾을 수 없어 posts ↔ sitemap 일치 검증을 건너뜁니다."
elif ! command -v python3 >/dev/null 2>&1; then
  echo "오류: python3 명령을 찾을 수 없어 posts ↔ sitemap 일치를 검증할 수 없습니다."
  posts_sitemap_status=1
else
  shopt -s nullglob
  post_files_for_sitemap=("${POSTS_DIR}"/*.md)
  shopt -u nullglob

  posts_sitemap_check_output="$(python3 - "${SITEMAP_FILE}" "${post_files_for_sitemap[@]}" <<'PYEOF'
import re
import sys
import xml.etree.ElementTree as ET

sitemap_path = sys.argv[1]
post_paths = sys.argv[2:]

# posts/ 실제 파일명(YYYY-MM-DD-슬러그.md)에서 슬러그 추출
post_slugs = set()
filename_re = re.compile(r'^\d{4}-\d{2}-\d{2}-(.+)\.md$')
for post_path in post_paths:
    filename = post_path.rsplit("/", 1)[-1]
    m = filename_re.match(filename)
    if m:
        post_slugs.add(m.group(1))

# seo/sitemap.xml <loc> 값 중 /posts/{슬러그} 패턴에서 슬러그 추출
# (홈페이지 <loc>https://example.com/</loc> 항목은 자동으로 제외됨)
try:
    tree = ET.parse(sitemap_path)
    root = tree.getroot()
except Exception as e:
    print(f"sitemap.xml 파싱 실패: {e}")
    sys.exit(1)

sitemap_slugs = set()
loc_re = re.compile(r'^.*/posts/([^/]+)$')
for elem in root.iter():
    local_tag = elem.tag.split("}")[-1] if "}" in elem.tag else elem.tag
    if local_tag == "loc" and elem.text:
        text = elem.text.strip()
        m = loc_re.match(text)
        if m:
            sitemap_slugs.add(m.group(1))

missing_in_sitemap = sorted(post_slugs - sitemap_slugs)
missing_in_posts = sorted(sitemap_slugs - post_slugs)

if not missing_in_sitemap and not missing_in_posts:
    print(f"일치: posts/ {len(post_slugs)}건 = sitemap.xml {len(sitemap_slugs)}건")
    sys.exit(0)

if missing_in_sitemap:
    print("posts/에는 있지만 sitemap.xml에는 없는 슬러그:")
    for slug in missing_in_sitemap:
        print(f"  - {slug}")

if missing_in_posts:
    print("sitemap.xml에는 있지만 posts/에는 없는 슬러그:")
    for slug in missing_in_posts:
        print(f"  - {slug}")

sys.exit(1)
PYEOF
)"
  posts_sitemap_check_status=$?
  if [ ${posts_sitemap_check_status} -eq 0 ]; then
    echo "[PASS] posts/ ↔ seo/sitemap.xml"
    if [ -n "${posts_sitemap_check_output}" ]; then
      echo "        - ${posts_sitemap_check_output}"
    fi
  else
    posts_sitemap_status=1
    echo "[FAIL] posts/ ↔ seo/sitemap.xml 글 목록이 일치하지 않습니다."
    while IFS= read -r problem_line; do
      if [ -n "${problem_line}" ]; then
        echo "        - ${problem_line}"
      fi
    done <<< "${posts_sitemap_check_output}"
  fi
fi

echo ""
echo "=========================================="
echo "[9/34] robots.txt 기본 구조 검증을 실행합니다: seo/robots.txt"
echo "=========================================="
robots_validate_status=0
if [ ! -f "${ROBOTS_FILE}" ]; then
  echo "경고: ${ROBOTS_FILE} 파일을 찾을 수 없어 유효성 검증을 건너뜁니다."
else
  robots_filename="$(basename "${ROBOTS_FILE}")"
  robots_errors=()

  if [ ! -s "${ROBOTS_FILE}" ]; then
    robots_errors+=("파일이 존재하지만 비어 있습니다.")
  fi

  if ! grep -q '^User-agent:' "${ROBOTS_FILE}"; then
    robots_errors+=("'User-agent:'로 시작하는 줄이 없습니다.")
  fi

  robots_sitemap_line="$(grep '^Sitemap:' "${ROBOTS_FILE}" | head -n 1)"
  if [ -z "${robots_sitemap_line}" ]; then
    robots_errors+=("'Sitemap:'으로 시작하는 줄이 없습니다.")
  else
    robots_sitemap_url="$(echo "${robots_sitemap_line}" | sed -e 's/^Sitemap:[[:space:]]*//' -e 's/[[:space:]]*$//')"
    case "${robots_sitemap_url}" in
      */sitemap.xml) ;;
      *)
        robots_errors+=("Sitemap 줄의 URL이 '/sitemap.xml'로 끝나지 않습니다: ${robots_sitemap_url}")
        ;;
    esac
  fi

  if [ ${#robots_errors[@]} -eq 0 ]; then
    echo "[PASS] ${robots_filename}"
  else
    robots_validate_status=1
    echo "[FAIL] ${robots_filename}"
    for robots_error in "${robots_errors[@]}"; do
      echo "        - ${robots_error}"
    done
  fi
fi

echo ""
echo "=========================================="
echo "[10/34] 색상 팔레트 일치 회귀 테스트를 실행합니다: test_color_palette.sh"
echo "=========================================="
bash "${COLOR_PALETTE_TEST_SCRIPT}"
color_palette_status=$?

echo ""
echo "=========================================="
echo "[11/34] split_keywords_items() 함수 동일성 회귀 테스트를 실행합니다: test_split_keywords.sh"
echo "=========================================="
bash "${SPLIT_KEYWORDS_TEST_SCRIPT}"
split_keywords_status=$?

echo ""
echo "=========================================="
echo "[12/34] sitemap '--' 제목 주석 생략 회귀 테스트를 실행합니다: test_sitemap_dash_title.sh"
echo "=========================================="
bash "${SITEMAP_DASH_TITLE_TEST_SCRIPT}"
sitemap_dash_title_status=$?

echo ""
echo "=========================================="
echo "[13/34] 슬러그 중복 검출 회귀 테스트를 실행합니다: test_duplicate_slug.sh"
echo "=========================================="
bash "${DUPLICATE_SLUG_TEST_SCRIPT}"
duplicate_slug_test_status=$?

echo ""
echo "=========================================="
echo "[14/34] date 필드 필수 검출 회귀 테스트를 실행합니다: test_required_date_field.sh"
echo "=========================================="
bash "${REQUIRED_DATE_FIELD_TEST_SCRIPT}"
required_date_field_test_status=$?

echo ""
echo "=========================================="
echo "[15/34] img alt 속성 필수 검출 회귀 테스트를 실행합니다: test_img_alt_required.sh"
echo "=========================================="
bash "${IMG_ALT_REQUIRED_TEST_SCRIPT}"
img_alt_required_test_status=$?

echo ""
echo "=========================================="
echo "[16/34] title/meta_description 길이 검사 회귀 테스트를 실행합니다: test_meta_length.sh"
echo "=========================================="
bash "${META_LENGTH_TEST_SCRIPT}"
meta_length_test_status=$?

echo ""
echo "=========================================="
echo "[17/34] category → articleSection 매핑 회귀 테스트를 실행합니다: test_category_article_section.sh"
echo "=========================================="
bash "${CATEGORY_ARTICLE_SECTION_TEST_SCRIPT}"
category_article_section_test_status=$?

echo ""
echo "=========================================="
echo "[18/34] category 빈 값/공백 검출 회귀 테스트를 실행합니다: test_category_empty_field.sh"
echo "=========================================="
bash "${CATEGORY_EMPTY_FIELD_TEST_SCRIPT}"
category_empty_field_test_status=$?

echo ""
echo "=========================================="
echo "[19/34] 면책 문구 필수 검출 회귀 테스트를 실행합니다: test_disclaimer_required.sh"
echo "=========================================="
bash "${DISCLAIMER_REQUIRED_TEST_SCRIPT}"
disclaimer_required_test_status=$?

echo ""
echo "=========================================="
echo "[20/34] date 필드/파일명 날짜 불일치 검출 회귀 테스트를 실행합니다: test_date_filename_mismatch.sh"
echo "=========================================="
bash "${DATE_FILENAME_MISMATCH_TEST_SCRIPT}"
date_filename_mismatch_test_status=$?

echo ""
echo "=========================================="
echo "[21/34] title/meta_description 빈 값(따옴표 안 공백) 검출 회귀 테스트를 실행합니다: test_title_meta_empty_quoted.sh"
echo "=========================================="
bash "${TITLE_META_EMPTY_QUOTED_TEST_SCRIPT}"
title_meta_empty_quoted_test_status=$?

echo ""
echo "=========================================="
echo "[22/34] title/meta_description/keywords 필드 누락 검출 회귀 테스트를 실행합니다: test_required_title_meta_keywords_field.sh"
echo "=========================================="
bash "${REQUIRED_TITLE_META_KEYWORDS_FIELD_TEST_SCRIPT}"
required_title_meta_keywords_field_test_status=$?

echo ""
echo "=========================================="
echo "[23/34] keywords 빈 배열 검출 회귀 테스트를 실행합니다: test_keywords_empty_array.sh"
echo "=========================================="
bash "${KEYWORDS_EMPTY_ARRAY_TEST_SCRIPT}"
keywords_empty_array_test_status=$?

echo ""
echo "=========================================="
echo "[24/34] keywords 배열 항목 따옴표 검출 회귀 테스트를 실행합니다: test_keywords_unquoted_items.sh"
echo "=========================================="
bash "${KEYWORDS_UNQUOTED_ITEMS_TEST_SCRIPT}"
keywords_unquoted_items_test_status=$?

echo ""
echo "=========================================="
echo "[25/34] 파일명 형식 검출 회귀 테스트를 실행합니다: test_filename_format.sh"
echo "=========================================="
bash "${FILENAME_FORMAT_TEST_SCRIPT}"
filename_format_test_status=$?

echo ""
echo "=========================================="
echo "[26/34] posts/ 안 비-.md 파일 검출 회귀 테스트를 실행합니다: test_non_md_extension.sh"
echo "=========================================="
bash "${NON_MD_EXTENSION_TEST_SCRIPT}"
non_md_extension_test_status=$?

echo ""
echo "=========================================="
echo "[27/34] frontmatter 자체가 없는 글 검출 회귀 테스트를 실행합니다: test_missing_frontmatter.sh"
echo "=========================================="
bash "${MISSING_FRONTMATTER_TEST_SCRIPT}"
missing_frontmatter_test_status=$?

echo ""
echo "=========================================="
echo "[28/34] 홈 <lastmod>(HOME_LASTMOD) 계산 로직 회귀 테스트를 실행합니다: test_home_lastmod.sh"
echo "=========================================="
bash "${HOME_LASTMOD_TEST_SCRIPT}"
home_lastmod_test_status=$?

echo ""
echo "=========================================="
echo "[29/34] author Person/Organization 분기 회귀 테스트를 실행합니다: test_author_person_organization.sh"
echo "=========================================="
bash "${AUTHOR_PERSON_ORGANIZATION_TEST_SCRIPT}"
author_person_organization_test_status=$?

echo ""
echo "=========================================="
echo "[30/34] dateModified/updated 필드 분기 회귀 테스트를 실행합니다: test_date_modified_updated.sh"
echo "=========================================="
bash "${DATE_MODIFIED_UPDATED_TEST_SCRIPT}"
date_modified_updated_test_status=$?

echo ""
echo "=========================================="
echo "[31/34] keywords 콤마-문자열 분기 회귀 테스트를 실행합니다: test_keywords_comma_separated.sh"
echo "=========================================="
bash "${KEYWORDS_COMMA_SEPARATED_TEST_SCRIPT}"
keywords_comma_separated_test_status=$?

echo ""
echo "=========================================="
echo "[32/34] 320px 리플로우(WCAG 1.4.10) 회귀 테스트를 실행합니다: test_reflow_320px.sh"
echo "=========================================="
bash "${REFLOW_320PX_TEST_SCRIPT}"
reflow_320px_test_status=$?

echo ""
echo "=========================================="
echo "[33/34] JSON-LD 핵심 필드 값 검증(실제 산출물)을 실행합니다: test_jsonld_valid_schema.sh"
echo "=========================================="
bash "${JSONLD_VALID_SCHEMA_TEST_SCRIPT}"
jsonld_valid_schema_test_status=$?

echo ""
echo "=========================================="
echo "[34/34] git 브랜치 상태 점검을 실행합니다: check_git_branch_state.sh"
echo "=========================================="
bash "${GIT_BRANCH_STATE_CHECK_SCRIPT}"
git_branch_state_status=$?

if [ ${validate_status} -ne 0 ] || [ ${sitemap_status} -ne 0 ] || [ ${jsonld_status} -ne 0 ] || [ ${jsonld_validate_status} -ne 0 ] || [ ${sitemap_validate_status} -ne 0 ] || [ ${jsonld_required_fields_status} -ne 0 ] || [ ${domain_consistency_status} -ne 0 ] || [ ${posts_sitemap_status} -ne 0 ] || [ ${robots_validate_status} -ne 0 ] || [ ${color_palette_status} -ne 0 ] || [ ${split_keywords_status} -ne 0 ] || [ ${sitemap_dash_title_status} -ne 0 ] || [ ${duplicate_slug_test_status} -ne 0 ] || [ ${required_date_field_test_status} -ne 0 ] || [ ${img_alt_required_test_status} -ne 0 ] || [ ${meta_length_test_status} -ne 0 ] || [ ${category_article_section_test_status} -ne 0 ] || [ ${category_empty_field_test_status} -ne 0 ] || [ ${disclaimer_required_test_status} -ne 0 ] || [ ${date_filename_mismatch_test_status} -ne 0 ] || [ ${title_meta_empty_quoted_test_status} -ne 0 ] || [ ${required_title_meta_keywords_field_test_status} -ne 0 ] || [ ${keywords_empty_array_test_status} -ne 0 ] || [ ${keywords_unquoted_items_test_status} -ne 0 ] || [ ${filename_format_test_status} -ne 0 ] || [ ${non_md_extension_test_status} -ne 0 ] || [ ${missing_frontmatter_test_status} -ne 0 ] || [ ${home_lastmod_test_status} -ne 0 ] || [ ${author_person_organization_test_status} -ne 0 ] || [ ${date_modified_updated_test_status} -ne 0 ] || [ ${keywords_comma_separated_test_status} -ne 0 ] || [ ${reflow_320px_test_status} -ne 0 ] || [ ${jsonld_valid_schema_test_status} -ne 0 ] || [ ${git_branch_state_status} -ne 0 ]; then
  overall_status=1
fi

status_label() {
  if [ "$1" -eq 0 ]; then
    echo "성공"
  else
    echo "실패 (exit ${1})"
  fi
}

echo ""
echo "=========================================="
echo "오늘의 사이트 점검 결과"
echo "=========================================="
echo "1) 글 규칙 검증 (validate_posts.sh)     : $(status_label ${validate_status})"
echo "2) sitemap/robots 생성 (generate_sitemap.sh) : $(status_label ${sitemap_status})"
echo "3) JSON-LD 생성 (generate_jsonld.sh)     : $(status_label ${jsonld_status})"
echo "4) JSON-LD 유효성 검증 (seo/jsonld/*.json) : $(status_label ${jsonld_validate_status})"
echo "5) sitemap.xml 유효성 검증 (seo/sitemap.xml) : $(status_label ${sitemap_validate_status})"
echo "6) JSON-LD 필수 필드 검증 (seo/jsonld/*.json) : $(status_label ${jsonld_required_fields_status})"
echo "7) 도메인 일관성 검증 (sitemap.xml ↔ jsonld/*.json ↔ robots.txt) : $(status_label ${domain_consistency_status})"
echo "8) posts ↔ sitemap 글 목록 일치 검증 (posts/ ↔ sitemap.xml) : $(status_label ${posts_sitemap_status})"
echo "9) robots.txt 기본 구조 검증 (seo/robots.txt) : $(status_label ${robots_validate_status})"
echo "10) 색상 팔레트 일치 회귀 테스트 (test_color_palette.sh) : $(status_label ${color_palette_status})"
echo "11) split_keywords_items() 함수 동일성 회귀 테스트 (test_split_keywords.sh) : $(status_label ${split_keywords_status})"
echo "12) sitemap '--' 제목 주석 생략 회귀 테스트 (test_sitemap_dash_title.sh) : $(status_label ${sitemap_dash_title_status})"
echo "13) 슬러그 중복 검출 회귀 테스트 (test_duplicate_slug.sh) : $(status_label ${duplicate_slug_test_status})"
echo "14) date 필드 필수 검출 회귀 테스트 (test_required_date_field.sh) : $(status_label ${required_date_field_test_status})"
echo "15) img alt 속성 필수 검출 회귀 테스트 (test_img_alt_required.sh) : $(status_label ${img_alt_required_test_status})"
echo "16) title/meta_description 길이 검사 회귀 테스트 (test_meta_length.sh) : $(status_label ${meta_length_test_status})"
echo "17) category → articleSection 매핑 회귀 테스트 (test_category_article_section.sh) : $(status_label ${category_article_section_test_status})"
echo "18) category 빈 값/공백 검출 회귀 테스트 (test_category_empty_field.sh) : $(status_label ${category_empty_field_test_status})"
echo "19) 면책 문구 필수 검출 회귀 테스트 (test_disclaimer_required.sh) : $(status_label ${disclaimer_required_test_status})"
echo "20) date 필드/파일명 날짜 불일치 검출 회귀 테스트 (test_date_filename_mismatch.sh) : $(status_label ${date_filename_mismatch_test_status})"
echo "21) title/meta_description 빈 값 검출 회귀 테스트 (test_title_meta_empty_quoted.sh) : $(status_label ${title_meta_empty_quoted_test_status})"
echo "22) title/meta_description/keywords 필드 누락 검출 회귀 테스트 (test_required_title_meta_keywords_field.sh) : $(status_label ${required_title_meta_keywords_field_test_status})"
echo "23) keywords 빈 배열 검출 회귀 테스트 (test_keywords_empty_array.sh) : $(status_label ${keywords_empty_array_test_status})"
echo "24) keywords 배열 항목 따옴표 검출 회귀 테스트 (test_keywords_unquoted_items.sh) : $(status_label ${keywords_unquoted_items_test_status})"
echo "25) 파일명 형식 검출 회귀 테스트 (test_filename_format.sh) : $(status_label ${filename_format_test_status})"
echo "26) posts/ 안 비-.md 파일 검출 회귀 테스트 (test_non_md_extension.sh) : $(status_label ${non_md_extension_test_status})"
echo "27) frontmatter 자체가 없는 글 검출 회귀 테스트 (test_missing_frontmatter.sh) : $(status_label ${missing_frontmatter_test_status})"
echo "28) 홈 <lastmod>(HOME_LASTMOD) 계산 로직 회귀 테스트 (test_home_lastmod.sh) : $(status_label ${home_lastmod_test_status})"
echo "29) author Person/Organization 분기 회귀 테스트 (test_author_person_organization.sh) : $(status_label ${author_person_organization_test_status})"
echo "30) dateModified/updated 필드 분기 회귀 테스트 (test_date_modified_updated.sh) : $(status_label ${date_modified_updated_test_status})"
echo "31) keywords 콤마-문자열 분기 회귀 테스트 (test_keywords_comma_separated.sh) : $(status_label ${keywords_comma_separated_test_status})"
echo "32) 320px 리플로우(WCAG 1.4.10) 회귀 테스트 (test_reflow_320px.sh) : $(status_label ${reflow_320px_test_status})"
echo "33) JSON-LD 핵심 필드 값 검증(실제 산출물) (test_jsonld_valid_schema.sh) : $(status_label ${jsonld_valid_schema_test_status})"
echo "34) git 브랜치 상태 점검 (check_git_branch_state.sh) : $(status_label ${git_branch_state_status})"
echo "------------------------------------------"
if [ ${overall_status} -eq 0 ]; then
  echo "전체 결과: 모든 점검을 통과했습니다."
else
  echo "전체 결과: 하나 이상의 점검이 실패했습니다. 위 로그를 확인해 수정하세요."
fi

exit ${overall_status}
