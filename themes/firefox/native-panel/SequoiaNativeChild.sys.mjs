const UI_CSS = `
#sequoia-native-panel {border:1px solid var(--se-line);border-radius:18px;padding:18px;margin:4px 0;color:var(--se-text);background:var(--se-surface);}
#sequoia-native-panel h2 {font-size:17px;margin:0 0 6px;}
#sequoia-native-panel .sequoia-note {font-size:12px;color:var(--se-muted);line-height:1.5;margin:0 0 16px;}
#sequoia-native-panel label {display:flex;align-items:center;justify-content:space-between;gap:12px;margin:14px 0;font-size:13px;}
#sequoia-native-panel select {min-width:0;max-width:175px;color:var(--se-text);background:var(--se-raised);border:1px solid var(--se-line);border-radius:10px;padding:7px;font:inherit;}
#sequoia-native-panel input[type=range] {width:100%;accent-color:var(--se-accent);}
#sequoia-native-panel input[type=checkbox] {accent-color:var(--se-accent);width:18px;height:18px;}
#sequoia-native-panel button {font:inherit;color:var(--se-text);background:var(--se-raised);border:1px solid var(--se-line);border-radius:12px;padding:9px 12px;cursor:pointer;}
#sequoia-native-panel button:hover {background:var(--se-hover);}
#sequoia-native-panel button:focus-visible,#sequoia-native-panel select:focus-visible,#sequoia-native-panel input:focus-visible {outline:2px solid var(--se-accent);outline-offset:3px;}
#sequoia-native-panel .sequoia-actions {display:flex;gap:10px;flex-wrap:wrap;margin-top:14px;}
#sequoia-native-panel .sequoia-status {font-size:12px;line-height:1.5;color:var(--se-muted);margin:12px 0 0;}
#sequoia-native-panel [hidden] {display:none !important;}
@media(forced-colors:active){#sequoia-native-panel{background:Canvas;color:CanvasText;border-color:CanvasText;}}
`;

