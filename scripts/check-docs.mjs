import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'

const read = path => readFileSync(new URL('../docs/' + path, import.meta.url), 'utf8')
const pages = JSON.parse(read('context.json'))
const index = read('llms.txt')
const full = read('llms-full.txt')
const overview = pages['documentation/openuiapple']
assert.ok(overview.includes('/documentation/openuiapple/gettingstarted/'))
assert.ok(overview.includes('AnswerFlow.svg'))
assert.equal(read('brand.js'), readFileSync(new URL('./brand.js', import.meta.url),'utf8'))
for (const [key, content] of Object.entries(pages)) {
  assert.equal(read('markdown/' + key + '.txt'), content)
  assert.ok(content.startsWith('# ') && content.includes('/OpenUIApple/' + key + '/'), key)
  assert.ok(index.includes('/OpenUIApple/' + key + '/'), key)
  assert.ok(full.includes(content), key)
  assert.doesNotMatch(content, /\[undefined\]|\/private\/tmp\/|\/Users\//)
}
for (const name of ['openui-apple', 'openai', 'claude-color', 'codex-color', 'cursor', 'github']) {
  const svg = read('icons/' + name + '.svg')
  assert.match(svg, /^<svg /)
  assert.doesNotMatch(svg, /<script|<foreignObject|href=/i)
}
assert.equal(read('assistant.js'), readFileSync(new URL('./assistant.js', import.meta.url),'utf8'))
console.log('Checked', Object.keys(pages).length, 'assistant pages and all local icons')
