#!/bin/bash
# Builds the library into the app: SlidePace/Resources/Library/library.js and index.html
cd "$(dirname "$0")" && [ -d node_modules ] || npm ci --silent
OUT=../SlidePace/Resources/Library
node_modules/.bin/esbuild src/main.js --bundle --minify --target=safari17 --legal-comments=none --outfile=$OUT/library.js --log-level=warning && cp src/index.html $OUT/index.html && ls -la $OUT/library.js | awk '{print $5}'
