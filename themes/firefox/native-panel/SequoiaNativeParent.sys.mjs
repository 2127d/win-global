const profile = PathUtils.profileDir;
const theme = PathUtils.join(profile, "chrome", "sequoia");
const configPath = PathUtils.join(profile, ".sequoia-newtab-settings.json");
const marker = PathUtils.join(theme, "native-panel.enabled");
const liveActors = new Set();
let queue = Promise.resolve(), backedUp = false;
let browserSheet = null;
const defaults = {layout:"glass-studio", palette:"blue-hour", mode:"system", background:"sequoia", motion:true, intensity:85, image:""};

export function validate(input, previous = defaults) {
  const result = {...previous};
  for (const [name, allowed] of Object.entries({layout:["glass-studio","original"],palette:["blue-hour","fox-aurora"],mode:["system","light","dark"],background:["sequoia","firefox","image"]})) {
    if (!allowed.includes(input[name])) throw new Error("Invalid " + name);
    result[name] = input[name];
  }
  if (typeof input.motion !== "boolean" || !Number.isInteger(input.intensity) || input.intensity < 25 || input.intensity > 100) throw new Error("Invalid animation settings");
  result.motion = input.motion; result.intensity = input.intensity;
  // Never accept a file path from content. Only the native file picker sets it.
  return result;
}

async function readSettings() {
  let saved = {};
  if (await IOUtils.exists(configPath)) saved = JSON.parse(await IOUtils.readUTF8(configPath));
  else if ((await IOUtils.readUTF8(PathUtils.join(theme,"appearance.css"))).includes('presets/fox-aurora.css')) saved.palette = "fox-aurora";
  return validate({...defaults,...saved}, {...defaults,...saved});
}

function blocks(text, dark, browserOnly = false) {
  const roots = [...text.matchAll(/:root\s*\{([^{}]*)\}/g)];
  return (browserOnly ? roots.slice(0,2) : roots)
    .filter((_,index)=>index % 2 === Number(dark))
    .flatMap(match=>[...match[1].matchAll(/(--[\w-]+)\s*:\s*([^;]+);/g)])
    .map(match=>`${match[1]}: ${match[2].trim()} !important;`).join("\n");
}