export class SequoiaNativeChild extends JSWindowActorChild {
  handleEvent() {
    if (this.started) return;
    this.started=true;
    this.initialize().catch(error=>Cu.reportError("Sequoia panel: "+error));
  }
  async initialize() {
    const data = await this.sendQuery("Sequoia:Get");
    this.settings = data.settings;this.startLayout = data.settings.layout;
    this.applyCSS(data.css);
    this.observer = new this.contentWindow.MutationObserver(()=>this.mount());
    this.observer.observe(this.document.body,{childList:true,subtree:true});
    this.mount();
  }
  applyCSS(css) {
    const uri="data:text/css;charset=utf-8,"+encodeURIComponent(UI_CSS+"\n"+css);
    if (uri===this.sheet) return;
    const utils=this.contentWindow.windowUtils;
    if (this.sheet) utils.removeSheetUsingURIString(this.sheet,utils.USER_SHEET);
    utils.loadSheetUsingURIString(uri,utils.USER_SHEET);this.sheet=uri;
  }
  receiveMessage(message) {
    if (message.name !== "Sequoia:Updated") return;
    this.settings=message.data.settings;this.applyCSS(message.data.css);this.fill();
  }
  element(tag,text) {
    const element=this.document.createElementNS("http://www.w3.org/1999/xhtml",tag);
    if(text!==undefined)element.textContent=text;
    return element;
  }
  mount() {
    if(this.panel?.isConnected)return;
    const home=this.document.querySelector(".customize-menu .home-section");
    if(!home)return;
    this.controls={};
    const panel=this.element("section");panel.id="sequoia-native-panel";
    panel.setAttribute("aria-label","Sequoia Eleven appearance");
    panel.append(this.element("h2","Sequoia Eleven"));
    const note=this.element("p","Colors and appearance apply throughout Firefox. Backgrounds and layout customize the new tab.");note.className="sequoia-note";panel.append(note);
    for(const [key,title,choices] of [
      ["palette","Colors",[["blue-hour","Blue Hour"],["fox-aurora","Fox Aurora"]]],
      ["mode","Appearance",[["system","Follow system"],["light","Light"],["dark","Dark"]]],
      ["background","Background",[["sequoia","Sequoia"],["firefox","Firefox wallpaper"],["image","My image"]]],
      ["layout","Layout",[["glass-studio","Glass Studio"],["original","Original"]]]
    ]) {
      const label=this.element("label",title),select=this.element("select");select.id="sequoia-"+key;
      for(const [value,text] of choices){const option=this.element("option",text);option.value=value;select.append(option);}
      label.append(select);panel.append(label);this.controls[key]=select;
    }
    const motionLabel=this.element("label","Gentle motion"),motion=this.element("input");motion.type="checkbox";motion.id="sequoia-motion";motionLabel.append(motion);panel.append(motionLabel);this.controls.motion=motion;
    const intensityLabel=this.element("label","Color intensity");intensityLabel.htmlFor="sequoia-intensity";
    this.output=this.element("output");intensityLabel.append(this.output);panel.append(intensityLabel);
    const intensity=this.element("input");intensity.type="range";intensity.min="25";intensity.max="100";intensity.id="sequoia-intensity";panel.append(intensity);this.controls.intensity=intensity;
    intensity.addEventListener("input",()=>this.output.textContent=intensity.value+"%");
    const actions=this.element("div");actions.className="sequoia-actions";
    this.imageButton=this.element("button","Choose image…");this.imageButton.type="button";this.imageButton.id="sequoia-choose-image";
    this.applyButton=this.element("button","Apply Sequoia changes");this.applyButton.type="button";this.applyButton.id="sequoia-apply";
    actions.append(this.imageButton,this.applyButton);panel.append(actions);
    this.status=this.element("p","Colors and backgrounds apply now. Layout changes need a Firefox restart.");this.status.className="sequoia-status";this.status.setAttribute("role","status");panel.append(this.status);
    this.controls.background.addEventListener("change",()=>this.updateAvailability());
    this.imageButton.addEventListener("click",()=>this.chooseImage());
    this.applyButton.addEventListener("click",()=>this.commit());
    this.panel=panel;this.fill();
    const appearance=home.querySelector(".appearance-section");
    if(appearance)appearance.after(panel);else home.append(panel);
  }
  fill() {
    if(!this.controls)return;
    for(const key of ["palette","mode","background","layout"])this.controls[key].value=this.settings[key];
    this.controls.motion.checked=this.settings.motion;this.controls.intensity.value=this.settings.intensity;this.output.textContent=this.settings.intensity+"%";
    this.updateAvailability();
  }
  updateAvailability() {
    const source=this.controls.background.value;
    this.controls.motion.disabled=source!=="sequoia";this.controls.intensity.disabled=source!=="sequoia";this.imageButton.hidden=source!=="image";
  }
  values() {
    const settings={};for(const key of ["palette","mode","background","layout"])settings[key]=this.controls[key].value;
    settings.motion=this.controls.motion.checked;settings.intensity=Number(this.controls.intensity.value);
    return settings;
  }
  async commit() {
    this.applyButton.disabled=true;this.status.textContent="Saving…";
    try {
      const settings=this.values();
      const result=await this.sendQuery("Sequoia:Save",settings);this.settings=result.settings;this.applyCSS(result.css);
      this.status.textContent=settings.layout!==this.startLayout?"Saved. Colors applied; restart Firefox to change the layout.":settings.background==="firefox"?"Saved. Choose a wallpaper using Firefox’s Wallpapers controls below.":"Saved and applied.";
    } catch(error) {this.status.textContent="Could not save: "+error.message;}
    finally {this.applyButton.disabled=false;}
  }
  async chooseImage() {
    this.imageButton.disabled=true;
    try {
      const result=await this.sendQuery("Sequoia:Image",this.values());
      if(result){this.settings=result.settings;this.applyCSS(result.css);this.fill();this.status.textContent="Image applied.";}
    }catch(error){this.status.textContent="Could not choose image: "+error.message;}
    finally{this.imageButton.disabled=false;}
  }
  didDestroy() {this.observer?.disconnect();this.panel=null;this.controls=null;}
}
