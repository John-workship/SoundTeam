const fs = require('node:fs');
const path = require('node:path');

const target = path.join(
  process.cwd(),
  'node_modules/expo/node_modules/@expo/cli/build/src/utils/npm.js'
);

if (!fs.existsSync(target)) {
  throw new Error('Expo CLI tarball extractor not found: ' + target);
}

let source = fs.readFileSync(target, 'utf8');
const legacyCall = /await pipeline\(\s*stream,\s*transformStream,\s*(?<extract>(?:\(0,\s*)?[\w$]+(?:\.[\w$]+)*\.extract(?:\))?)\(\s*\{(?<options>[\s\S]*?)\},\s*fileList\s*\)\s*\);/m;

if (!legacyCall.test(source)) {
  const hits = [...source.matchAll(/.{0,500}(?:fileList|tarExtract|\.extract\().{0,900}/gs)]
    .slice(0, 5)
    .map((m) => m[0]);
  console.error('Expo CLI extractor source did not match expected form. Relevant source follows:');
  for (const hit of hits) console.error('\n--- EXCERPT ---\n' + hit);
  throw new Error('Expo CLI tar extraction call did not match; inspect excerpts above before modifying code.');
}

source = source.replace(legacyCall, (_match, ...args) => {
  const groups = args.at(-1);
  const extract = groups.extract;
  const options = groups.options;
  return 'const tar8Extraction = ' + extract + '({\n' +
    '        input: require("node:stream").Readable.toWeb(transformStream),\n' +
    '        ' + options + '\n' +
    '        filter: fileList.length\n' +
    '          ? (entryPath, entry) => fileList.includes(entryPath) && (!filter || filter(entryPath, entry))\n' +
    '          : filter,\n' +
    '      });\n' +
    '      await Promise.all([pipeline(stream, transformStream), tar8Extraction]);';
});

fs.writeFileSync(target, source);
console.log('Patched Expo SDK 54 tar extraction to use tar 8 Web Streams API.');
