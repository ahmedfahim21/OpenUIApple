(() => {
  const base = '/OpenUIApple/'
  const home = base + 'documentation/openuiapple/'
  const repo = 'https://github.com/ahmedfahim21/OpenUIApple'
  const mark = '<img alt="" src="' + base + 'icons/openui-apple.svg" width="30" height="30">'
  const style = document.createElement('style')
  style.textContent = `
    main video {max-height: min(72vh, 660px); width: auto; max-width: 100%; display: block; margin: 0 auto; border-radius: 22px}
    @media(max-width:680px){
      main pre:has(.openui-lang),main pre code.openui-lang,main pre code.openui-lang .code-line-container,main pre code.openui-lang .code-line{
        white-space:pre-wrap;overflow-wrap:anywhere;min-width:0
      }
      main pre code.openui-lang .code-line{display:inline-block;width:100%;box-sizing:border-box;padding-left:1.5em;text-indent:-1.5em}
    }
    .package-brand{display:inline-flex;align-items:center;gap:9px;color:inherit!important;font-weight:400;text-decoration:none!important}
    .package-links{border-top:1px solid #8884;margin:36px auto 0;padding:30px 0 24px;display:grid;grid-template-columns:1.5fr 1fr 1fr;gap:28px;font-size:14px;line-height:1.5}
    .package-links a{display:flex;align-items:center;gap:8px;width:fit-content;margin:6px 0}
    .package-links .package-brand{font-size:19px;margin:0 0 10px}
    .package-links small{font-size:13px;opacity:.78}
    .package-links .author{display:flex;flex-wrap:wrap;align-items:center;gap:8px 18px;border-top:1px solid #8883;padding-top:14px;grid-column:1/-1}
    .package-links .author a:last-child{margin-left:auto}
    @media(max-width:680px){.package-links{grid-template-columns:1fr 1fr;gap:20px}.package-links>div:first-child{grid-column:1/-1}.package-links .author a:last-child{margin-left:0}}
  `
  document.head.append(style)
  const brand = '<a class="package-brand" href="' + home + '">' + mark + 'OpenUI Apple</a>'
  const footer = document.createElement('nav')
  footer.className = 'package-links'
  footer.setAttribute('aria-label','Package resources')
  footer.innerHTML = `
    <div>${brand}<small>Native OpenUI rendering for macOS</small></div>
    <div>Learn
      <a href="${home}gettingstarted/">Getting started</a>
      <a href="${home}examples/">Examples</a>
      <a href="${home}components/">Components</a>
    </div>
    <div>Project
      <a href="${repo}">GitHub repository</a>
      <a href="${repo}/issues">Report an issue</a>
      <a href="${repo}/blob/main/LICENSE">MIT license</a>
    </div>
    <div class="author">
      <a href="https://ahmedfahim.dev/">Built by Ahmed Fahim ↗</a>
      <a href="https://github.com/ahmedfahim21">@ahmedfahim21</a>
      <a href="#app-main">Back to top ↑</a>
    </div>`
  let highlight
  import(base + 'openui-code.mjs').then(module => {
    highlight = module.highlight
    mount()
  })
  function mount() {
    const main = document.querySelector('main')
    if (main && highlight) highlight(main)
    const title = document.querySelector('.documentation-nav h2.nav-title')
    if (title && !title.querySelector('.package-brand')) title.innerHTML = brand
    const container = Array.from(document.querySelectorAll('main .container')).at(-1)
    if (container && footer.parentNode !== container) container.append(footer)
  }
  new MutationObserver(mount).observe(document.body, {subtree:true,childList:true})
  mount()
})()
