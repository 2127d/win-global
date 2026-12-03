export function start() {
  ChromeUtils.importESModule("resource://sequoia-native-panel/SequoiaNativeParent.sys.mjs")
    .initializeBrowserPalette().catch(error=>Cu.reportError("Sequoia browser palette: "+error));
  ChromeUtils.registerWindowActor("SequoiaNative", {
    parent: { esModuleURI: "resource://sequoia-native-panel/SequoiaNativeParent.sys.mjs" },
    child: {
      esModuleURI: "resource://sequoia-native-panel/SequoiaNativeChild.sys.mjs",
      events: { DOMContentLoaded: {}, pageshow: {} }
    },
    matches: ["about:newtab", "about:home"],
    allFrames: false,
    remoteTypes: ["privilegedabout"]
  });
}
