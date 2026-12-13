import {createHash} from 'node:crypto'
import {isOpenUI, colors} from './openui-code.mjs'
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
  assert.equal(svg, readFileSync(new URL((name === 'openui-apple' ? '../Sources/Playground/' : './icons/') + name + '.svg', import.meta.url), 'utf8'), name)
  assert.match(svg, /^<svg /)
  assert.doesNotMatch(svg, /<script|<foreignObject|href=/i)
}
assert.equal(read('assistant.js'), readFileSync(new URL('./assistant.js', import.meta.url),'utf8'))
console.log('Checked', Object.keys(pages).length, 'assistant pages and all local icons')

assert.equal(read('openui-code.mjs'), readFileSync(new URL('./openui-code.mjs', import.meta.url),'utf8'))
const sample = String.raw`root = Button("Pay \"$12\" <now>", @Set($total, 3.25)) // $ignored`
assert.deepEqual(Array.from(colors(sample), ({start, end, kind}) => [sample.slice(start, end), kind]), [
  ['root', 'keywords'], ['Button', 'other-class-names'],
  [String.raw`"Pay \"$12\" <now>"`, 'strings'], ['@Set', 'keywords'],
  ['$total', 'project-instance-variables-and-globals'], ['3.25', 'numbers'], ['// $ignored', 'comments']
])
assert.ok(!isOpenUI('let model = try AppleDocument()'))
for (const [page, count] of Object.entries({examples: 30, components: 53, streaming: 3})) {
  const content = JSON.parse(read('data/documentation/openuiapple/' + page + '.json'))
  const blocks = content.primaryContentSections[0].content.filter(item => item.type === 'codeListing')
  assert.equal(blocks.filter(block => isOpenUI(block.code.join('\n'))).length, count, page)
}
console.log('Checked all 86 OpenUI code blocks')

const comparison = pages["documentation/openuiapple/components"]
assert.ok(comparison.includes("| Tables | Table | Col, EditableTable |"))
function mediaFile(url) {
  const resource = new URL('../docs' + url, import.meta.url)
  const bytes = readFileSync(resource)
  assert.equal(resource.searchParams.get('v'), createHash('sha256').update(bytes).digest('hex').slice(0, 12))
  return resource.pathname.split('/').pop()
}
const gallery = JSON.parse(read('data/documentation/openuiapple/examples.json'))
const seen = new Set()
let current
for (const item of gallery.primaryContentSections[0].content) {
  if (item.type === 'heading' && item.level === 3) {
    assert.equal(current, undefined)
    current = item.text
  }
  for (const image of (item.inlineContent || []).filter(part => part.type === 'image')) {
    assert.ok(current && !seen.has(image.identifier), image.identifier)
    const ref = gallery.references[image.identifier]
    // A JPEG turns the transparent corners of a captured window white.
    assert.ok(image.identifier.endsWith('.png'), current)
    for (const {url} of ref.variants) {
      const png = readFileSync(new URL('../docs' + url, import.meta.url))
      assert.equal(png.toString('ascii', 1, 4), 'PNG')
      assert.equal(png[25], 6, 'Expected RGBA window capture for ' + url)
    }
    assert.ok(ref.alt.trim(), current)
    assert.deepEqual(ref.variants.map(v => mediaFile(v.url)).sort(),
      [image.identifier, image.identifier.replace('.', '~dark.')].sort(), current)
    for (const {url} of ref.variants) {
      const file = mediaFile(url)
      assert.deepEqual(readFileSync(new URL('../docs' + url, import.meta.url)),
        readFileSync(new URL('../Sources/OpenUIApple/OpenUIApple.docc/Resources/' + file, import.meta.url)), file)
    }
    seen.add(image.identifier)
    current = undefined
  }
  if (item.type === 'codeListing') assert.equal(current, undefined, 'Missing capture for ' + current)
}
assert.equal(seen.size, 30)
for (const file of ['SignupDevices.png', 'StudioMac.png', 'DeliveryLive.png', 'OfficeDevices.png', 'RentalDevices.png', 'KyotoDevices.png', 'Wrist.png', 'RunActivity.png']) assert.ok(overview.includes(file), file)
const readme = readFileSync(new URL('../README.md', import.meta.url), 'utf8')
assert.ok(readme.includes('./scripts/playground.sh'))
assert.ok(readme.indexOf('## Install') < readme.indexOf('## Examples'))
assert.ok(readme.indexOf('import OpenUIApple') < readme.indexOf('git clone'))
const badges = [...readme.matchAll(/src="https:\/\/img\.shields\.io\/badge\/([^"]+)"/g)].map(m => decodeURIComponent(m[1]))
for (const badge of ['AppKit-macOS 14+', 'WidgetKit-macOS 14+', 'WidgetKit-iOS & iPadOS 17+', 'WidgetKit-watchOS 10+', 'WidgetKit-visionOS 26+']) {
  assert.ok(badges.some(name => name.startsWith(badge + '-')), 'Missing compatibility badge: ' + badge)
}
assert.ok(overview.includes('### Use an answer in Shortcuts'))
assert.ok(overview.includes('IntentPair.png'))
const version = '1.0.0'
const dependency = '.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", from: "' + version + '")'
assert.ok(readme.includes(dependency) && readme.includes('/releases/tag/' + version))
assert.ok(pages['documentation/openuiapple/gettingstarted'].includes(dependency))
assert.ok(index.includes('Release ' + version))
assert.ok(read('assistant.js').includes('from version ' + version))
assert.equal(read('assistant.js'), readFileSync(new URL('./assistant.js', import.meta.url), 'utf8'))
assert.ok(readme.includes('OpenUIAppleWidgets') && readme.includes('⌘F') && readme.includes('Option-click'))
assert.equal(readFileSync(new URL('../assets/readme/Edits.gif', import.meta.url)).toString('ascii', 0, 6), 'GIF89a')
assert.ok(overview.includes('ListeningDevices.png'))
const hero = JSON.parse(read('data/documentation/openuiapple.json')).references['ListeningDevices.png']
assert.deepEqual(hero.variants.map(v => mediaFile(v.url)).sort(), ['ListeningDevices.png', 'ListeningDevices~dark.png'])
for (const file of ['ListeningDevices.png', 'ListeningDevices~dark.png']) {
  assert.ok(readme.includes('Sources/OpenUIApple/OpenUIApple.docc/Resources/' + file))
}
for (const page of ['gettingstarted', 'examples']) {
  assert.ok(pages['documentation/openuiapple/' + page].includes('./scripts/playground.sh'))
}
const guide = JSON.parse(read('data/documentation/openuiapple/gettingstarted.json'))
const layouts = guide.references['WidgetLayouts.png'].variants
assert.deepEqual(layouts.map(v => mediaFile(v.url)), ['WidgetLayouts.png'])
assert.deepEqual(readFileSync(new URL('../docs' + layouts[0].url, import.meta.url)),
  readFileSync(new URL('../Sources/OpenUIApple/OpenUIApple.docc/Resources/WidgetLayouts.png', import.meta.url)))