async function browserCSSFor(settings) {
  const palette = await IOUtils.readUTF8(PathUtils.join(theme,"presets",settings.palette+".css"));
  const internal = await IOUtils.readUTF8(PathUtils.join(theme,"internal.css"));
  const scope = internal.match(/@-moz-document ([\s\S]*?)\{/)[1].trim();
  const colors = dark=>blocks(palette,dark,true);
  const rules = ['/* Managed by Sequoia native Appearance panel. */',
    '@-moz-document url("chrome://browser/content/browser.xhtml"), '+scope+' {',
    '@media (forced-colors: none) {'];
  if (settings.mode === "system") rules.push(':root {color-scheme:light dark !important;'+colors(false)+'}', '@media (prefers-color-scheme:dark) {:root {'+colors(true)+'}}');
  else rules.push(':root {color-scheme:'+settings.mode+' !important;'+colors(settings.mode === "dark")+'}');
  return rules.join("\n")+"\n}\n}\n";
}

function applyBrowserCSS(css) {
  const service = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
  // The live sheet must beat the palette cached from userChrome/userContent
  // at startup. Keep that extra specificity out of the persisted file.
  const uri = Services.io.newURI("data:text/css;charset=utf-8,"+encodeURIComponent(css.replaceAll(":root", ":root:root")));
  if (browserSheet?.spec === uri.spec) return;
  service.loadAndRegisterSheet(uri,service.USER_SHEET);
  if (browserSheet) service.unregisterSheet(browserSheet,service.USER_SHEET);
  browserSheet = uri;
}

export async function initializeBrowserPalette() {
  const path = PathUtils.join(theme,"browser-palette.css");
  if (await IOUtils.exists(path)) applyBrowserCSS(await IOUtils.readUTF8(path));
}

async function cssFor(settings, live = false) {
  const base = await IOUtils.readUTF8(PathUtils.join(theme,"blue-hour.css"));
  const palette = await IOUtils.readUTF8(PathUtils.join(theme,"presets",settings.palette+".css"));
  const colors = dark=>blocks(base,dark)+"\n"+blocks(palette,dark);
  const rules = ['/* Managed by Sequoia native Appearance panel. */','@-moz-document url("about:newtab"), url("about:home") {'];
  if (settings.mode === "system") rules.push(':root {color-scheme:light dark !important;'+colors(false)+'}', '@media (prefers-color-scheme:dark) {:root {'+colors(true)+'}}');
  else rules.push(':root {color-scheme:'+settings.mode+' !important;'+colors(settings.mode === "dark")+'}');
  if (settings.background === "sequoia") {
    rules.push('body.activity-stream {background:var(--se-hour-base) !important;}');
    rules.push(`body.activity-stream::before,body.activity-stream::after {display:block !important;opacity:${settings.intensity/100} !important;}`);
    rules.push(`body.activity-stream::before {animation:${settings.motion?'sequoia-blue-breathe 28s ease-in-out infinite alternate':'none'} !important;}`);
    rules.push(`body.activity-stream::after {animation:${settings.motion?'sequoia-violet-drift 37s ease-in-out infinite alternate':'none'} !important;}`);
    rules.push('@media(prefers-reduced-motion:reduce){body.activity-stream::before,body.activity-stream::after{animation:none !important;}}');
  } else {
    rules.push('body.activity-stream::before,body.activity-stream::after{display:none !important;}');
    if (settings.background === "firefox") rules.push('body.activity-stream{background:var(--newtab-wallpaper,none),linear-gradient(var(--newtab-wallpaper-color,var(--se-canvas)),var(--newtab-wallpaper-color,var(--se-canvas))) !important;background-size:cover !important;background-position:var(--newtab-wallpaper-backgroundPosition,center) !important;background-attachment:fixed !important;}');
    else {
      let image = "newtab-user-image";
      if (live) {
        const file = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
        file.initWithPath(PathUtils.join(theme,image));
        image=Services.io.newFileURI(file).spec+"?v="+file.lastModifiedTime;
      }
      rules.push(`body.activity-stream{background:var(--se-canvas) url(${JSON.stringify(image)}) center / cover fixed no-repeat !important;}`);
    }
  }
  return rules.join("\n")+"\n}\n";
}

function digest(text) {
  const data = typeof text === "string" ? new TextEncoder().encode(text) : text, hash = Cc["@mozilla.org/security/hash;1"].createInstance(Ci.nsICryptoHash);
  hash.init(hash.SHA256);hash.update(data,data.length);
  return [...hash.finish(false)].map(c=>c.charCodeAt(0).toString(16).padStart(2,"0")).join("");
}

async function save(settings, imageData = null) {
  if (settings.background === "image" && !imageData && !await IOUtils.exists(PathUtils.join(theme,"newtab-user-image"))) throw new Error("Choose an image first.");
  const browserCSS = await browserCSSFor(settings);
  const chrome = PathUtils.join(profile,"chrome");
  const changes = new Map([
    [configPath, JSON.stringify(settings,null,2)+"\n"],
    [PathUtils.join(theme,"newtab-user.css"), await cssFor(settings)],
    [PathUtils.join(theme,"browser-palette.css"), browserCSS],
    [PathUtils.join(theme,"newtab-layout.css"), settings.layout === "glass-studio" ? '@import url("layouts/glass-studio.css");\n' : '/* Original Firefox layout. */\n']
  ]);
  for (const name of ["userChrome.css","userContent.css"]) {
    const path = PathUtils.join(chrome,name);
    const text = await IOUtils.readUTF8(path), line = '@import url("sequoia/browser-palette.css");';
    if (!text.includes(line)) changes.set(path,text.trimEnd()+"\n"+line+"\n");
  }
  if (imageData) changes.set(PathUtils.join(theme,"newtab-user-image"),imageData);
  const receiptPath = PathUtils.join(profile,".sequoia-floating-install.json");
  if (await IOUtils.exists(receiptPath)) {
    const receipt = JSON.parse(await IOUtils.readUTF8(receiptPath));
    for (const [path,data] of changes) if (PathUtils.parent(path) === theme) receipt.files["sequoia/"+PathUtils.filename(path)] = digest(data);
    for (const [path,data] of changes) if (PathUtils.parent(path) === chrome) receipt.files[PathUtils.filename(path)] = digest(data);
    changes.set(receiptPath,JSON.stringify(receipt,null,2)+"\n");
  }
  const previous = new Map();
  for (const [path,data] of changes) if (typeof data === "string") changes.set(path,new TextEncoder().encode(data));
  for (const [path] of changes) previous.set(path,await IOUtils.exists(path)?await IOUtils.read(path):null);
  if (!backedUp) {
    const backup = PathUtils.join(profile,".sequoia-native-backup-"+Date.now());
    await IOUtils.makeDirectory(backup);
    for (const [path,data] of previous) if (data !== null) await IOUtils.write(PathUtils.join(backup,PathUtils.filename(path)),data);
    backedUp = true;
  }
  try {for (const [path,data] of changes) await IOUtils.write(path,data,{tmpPath:path+".sequoia-tmp"});}
  catch(error) {
    for (const [path,data] of previous) {
      if (data === null) await IOUtils.remove(path,{ignoreAbsent:true});
      else await IOUtils.write(path,data,{tmpPath:path+".sequoia-tmp"});
    }
    throw error;
  }
  applyBrowserCSS(browserCSS);
  const payload = {settings,css:await cssFor(settings,true)};
  for (const actor of liveActors) {try {actor.sendAsyncMessage("Sequoia:Updated",payload);}catch {liveActors.delete(actor);}}
  return payload;
}

export class SequoiaNativeParent extends JSWindowActorParent {
  actorCreated() {liveActors.add(this);}
  didDestroy() {liveActors.delete(this);}
  async receiveMessage(message) {
    if (!["about:newtab","about:home"].includes(this.manager.documentURI.spec) || this.browsingContext.parent || !await IOUtils.exists(marker)) throw new Error("Sequoia panel is not enabled for this document");
    if (message.name === "Sequoia:Get") {
      await queue;
      const settings = await readSettings();return {settings,css:await cssFor(settings,true)};
    }
    if (message.name === "Sequoia:Save") {
      const task = queue.then(async()=>save(validate(message.data,await readSettings())));
      queue=task.catch(()=>{});return task;
    }
    if (message.name === "Sequoia:Image") {
      const picker = Cc["@mozilla.org/filepicker;1"].createInstance(Ci.nsIFilePicker);
      picker.init(this.browsingContext.top.embedderElement.ownerDocument.defaultView.browsingContext,"Choose a Sequoia background",Ci.nsIFilePicker.modeOpen);
      picker.appendFilters(Ci.nsIFilePicker.filterImages);
      const result = await new Promise(resolve=>picker.open(resolve));
      if (result !== Ci.nsIFilePicker.returnOK) return null;
      if (picker.file.fileSize > 30*1024*1024) throw new Error("Choose an image smaller than 30 MB.");
      const chosen = picker.file.path;
      const task=queue.then(async()=>{
        const settings=validate(message.data,await readSettings());settings.image=chosen;settings.background="image";
        return save(settings,await IOUtils.read(chosen));
      });queue=task.catch(()=>{});return task;
    }
    throw new Error("Unknown Sequoia request");
  }
}
