#!/usr/bin/env node
'use strict';

function greet(name) {
  return `Hello, ${name || 'world'}!`;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  if (args.includes('--help')) {
    console.log('Usage: greet [name]');
    process.exit(0);
  }
  console.log(greet(args[0]));
}

module.exports = { greet };
