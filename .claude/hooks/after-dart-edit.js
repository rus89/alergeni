#!/usr/bin/env node
// ABOUTME: Formats one edited Dart file and runs only its focused test.
// ABOUTME: Validates project containment before invoking Dart and Flutter tools.

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

function fail(message) {
  process.stderr.write(`after-dart-edit: ${message}\n`);
  process.exitCode = 2;
}

function isInside(root, candidate) {
  const relative = path.relative(root, candidate);
  return relative === '' ||
    (!path.isAbsolute(relative) && relative !== '..' && !relative.startsWith(`..${path.sep}`));
}

function existingRegularFileInside(root, candidate) {
  try {
    const realPath = fs.realpathSync(candidate);
    if (!realPath.endsWith('.dart') || !isInside(root, realPath) || !fs.statSync(realPath).isFile()) return null;
    return realPath;
  } catch {
    return null;
  }
}

function isInsideTestTree(root, candidate) {
  return path.relative(root, candidate).startsWith(`test${path.sep}`);
}

function run(program, args, label, cwd) {
  // Claude reports stderr for failed PostToolUse hooks, including Flutter assertions.
  const result = spawnSync(program, args, { cwd, stdio: ['ignore', 2, 2] });
  if (result.error) {
    fail(`${label} could not start: ${result.error.message}`);
    return false;
  }
  if (result.status !== 0) {
    const reason = result.signal ? `signal ${result.signal}` : `exit code ${result.status}`;
    fail(`${label} failed with ${reason}.`);
    return false;
  }
  return true;
}

let payload;
try {
  payload = JSON.parse(fs.readFileSync(0, 'utf8'));
} catch (error) {
  fail(`could not read hook JSON: ${error.message}`);
  return;
}

const filePath = payload && payload.tool_input && payload.tool_input.file_path;
if (typeof filePath !== 'string' || !filePath.endsWith('.dart')) process.exit(0);

const projectDirectory = process.env.CLAUDE_PROJECT_DIR;
if (!projectDirectory) {
  fail('CLAUDE_PROJECT_DIR is not set.');
  return;
}

let projectRoot;
try {
  projectRoot = fs.realpathSync(projectDirectory);
  if (!fs.statSync(projectRoot).isDirectory()) {
    fail('CLAUDE_PROJECT_DIR is not a directory.');
    return;
  }
} catch (error) {
  fail(`cannot resolve CLAUDE_PROJECT_DIR: ${error.message}`);
  return;
}

let inputPath;
if (path.isAbsolute(filePath)) {
  inputPath = filePath;
} else if (typeof payload.cwd === 'string' && path.isAbsolute(payload.cwd)) {
  inputPath = path.resolve(payload.cwd, filePath);
} else {
  fail('relative file_path requires an absolute cwd in the hook payload.');
  return;
}

const dartFile = existingRegularFileInside(projectRoot, inputPath);
if (!dartFile) process.exit(0);

const projectRelativePath = path.relative(projectRoot, dartFile);
if (!run('dart', ['format', dartFile], 'dart format', projectRoot)) return;

let testFile = null;
if (path.basename(dartFile).endsWith('_test.dart') && isInsideTestTree(projectRoot, dartFile)) {
  testFile = dartFile;
} else if (projectRelativePath.startsWith(`lib${path.sep}`)) {
  const mirroredRelativePath = path.join(
    'test',
    `${projectRelativePath.slice(`lib${path.sep}`.length).replace(/\.dart$/, '')}_test.dart`,
  );
  const mirroredTest = existingRegularFileInside(projectRoot, path.join(projectRoot, mirroredRelativePath));
  if (mirroredTest && isInsideTestTree(projectRoot, mirroredTest)) testFile = mirroredTest;
}

if (testFile) {
  const testPath = path.relative(projectRoot, testFile);
  run('flutter', ['test', '--no-pub', testPath], 'focused Flutter test', projectRoot);
}
