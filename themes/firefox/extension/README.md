# Sequoia Eleven new-tab extension trial

This is option 2, separate from the native Firefox theme and settings window.
It includes working Glass Studio, Appearance Shelf and Personal Dashboard
layouts; live light/dark/system colors; Blue Hour/Fox Aurora; image backgrounds;
motion/intensity controls; Firefox frequent sites with their favicons; default
engine search; local clock, focus timer, checklist and a personal reading list.

It does not embed Firefox's native weather, widget catalog, stories or wallpaper
catalog. Your native new-tab settings are untouched. It does not change browser
toolbar icons. No telemetry, content scripts or remote widget feeds are included.
The storage, topSites and search permissions support those features. Images,
checklists and settings stay in extension-local storage. Clicking links or searching
uses the browser normally; site favicons may use their existing HTTPS URLs.

For the trial, open `about:debugging#/runtime/this-firefox`, choose **Load Temporary
Add-on**, and select `manifest.json` in this directory. Open a new tab and choose
**Customize**. This development extension is unsigned; a permanent distributable
build needs Mozilla signing. Do not disable Firefox's signature verification.
Remove the temporary add-on or restart Firefox to return to the native page.
Temporary-addon data can be removed with the trial, so don't use it for important
notes. See Mozilla's [temporary installation guide](https://extensionworkshop.com/documentation/develop/temporary-installation-in-firefox/).

The Firefox logo asset is copied unchanged from the installed Firefox browser;
Firefox and its logo are Mozilla trademarks. This project is not a Mozilla product.