const guideContent = JSON.stringify(guide.primaryContentSections)
for (const text of ['Choose-a-widget-layout', 'Bike return', 'Venue capacity', 'Coffee stock', 'Festival planner', 'Studio metrics', 'AnswerVisual.progress']) {
  assert.ok(guideContent.includes(text), 'Missing widget guide content: ' + text)
}
for (const name of ['InspectField', 'WidgetStudio', 'LivePreview', 'Calendar', 'Plot', 'FilePreview']) {
  const images = guide.references[name + '.png'].variants
  assert.deepEqual(images.map(v => mediaFile(v.url)).sort(), [name + '.png', name + '~dark.png'])
  for (const {url} of images) {
    assert.deepEqual(readFileSync(new URL('../docs' + url, import.meta.url)),
      readFileSync(new URL('../Sources/OpenUIApple/OpenUIApple.docc/Resources/' + mediaFile(url), import.meta.url)))
  }
}
console.log('Checked 36 screenshot pairs, README and device guide')
for (const name of ['signup', 'kyoto', 'expense', 'invoice', 'lease']) {
  assert.ok(overview.includes('/' + name + '.pdf'), name)
  assert.deepEqual(readFileSync(new URL('../docs/' + name + '.pdf', import.meta.url)),
    readFileSync(new URL('../Sources/OpenUIApple/OpenUIApple.docc/Resources/' + name + '.pdf', import.meta.url)))
}
assert.ok(overview.includes('/documentation/openuiapple/#Where-the-answer-can-go'))
const recording = JSON.parse(read('data/documentation/openuiapple.json')).references['Delivery.mp4']
assert.equal(recording.type, 'video')
assert.ok(overview.includes(recording.variants[0].url))
assert.deepEqual(readFileSync(new URL('../docs' + recording.variants[0].url, import.meta.url)),
  readFileSync(new URL('../Sources/OpenUIApple/OpenUIApple.docc/Resources/Delivery.mp4', import.meta.url)))
