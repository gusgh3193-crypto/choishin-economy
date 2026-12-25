# render-check-*.png 중복 파일 조사 보고 (2026-12-25)

- 작성: 개발팀
- 지시자: 마스터 (2026-12-25)
- 목적: design/ 디렉토리의 `render-check-*.png` 파일 중 "날짜(파일명)는 다르지만 바이트 단위로
  내용이 완전히 동일한" 중복 파일이 실제로 존재하는지 독립적으로 재검증하고, 규모와 발생 원인을
  기록한다. **이 문서는 조사 기록용이며, 어떤 기존 파일도 삭제·수정하지 않았다.**

## (a) 실행한 명령과 전체 출력

### 명령 1

```
cd /home/user/choishin-economy
md5sum design/render-check-*.png | sort
```

### 출력 1 (복붙, 생략 없음)

```
0a058b7d379cfecd863451724ccb5f0d  design/render-check-2026-12-18-og-image-1200x630.png
0c9e270878ce0673159bf2790ae8968c  design/render-check-2026-11-27-desktop.png
0c9e270878ce0673159bf2790ae8968c  design/render-check-2026-12-15-post-desktop-1280.png
10d81a385f5580ba01041687250f6ddf  design/render-check-2026-11-28-overflow-test-desktop-1280.png
10d81a385f5580ba01041687250f6ddf  design/render-check-2026-11-29-overflow-test-desktop-1280.png
10d81a385f5580ba01041687250f6ddf  design/render-check-2026-11-30-overflow-test-desktop-1280.png
10d81a385f5580ba01041687250f6ddf  design/render-check-2026-12-08-overflow-test-desktop-1280.png
10d81a385f5580ba01041687250f6ddf  design/render-check-2026-12-13-overflow-test-desktop-1280.png
10d81a385f5580ba01041687250f6ddf  design/render-check-2026-12-14-overflow-test-desktop-1280.png
19b844318621c1f03c4c72014c492058  design/render-check-2026-11-27-mobile.png
19b844318621c1f03c4c72014c492058  design/render-check-2026-12-15-post-mobile-375.png
3c53a174d8740399df4f3caae60b4aaf  design/render-check-2026-12-16-post-desktop-1280.png
4eb504fdea27079f1fccf9914b13d859  design/render-check-2026-12-17-post-tablet-768.png
5f1cdc33d88f53cb98b0b44575b37fb5  design/render-check-2026-11-17-card-reconciled-1x1.png
6bc6af5223ffaa7f0c712f04273b296f  design/render-check-2026-11-30-reconciled-test-mobile-375.png
6bc6af5223ffaa7f0c712f04273b296f  design/render-check-2026-12-08-reconciled-test-mobile-375.png
6bc6af5223ffaa7f0c712f04273b296f  design/render-check-2026-12-13-reconciled-test-mobile-375.png
6bc6af5223ffaa7f0c712f04273b296f  design/render-check-2026-12-14-reconciled-test-mobile-375.png
6f22e21270241d4b00b4e1d2550e8e88  design/render-check-2026-11-17-card-reconciled-4x5.png
8aa0e45e6681df2fe4826f08de4cb9e8  design/render-check-2026-11-29-reconciled-test-mobile-375.png
8cdce363c714c5c74d9888bdacf925c6  design/render-check-2026-11-16-desktop.png
8fc2ae117d91e604e227d64ad711b859  design/render-check-2026-11-17-card-template-4x5.png
9746c1b365cc1cf8adcd990b57e42d08  design/render-check-2026-11-17-card-template-1x1.png
a7e4006e49cfdd382d5323194e4087e4  design/render-check-2026-11-28-overflow-test-mobile-375.png
a7e4006e49cfdd382d5323194e4087e4  design/render-check-2026-11-29-overflow-test-mobile-375.png
a7e4006e49cfdd382d5323194e4087e4  design/render-check-2026-11-30-overflow-test-mobile-375.png
a7e4006e49cfdd382d5323194e4087e4  design/render-check-2026-12-08-overflow-test-mobile-375.png
a7e4006e49cfdd382d5323194e4087e4  design/render-check-2026-12-13-overflow-test-mobile-375.png
a7e4006e49cfdd382d5323194e4087e4  design/render-check-2026-12-14-overflow-test-mobile-375.png
ab74454399163e48bae9c752815b811b  design/render-check-2026-11-29-reconciled-test-desktop-1280.png
b341b5ca9a058294943ee47d9f37e64b  design/render-check-2026-11-28-reconciled-test-mobile-375.png
cb830b20d226f93ab106153cd96c3de6  design/render-check-2026-12-20-favicon-16-32.png
ce25eb867d1fe7e02adb709d57c09232  design/render-check-2026-11-28-reconciled-test-desktop-1280.png
d3d5ad4e973c67df7e0fc084c93db941  design/render-check-2026-11-18-reflow-320px.png
ede79ec566abf248f610b1da6d572cf8  design/render-check-2026-11-16-mobile.png
f6a1fb922a5bef63b492e275dc3a726e  design/render-check-2026-11-30-reconciled-test-desktop-1280.png
f6a1fb922a5bef63b492e275dc3a726e  design/render-check-2026-12-08-reconciled-test-desktop-1280.png
f6a1fb922a5bef63b492e275dc3a726e  design/render-check-2026-12-13-reconciled-test-desktop-1280.png
f6a1fb922a5bef63b492e275dc3a726e  design/render-check-2026-12-14-reconciled-test-desktop-1280.png
f77853a2e98d835073fbd23935d85d3f  design/render-check-2026-12-16-post-mobile-375.png
```

