const fs = require('node:fs');
const path = require('node:path');

const target = path.join(
  process.cwd(),
  'node_modules/expo/node_modules/@expo/cli/build/src/utils/npm.js'
);

// Open once and keep the same file descriptor for validation, reading and writing.
// O_NOFOLLOW prevents following a replaced symbolic link at the target path.
const noFollow = fs.constants.O_NOFOLLOW || 0;
let fd;

try {
  fd = fs.openSync(target, fs.constants.O_RDWR | noFollow);
  if (!fs.fstatSync(fd).isFile()) {
    throw new Error('Expo CLI tarball extractor is not a regular file.');
  }

  let source = fs.readFileSync(fd, 'utf8');

  // Expo SDK 54 uses the tar v7 Node-stream pipeline signature.
  // tar v8 accepts the input stream in options and returns a Promise.
  const legacyCall = /await pipeline\\(stream, transformStream, \\(0, _tar\\(\\)\\.extract\\)\\(\\{([\\s\\S]*?)\\}, fileList\\)\\);/m;

  if (!legacyCall.test(source)) {
    const start = source.indexOf('async function extractNpmTarballAsync');
    const excerpt = start === -1 ? source.slice(0, 2500) : source.slice(start, start + 1800);
    console.error('Unexpected Expo CLI extractor implementation:\\n' + excerpt);
    throw new Error('Expo CLI tar v7 extraction call did not match; refusing to modify unknown code.');
  }

  source = source.replace(legacyCall, (_match, options) => {
    return 'const tar8Extraction = (0, _tar().extract)({\\n' +
      '        input: transformStream,\\n' +
      options +
      '      }, fileList);\\n' +
      '      await Promise.all([pipeline(stream, transformStream), tar8Extraction]);';
  });

  const output = Buffer.from(source, 'utf8');
  fs.ftruncateSync(fd, 0);
  fs.writeSync(fd, output, 0, output.length, 0);
  fs.fsyncSync(fd);
  console.log('Patched Expo SDK 54 extractor: tar v8 input stream API with preserved fileList and options.');
} catch (error) {
  if (error && error.code === 'ENOENT') {
    throw new Error('Expo CLI tarball extractor not found: ' + target);
  }
  throw error;
} finally {
  if (fd !== undefined) fs.closeSync(fd);
}
