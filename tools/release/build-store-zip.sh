#!/bin/bash
# 크롬 웹스토어에 올릴 zip 을 만든다 (커밋된 HEAD 기준).
#   bash tools/release/build-store-zip.sh            → ~/Downloads/neisshot-store-<버전>.zip
#   bash tools/release/build-store-zip.sh <출력.zip>
# · 들어가는 것: 확장 실행 파일만 (manifest·background·sidepanel·neis-pages·index.html·images)
# · 빼는 것: tools/ (모의 나이스·개발 루프), docs/, .gitignore,
#   dev-tools.js (개발용 칸·자동 입력 로그 파일) 와 sidepanel.html 의 그 스크립트 줄: 배포판은 로그를 남기지 않는다
# · manifest: 모의 나이스용 http://127.0.0.1/* 권한을 빼고, key·version_name 은 넣지 않는다
# · 커밋 안 된 변경이 있으면 멈춘다 (올린 판과 저장소가 어긋나지 않게)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
if [ -n "$(git status --porcelain -- manifest.json background.js sidepanel.js sidepanel.html neis-pages.js dev-tools.js index.html images)" ]; then
  echo "커밋 안 된 변경이 있습니다. 먼저 커밋하세요."; exit 1
fi
VER=$(python3 -c "import json;print(json.load(open('manifest.json'))['version'])")
OUT=${1:-"$HOME/Downloads/neisshot-store-$VER.zip"}
TMP=$(mktemp -d)
git archive --format=tar HEAD manifest.json background.js sidepanel.js sidepanel.html neis-pages.js index.html images | tar -x -C "$TMP"
python3 - "$TMP/sidepanel.html" <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding='utf-8').read()
tag = '<script src="dev-tools.js"></script>'
assert s.count(tag) == 1, 'sidepanel.html 에 dev-tools.js 줄이 없습니다'
open(p, 'w', encoding='utf-8').write('\n'.join(l for l in s.split('\n') if l.strip() != tag))
print('sidepanel.html: dev-tools.js 줄 뺌')
PY
python3 - "$TMP/manifest.json" <<'PY'
import json, sys
p = sys.argv[1]; m = json.load(open(p))
m['host_permissions'] = [h for h in m.get('host_permissions', []) if not h.startswith('http://127.0.0.1')]
for k in ('key', 'version_name'): m.pop(k, None)
json.dump(m, open(p, 'w'), ensure_ascii=False, indent=2)
print('version', m['version'], '| host_permissions', m['host_permissions'])
PY
rm -f "$OUT"
(cd "$TMP" && zip -qr -X "$OUT" . -x '.DS_Store')
rm -rf "$TMP"
echo "만듦: $OUT ($(git rev-parse --short HEAD))"
unzip -l "$OUT" | tail -n +4 | sed '$d' | sed '$d'