마스터가 보고한 현상(날짜가 다른데 내용이 바이트 단위로 동일한 파일이 다수 존재)을
독립적으로 재현했다 — 확인됨.

### 명령 2 (집계 검증)

```
echo "=== 전체 파일 수 ==="
ls design/render-check-*.png | wc -l
echo "=== 고유 해시 수 ==="
md5sum design/render-check-*.png | awk '{print $1}' | sort -u | wc -l
echo "=== 중복(해시가 2개 이상 파일에 나타남) 그룹 수와 파일 수 ==="
md5sum design/render-check-*.png | awk '{print $1}' | sort | uniq -c | awk '$1>1'
```

### 출력 2

```
=== 전체 파일 수 ===
40
=== 고유 해시 수 ===
22
=== 중복(해시가 2개 이상 파일에 나타남) 그룹 수와 파일 수 ===
      2 0c9e270878ce0673159bf2790ae8968c
      6 10d81a385f5580ba01041687250f6ddf
      2 19b844318621c1f03c4c72014c492058
      4 6bc6af5223ffaa7f0c712f04273b296f
      6 a7e4006e49cfdd382d5323194e4087e4
      4 f6a1fb922a5bef63b492e275dc3a726e
```

## (b) 중복 그룹별 파일 목록과 해시

전체 `render-check-*.png` 파일 40개 중 고유 해시는 22개이며, 그중 6개 해시가 2개 이상
파일에서 중복된다. 즉 **중복 그룹 6개, 중복에 포함된 총 파일 수 24개**이고, 각 그룹의
"최초 1개"를 제외한 **낭비 파일(사실상 사본) 수는 18개**다 (24개 − 6개 그룹 = 18개).

| 그룹 | md5 해시 | 파일 수 | 파일 목록 |
|---|---|---|---|
| 1 | `0c9e270878ce0673159bf2790ae8968c` | 2 | `render-check-2026-11-27-desktop.png`, `render-check-2026-12-15-post-desktop-1280.png` |
| 2 | `10d81a385f5580ba01041687250f6ddf` | 6 | `render-check-2026-11-28-overflow-test-desktop-1280.png`, `render-check-2026-11-29-overflow-test-desktop-1280.png`, `render-check-2026-11-30-overflow-test-desktop-1280.png`, `render-check-2026-12-08-overflow-test-desktop-1280.png`, `render-check-2026-12-13-overflow-test-desktop-1280.png`, `render-check-2026-12-14-overflow-test-desktop-1280.png` |
| 3 | `19b844318621c1f03c4c72014c492058` | 2 | `render-check-2026-11-27-mobile.png`, `render-check-2026-12-15-post-mobile-375.png` |
| 4 | `6bc6af5223ffaa7f0c712f04273b296f` | 4 | `render-check-2026-11-30-reconciled-test-mobile-375.png`, `render-check-2026-12-08-reconciled-test-mobile-375.png`, `render-check-2026-12-13-reconciled-test-mobile-375.png`, `render-check-2026-12-14-reconciled-test-mobile-375.png` |
| 5 | `a7e4006e49cfdd382d5323194e4087e4` | 6 | `render-check-2026-11-28-overflow-test-mobile-375.png`, `render-check-2026-11-29-overflow-test-mobile-375.png`, `render-check-2026-11-30-overflow-test-mobile-375.png`, `render-check-2026-12-08-overflow-test-mobile-375.png`, `render-check-2026-12-13-overflow-test-mobile-375.png`, `render-check-2026-12-14-overflow-test-mobile-375.png` |
| 6 | `f6a1fb922a5bef63b492e275dc3a726e` | 4 | `render-check-2026-11-30-reconciled-test-desktop-1280.png`, `render-check-2026-12-08-reconciled-test-desktop-1280.png`, `render-check-2026-12-13-reconciled-test-desktop-1280.png`, `render-check-2026-12-14-reconciled-test-desktop-1280.png` |

