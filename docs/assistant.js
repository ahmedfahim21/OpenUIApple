// DocC replaces the current article during client-side navigation.
(() => {
  const base = '/OpenUIApple/'
  const origin = 'https://ahmedfahim21.github.io' + base
  const repo = 'https://github.com/ahmedfahim21/OpenUIApple'
  const host = document.createElement('div')
  const ui = host.attachShadow({mode: 'open'})
  const icon = name => `<img alt="" width="17" height="17" src="${base}icons/${name}.svg" class="${name.includes('color') ? '' : 'mono'}">`
  ui.innerHTML = `
    <style>
      :host{display:block;position:relative;margin:20px 0 0;isolation:isolate;z-index:5;font:14px -apple-system,BlinkMacSystemFont,sans-serif}
      button,a{display:flex;align-items:center;gap:8px;font:inherit;text-decoration:none;color:inherit;cursor:pointer}
      button{padding:9px 14px;background:transparent;border-radius:20px;border:1px solid #8886}
      button:disabled{opacity:.55;cursor:progress}
      button:hover,a:hover,a:focus-visible{background:#8882}
      #setup{min-width:205px;justify-content:center}
      #copy{min-width:139px;justify-content:center}
      [role=status]{font-size:13px;line-height:1.4}
      [role=status]:not(:empty){margin-top:10px}
      textarea{display:block;width:95%;min-height:90px}
      section{display:flex;gap:9px;flex-wrap:wrap}
      #setup{background:var(--color-text,#1d1d1f);color:var(--color-fill,#fff);border-color:transparent}
      #setup:hover{opacity:.86}
      #setup img:last-child{filter:invert(1)}
      #menu:after{content:"";width:6px;height:6px;border:solid currentColor;border-width:0 1.5px 1.5px 0;transform:translateY(-2px) rotate(45deg)}
      aside{position:fixed;margin:0;padding:6px;border:1px solid #8884;border-radius:16px;width:min(235px,85vw);box-shadow:0 8px 36px #0002;background:#fff;color:#1d1d1f;overflow:auto;max-height:65vh}
      a{border-radius:10px;padding:10px}
      a[target]:after{content:"↗";margin-left:auto;opacity:.6}
      hr{height:1px;border:0;background:#8883;margin:5px 10px}
      :host(.dark) aside{background:#262629;color:#fafafa}
      :host(.dark) aside .mono{filter:invert(1)}
      :host(.dark) #setup{background:#fafafa;color:#181818}
      :host(.dark) #setup img:last-child{filter:none}
      @media(max-width:600px){
        section{display:grid;grid-template-columns:1fr auto;gap:8px}
        #setup{grid-column:1/-1}
        #copy,#setup{min-width:0}
        button{font-size:14px;padding:11px 16px}
      }
    </style>
    <section aria-label="Documentation tools">
      <button id="setup" title="Copy setup instructions for Claude Code, Codex or Cursor"><span>Setup for agents</span>${icon('claude-color')}${icon('codex-color')}${icon('cursor')}</button>
      <button id="copy" aria-label="Copy Markdown"><span>Copy Markdown</span></button>
      <button id="menu" popovertarget="options" aria-expanded="false">Open</button>
    </section>
    <aside id="options" popover="auto">
      <a id="chatgpt">${icon('openai')}Open in ChatGPT</a>
      <a id="claude">${icon('claude-color')}Open in Claude</a>
      <a id="cursor">${icon('cursor')}Open in Cursor</a>
      <a id="github">${icon('github')}Open in GitHub</a>
      <hr>
      <a id="raw">View Markdown</a>
      <a href="${base}llms.txt">llms.txt</a>
      <a href="${base}llms-full.txt">Full documentation</a>
      <a href="${base}prompt.txt">Model prompt</a>
    </aside>
    <div role="status" aria-live="polite"></div>`
  const get = id => ui.getElementById(id)
  const options = get('options')
  const menu = get('menu')
  const status = ui.querySelector('[role=status]')
  const key = () => decodeURIComponent(location.pathname).slice(base.length).replace(/\/$/,'').toLowerCase()
  const rawPath = () => 'markdown/' + key() + '.txt'
  const setupPrompt = () => `Integrate OpenUIApple into my macOS app. Read ${origin}${rawPath()} and ${origin}llms.txt first. Inspect the project and confirm macOS 14+ and Swift 6.4 compatibility. Use Swift Package Manager with ${repo}.git from version 1.0.0 for stable features. These guides track main. Check availability before using APIs and flag any that require main. Link only the OpenUIApple library. Keep an AppleDocument alive, update an AnswerView on the main actor, stream incremental text and call finish(). Use the Apple component catalog. Start with a local example and test that edits survive streaming. Keep secrets out of the app and ask before enabling external actions. Build and run the tests, then report the changes.`
  function configure() {
    const url = origin + rawPath()
    const prompt = 'Read ' + url + ' and explain how to use this part of OpenUIApple in a macOS app. Show a minimal Swift example using the documented APIs and note any platform limits.'
    const destinations = {
      chatgpt: 'https://chatgpt.com/?' + new URLSearchParams({hints:'search',q:prompt}),
      claude: 'https://claude.ai/new?' + new URLSearchParams({q:prompt}),
      cursor: 'https://cursor.com/link/prompt?' + new URLSearchParams({text:setupPrompt()}),
      github: repo + '/blob/main/docs/' + rawPath(),
      raw: base + rawPath()
    }
    for (const [id,href] of Object.entries(destinations)) {
      Object.assign(get(id), {href, target:'_blank', rel:'noopener noreferrer'})
    }
  }
  function place() {
    const rect = menu.getBoundingClientRect()
    const left = Math.max(8, Math.min(innerWidth - options.offsetWidth - 8, rect.right - options.offsetWidth))
    options.style.left = left + 'px'
    options.style.top = Math.max(8, Math.min(rect.bottom + 6, innerHeight - options.offsetHeight - 8)) + 'px'
  }
  options.addEventListener('beforetoggle', event => {
    const open = event.newState === 'open'
    menu.setAttribute('aria-expanded',String(open))
    if (open) {
      if (!status.querySelector('textarea')) status.textContent = ''
      configure()
      requestAnimationFrame(place)
    }
  })
  window.addEventListener('resize', () => { if (options.matches(':popover-open')) place() })
  function copy(id, content) {
    const button = get(id)
    const label = button.querySelector('span')
    const original = label.textContent
    button.onclick = async () => {
      button.disabled = true
      status.textContent = ''
      label.textContent = 'Copying…'
      try {
        await navigator.clipboard.write([new ClipboardItem({'text/plain':content()})])
        label.textContent = 'Copied'
        status.textContent = id === 'setup' ? 'Paste into Claude Code, Codex or Cursor.' : 'Page Markdown copied.'
      } catch (error) {
        console.error('Copy failed',error)
        label.textContent = 'Copy failed'
        status.textContent = id === 'setup' ? 'Copy these instructions manually.' : 'Open this Markdown link to copy the page manually.'
        const text = document.createElement('textarea')
        text.readOnly = true
        text.value = id === 'setup' ? setupPrompt() : origin + rawPath()
        status.append(text)
        text.select()
      } finally {
        setTimeout(() => {
          label.textContent = original
          button.disabled = false
          if (!status.querySelector('textarea')) status.textContent = ''
        }, 2200)
      }
    }
  }
  copy('setup', () => new Blob([setupPrompt()], {type:'text/plain'}))
  copy('copy', async () => {
    const response = await fetch(base + rawPath())
    if (!response.ok) throw Error('Documentation response ' + response.status)
    return new Blob([await response.text()], {type:'text/plain'})
  })
  let previous
  function mount() {
    const title = document.querySelector('main h1')
    if (!title) return
    const container = title.closest('.documentation-hero__content') || title.parentElement
    if (host.parentElement !== container) container.append(host)
    if (previous !== location.pathname) {
      options.hidePopover()
      status.textContent = ''
      previous = location.pathname
    }
    const rgb = getComputedStyle(title).color.match(/\d+/g)
    host.classList.toggle('dark', Number(rgb[0]) > 150)
  }
  new MutationObserver(mount).observe(document.body,{childList:true,subtree:true})
  new MutationObserver(mount).observe(document.documentElement,{attributes:true})
  mount()
})()
