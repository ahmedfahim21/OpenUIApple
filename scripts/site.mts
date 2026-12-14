import {createHash} from 'node:crypto'
import {mkdirSync, cpSync, readdirSync, readFileSync, writeFileSync, copyFileSync} from 'node:fs'
const dir = '.build/site'
const base = '/OpenUIApple/'
const url = 'https://ahmedfahim21.github.io' + base
const files = readdirSync(dir, {recursive:true, encoding:"utf8"}).sort()
const pages: Record<string,string> = {}
const links = ['# OpenUI Apple', '> Swift Package Manager library for macOS 14 and later. Release 1.0.0. These guides track main and include unreleased APIs. Swift 6.4.', '## Documentation']
for (const file of files.filter(f => f.startsWith('data/documentation/') && f.endsWith('.json'))) {
    const page = JSON.parse(readFileSync(dir+'/'+file, 'utf8'))
    // DocC keeps stable resource names. Refresh only the media whose bytes changed.
    let changed = false
    type Media = {type: string, variants?: {url: string}[]}
    for (const ref of Object.values(page.references ?? {}) as Media[]) {
        if (ref.type !== 'image' && ref.type !== 'video') continue
        for (const variant of ref.variants ?? []) {
            const asset = variant.url.split('?')[0]
            if (!asset.startsWith('/images/') && !asset.startsWith('/videos/')) continue
            const hash = createHash('sha256').update(readFileSync(dir + asset)).digest('hex')
            variant.url = asset + '?v=' + hash.slice(0, 12)
            changed = true
        }
    }
    if (changed) writeFileSync(dir + '/' + file, JSON.stringify(page))
    const path = file.slice(5,-5)
    const title = page.metadata.title
    type Item = {rows?:Item[][][],items?:Item[],level?:number,syntax?:string,text?:string,type?:string,identifier?:string,code?:string[]|string,inlineContent?:Item[],content?:Item[],tokens?:Item[],parameters?:Item[],declarations?:Item[],name?:string}
    function plain(item: Item):string {
        if (item.type === "table" && item.rows?.length) {
            const rows = item.rows.map(row => "| " + row.map(cell =>
                cell.map(plain).join(" ").replaceAll("|", "\\|").replaceAll("\n", " ")
            ).join(" | ") + " |")
            rows.splice(1, 0, "| " + item.rows[0].map(() => "---").join(" | ") + " |")
            return rows.join("\n")
        }
        if (item.items) return item.items.map(child => "- "+plain(child)).join("\n")
        if (item.type === "video") {
            const video = page.references[item.identifier || ""]
            const path = video.variants[0].url
            return "["+video.alt+"]("+url+path.slice(1)+")"
        }
        if (item.type === "image") {
            const image = page.references[item.identifier || ""]
            const path = image?.variants?.[0]?.url
            return path ? "!["+(image.alt || "")+"]("+url+path.replace(/^\//,"")+")" : ""
        }
        if (item.type === "heading") return "#".repeat(item.level || 2)+" "+item.text
        if (item.identifier) {
            const ref = page.references[item.identifier]
            let href = ref?.url
            if (href?.startsWith("/")) {
                const [target, fragment] = href.slice(1).split("#", 2)
                href = url + target.toLowerCase() + "/" + (fragment ? "#" + fragment : "")
            }
            return href ? "["+ref.title+"]("+href+")" : ref?.title || item.identifier
        }
        if (item.code) return Array.isArray(item.code) ? "```"+(item.syntax || "")+'\n'+item.code.join('\n')+'\n'+"```" : "`"+item.code+"`"
        if (item.text) return item.text
        if (item.inlineContent || item.tokens) return (item.inlineContent || item.tokens || []).map(plain).join('')
        return (item.name ? item.name + ': ' : '') + (item.parameters || item.content || item.declarations || []).map(plain).filter(Boolean).join('\n\n')
    }
    const summary = (page.abstract || []).map(plain).join('')
    pages[path] = ['# '+title, url+path+'/', summary, ...page.primaryContentSections.map(plain)].filter(Boolean).join('\n\n')
    const markdown = dir+'/markdown/'+path+'.txt'
    mkdirSync(markdown.slice(0,markdown.lastIndexOf('/')), {recursive:true})
    writeFileSync(markdown,pages[path])
    links.push('- ['+title+']('+url+path+'/): '+summary)
}
writeFileSync(dir+'/llms.txt',links.join('\n')+'\n\n## More\n- [Full text]('+url+'llms-full.txt)\n- [Component prompt]('+url+'prompt.txt)\n')
writeFileSync(dir+'/llms-full.txt',Object.values(pages).join('\n\n---\n\n'))
writeFileSync(dir+'/context.json',JSON.stringify(pages))
copyFileSync('.build/gallery/openui-spec.json',dir+'/openui-spec.json')
copyFileSync('.build/gallery/prompt.txt',dir+'/prompt.txt')
for (const name of ['signup', 'kyoto', 'expense', 'invoice', 'lease']) {
    copyFileSync('Sources/OpenUIApple/OpenUIApple.docc/Resources/'+name+'.pdf',dir+'/'+name+'.pdf')
}
cpSync('scripts/icons',dir+'/icons',{recursive:true})
copyFileSync('Sources/Playground/openui-apple.svg',dir+'/icons/openui-apple.svg')
copyFileSync('scripts/assistant.js',dir+'/assistant.js')
copyFileSync('scripts/openui-code.mjs',dir+'/openui-code.mjs')
copyFileSync('scripts/brand.js',dir+'/brand.js')
const extras = '<script defer src="'+base+'brand.js"></script><script defer src="'+base+'assistant.js"></script>'
for (const file of files.filter(f=>f.endsWith('.html'))) {
    const html = readFileSync(dir+'/'+file, 'utf8')
    writeFileSync(dir+'/'+file,html.replace('favicon.ico','icons/openui-apple.svg').replace('</head>',extras+'</head>'))
}
writeFileSync(dir+'/index.html','<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>OpenUI Apple</title><meta http-equiv="refresh" content="0; url=./documentation/openuiapple/"></head><body><a href="./documentation/openuiapple/">OpenUI Apple documentation</a></body></html>')
writeFileSync(dir+'/.nojekyll','')
console.log('Prepared', Object.keys(pages).length,'DocC pages')
