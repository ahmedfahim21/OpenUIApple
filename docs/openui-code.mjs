// Only the Apple catalog and its sample programs use these untyped DocC blocks.
export function isOpenUI(source) {
  return /^(?:\$?[a-z]\w*\s*=\s*[A-Z]\w*\(|[A-Z]\w*\((?:\w+: |\)$))/m.test(source)
}

const token = /"(?:[^"\\]|\\.)*"|\/\/.*|[$@][A-Za-z_]\w*|\b[A-Z]\w*(?=\()|\b(?:true|false|null|root)\b|\b\d+(?:\.\d+)?(?:[Ee][+-]?\d+)?\b/g

export function* colors(line) {
  for (const match of line.matchAll(token)) {
    const value = match[0]
    let kind
    switch (value[0]) {
      case '"': kind = 'strings'; break
      case '/': kind = 'comments'; break
      case '$': kind = 'project-instance-variables-and-globals'; break
      case '@': kind = 'keywords'; break
      default:
        if (/^[A-Z]/.test(value)) kind = 'other-class-names'
        else kind = /^\d/.test(value) ? 'numbers' : 'keywords'
    }
    yield {start: match.index, end: match.index + value.length, kind}
  }
}

// Leave DocC's line wrappers, selection, and copy controls intact.
export function highlight(main) {
  for (const code of main.querySelectorAll('pre > code')) {
    if (!isOpenUI(code.textContent)) {
      code.classList.remove('openui-lang')
      continue
    }
    code.classList.add('openui-lang')
    for (const line of code.querySelectorAll('.code-line')) {
      if (line.childElementCount) continue
      const text = line.textContent
      const fragment = document.createDocumentFragment()
      let offset = 0
      for (const {start, end, kind} of colors(text)) {
        const span = document.createElement('span')
        span.style.color = 'var(--color-syntax-' + kind + ')'
        span.textContent = text.slice(start, end)
        fragment.append(text.slice(offset, start), span)
        offset = end
      }
      if (offset) {
        fragment.append(text.slice(offset))
        line.replaceChildren(fragment)
      }
    }
  }
}
