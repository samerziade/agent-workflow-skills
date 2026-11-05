'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { greet } = require('../bin/greet.js');

test('greets the given name', () => {
  assert.equal(greet('Ada'), 'Hello, Ada!');
});

test('greets the world by default', () => {
  assert.equal(greet(), 'Hello, world!');
});
