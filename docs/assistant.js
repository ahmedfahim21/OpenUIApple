// Keep the assistant tools outside DocC's single-page application.
const tools = document.createElement('div')
const shadow = tools.attachShadow({mode: 'open'})
shadow.innerHTML = '<style>'+
':host{font:14px -apple-system,BlinkMacSystemFont,sans-serif;color-scheme:light dark;position:fixed;right:22px;bottom:22px;z-index:80}'+
'button,a{font:inherit;cursor:pointer;color:inherit;text-decoration:none;border:0}'+
'button{padding:10px 15px;background:transparent;border-radius:20px}'+
'section,aside{background:light-dark(#fffffff2,#242426f2);backdrop-filter:blur(25px);box-shadow:0 5px 24px #0002,0 0 0 1px #8884;color:light-dark(#1d1d1f,#f5f5f7)}'+
'section{display:flex;border-radius:30px}aside{width:220px;padding:8px;border-radius:17px;position:absolute;bottom:50px;right:0}'+
'a{display:block;border-radius:10px;padding:10px}button:hover,a:hover{color:#0781ea;background:#8881}p{font-size:12px;line-height:1.45;margin:9px 10px;color:light-dark(#56565d,#c8c8cd)}'+
'#menu{border-left:1px solid #8883;border-radius:0 30px 30px 0;padding:8px 13px}'+
'@media(max-width:620px){:host{right:12px;bottom:12px;font-size:13px}}'+
'</style><aside hidden><a href="/OpenUIApple/llms.txt">llms.txt</a><a href="/OpenUIApple/llms-full.txt">Full documentation</a><a href="/OpenUIApple/prompt.txt">Model prompt</a><a href="https://chatgpt.com/" target="_blank" rel="noopener noreferrer">Open ChatGPT ↗</a><a href="https://claude.ai/new" target="_blank" rel="noopener noreferrer">Open Claude ↗</a><p>Copy this page first, then paste it into your assistant. Nothing is sent automatically.</p></aside><section><button id="copy" aria-live="polite">Copy for AI</button><button id="menu" aria-label="Assistant options" aria-expanded="false">⌃</button></section>'
document.body.append(tools)
const menu = shadow.querySelector('#menu')
const aside = shadow.querySelector('aside')
const copy = shadow.querySelector('#copy')
function setMenu(open) {
  aside.hidden = !open
  menu.setAttribute('aria-expanded',String(open))
}
menu.onclick = () => setMenu(aside.hidden)
document.addEventListener('pointerdown', e => { if (!e.composedPath().includes(tools)) setMenu(false) })
document.addEventListener('keydown', e => { if (e.key === 'Escape' && !aside.hidden) { setMenu(false); menu.focus() } })
const context = fetch('/OpenUIApple/context.json').then(response => {
  if (!response.ok) throw Error('Missing documentation index: '+response.status)
  return response.json()
})
copy.onclick = async () => {
  try {
    const key = decodeURIComponent(location.pathname).replace(/^\/OpenUIApple\/|\/$/g,'').toLowerCase()
    const page = context.then(data => {
      if (!data[key]) throw Error('Page not indexed: '+key)
      return new Blob([data[key]], {type:'text/plain'})
    })
    await navigator.clipboard.write([new ClipboardItem({'text/plain':page})])
    copy.textContent = 'Page copied'
  } catch (error) {
    console.error(error)
    copy.textContent = 'Open full text'
    setMenu(true)
  }
  setTimeout(() => { copy.textContent = 'Copy for AI' }, 2200)
}
