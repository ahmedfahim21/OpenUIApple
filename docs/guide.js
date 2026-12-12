const byId = id => document.getElementById(id)
const hints = [
  'Check a second task during replay. The meter updates from 34% to 67%.',
  'Edit the name and switch to PDFKit. Export preserves the form fields.',
  'The same values drive a bar chart and a scrollable native table.',
  'This list shows the pin data. Run the Walking tour example on a Mac to open the interactive map.',
  'Reveal the answer to toggle local state with @Set.'
]
function showExample(index) {
  const sample = examples[index]
  const program = byId('program')
  program.replaceChildren()
  for (const part of sample.source.split(/("[^"]*"|\$\w+|@?\b[A-Z]\w*)/g)) {
    const token = document.createElement('span')
    token.className = part.startsWith('"') ? 'str' : part.startsWith('$') ? 'binding' : /^@?[A-Z]/.test(part) ? 'name' : ''
    token.textContent = part
    program.append(token)
  }
  byId('caption').textContent = index === 3 ? 'MapKit · Pin data' : 'AppKit · Native capture'
  byId('hint').textContent = hints[index]
  const preview = byId('preview')
  preview.replaceChildren()
  preview.classList.toggle('tall', index === 2)
  if (index === 3) {
    const list = document.createElement('ol')
    for (const row of JSON.parse(sample.source.match(/Map\((.*)\)/)[1])) {
      const item = document.createElement('li')
      item.textContent = row.join('  ·  ')
      list.append(item)
    }
    preview.append(list)
  } else {
    const img = new Image()
    img.alt = sample.title + ' rendered by the AppKit playground'
    img.src = 'example-' + index + '.png'
    preview.append(img)
  }
  Array.from(byId('choices').children).forEach((button, i) => button.setAttribute('aria-pressed', String(i === index)))
}
examples.forEach(({title}, index) => {
  const button = document.createElement('button')
  button.textContent = title
  button.onclick = () => showExample(index)
  byId('choices').append(button)
})
showExample(0)
for (const pre of document.querySelectorAll('pre')) {
  const copy = document.createElement('button')
  copy.className = 'copy'
  copy.textContent = 'Copy'
  copy.onclick = async () => {
    const code = pre.querySelector('code')
    try {
      await navigator.clipboard.writeText(code.textContent)
      copy.textContent = 'Copied'
    } catch {
      window.getSelection().selectAllChildren(code)
      copy.textContent = 'Selected · ⌘C'
    }
    setTimeout(() => { copy.textContent = 'Copy' }, 1700)
  }
  ;(pre.parentElement.classList.contains('source') ? pre.parentElement : pre).append(copy)
}
const components = {
  'Card(children)': 'Vertical stack of components or named references.',
  'Form(children)': 'Groups controls in a vertical layout. Use bindings for state.',
  'Heading(text)': 'A large, selectable title.',
  'Text(text)': 'Wrapping text or a computed string.',
  'List(items)': 'A bulleted array of strings.',
  'Table(headers, rows)': 'String headings and rows of equal width.',
  'Checkbox(label, value)': 'A Boolean or bound Boolean variable.',
  'Input(label, value)': 'A text field bound to a string or local value.',
  'Select(label, options, value)': 'Unique string choices and a matching selection.',
  'Button(label, action)': 'Runs a local @Set or @Reset action.',
  'Progress(value)': 'Percentage from 0 through 100.',
  'BarChart(labels, values)': 'One nonnegative number per label.',
  'Map(pins)': 'Each pin is [name, latitude, longitude] in decimal degrees.'
}
function filter() {
  const root = byId('signatures')
  root.replaceChildren()
  const term = byId('filter').value.trim().toLowerCase()
  for (const [name, description] of Object.entries(components)) {
    if (!(name + ' ' + description).toLowerCase().includes(term)) continue
    const row = document.createElement('div')
    const code = document.createElement('code')
    code.textContent = name
    row.append(code, description)
    root.append(row)
  }
  if (!root.children.length) root.textContent = 'No matches. Try “input” or “map”.'
}
byId('filter').oninput = filter
filter()
function highlight() {
  const current = Array.from(document.querySelectorAll('section')).filter(section => section.getBoundingClientRect().top < 145).pop()
  for (const a of document.querySelectorAll('nav a')) a.classList.toggle('active', a.hash === '#' + (current?.id || 'overview'))
}
window.addEventListener('scroll', highlight, {passive:true})
highlight()