나머지 16개 파일은 해시가 유일하며(예: `2026-11-16-desktop/mobile`, `2026-11-17-card-*`,
`2026-11-18-reflow-320px`, `2026-11-29-reconciled-test-mobile-375`,
`2026-11-28/29-reconciled-test-desktop-1280`, `2026-12-16-post-*`,
`2026-12-17-post-tablet-768`, `2026-12-18-og-image-1200x630`,
`2026-12-20-favicon-16-32`), 실제로 내용이 달라졌거나 새로 캡처된 것으로 보이며 이번
조사의 "중복"에는 해당하지 않는다.

**요약: 총 파일 40개 중 24개가 6개 그룹으로 중복되어 있고, 그중 18개가 이전 파일과 바이트
단위로 동일한 사본(낭비)이다.**

## (c) 중복 발생 원인 추정

날짜별 daily-logs(`daily-logs/2026-11-28.md`, `2026-11-29.md`, `2026-11-30.md`,
`2026-12-08.md`, `2026-12-13.md`, `2026-12-14.md` 등)를 보면, 디자인팀이 "overflow-test"와
"reconciled-test" 화면을 여러 날짜에 걸쳐 반복 점검하면서, 레이아웃이나 콘텐츠에 실제 변화가
없었음에도 매번 스크린샷을 새로 캡처하고 그날 날짜가 들어간 새 파일명으로 저장·커밋해온
것으로 보인다. 도구(브라우저/렌더러)가 동일한 입력(HTML/CSS)을 동일한 뷰포트로 재렌더링하면
픽셀 단위로 동일한 PNG가 나오는 것은 자연스러운 결과이며, 문제는 그 결과물을 "기존 파일 재사용
또는 변화 없음 기록"으로 처리하지 않고 매번 새 파일로 다시 커밋해온 관례에 있다. 즉 디자인팀의
기록상 "재캡처"는 실제로 수행됐을 가능성이 높지만(렌더링 자체를 다시 한 것으로 보임), 그 결과가
이전과 완전히 같았음에도 이를 별도 자산으로 다시 저장한 것이 디스크 공간과 저장소 이력을
불필요하게 늘린 원인으로 추정된다.

## (d) 향후 제안

- 변화 없는 재확인 시, 새 PNG를 다시 커밋하지 말고 "기존
  `render-check-YYYY-MM-DD-*.png`와 바이트 단위로 동일, 변화 없음"이라고 **텍스트로만**
  daily-log/점검 기록에 남긴다.
- 불가피하게 재캡처가 필요한 경우(예: 증거 보존 목적)에도, 커밋 전에 `md5sum`으로 직전 파일과
  비교해 동일하면 새 파일을 커밋하지 않는 것을 기본 절차로 한다.

## 참고: 삭제하지 않은 이유

`daily-logs/2026-11-16.md`, `2026-11-17.md`, `2026-11-18.md`, `2026-11-25.md`,
`2026-11-27.md`, `2026-12-05.md`, `2026-12-08.md`, `2026-12-13.md`, `2026-12-14.md`,
`2026-12-15.md`, `2026-12-16.md`, `2026-12-17.md`, `2026-12-18.md`, `2026-12-20.md`,
`2026-12-21.md`, `2026-12-22.md`, `2026-12-23.md`, 그리고
`design/review-2026-09-13-interest-rate-impact.md`가 위 `render-check-*.png` 파일들을
각 날짜의 확인 증거로 경로명으로 직접 인용하고 있다. 따라서 이번 지시 범위에서는 중복 파일을
삭제하거나 수정하지 않았으며, 삭제 여부는 사장/마스터의 별도 결정이 필요하다.
