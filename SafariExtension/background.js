let menuInitialized = false;
function installMenu() {
    if (menuInitialized) return;
    menuInitialized = true;
    return browser.contextMenus.removeAll().then(() => {
        browser.contextMenus.create({ id: "filmpeek", title: "\u5f71\u5206\u5feb\u67e5", contexts: ["selection"] });
    }).catch(() => {
        menuInitialized = false;
        console.warn("FilmPeek could not initialize its menu.");
    });
}
// Safari can reload a development build without sending onInstalled again.
// Recreate the single item whenever its nonpersistent background page starts.
installMenu();
browser.runtime.onInstalled.addListener(installMenu);
browser.runtime.onStartup.addListener(installMenu);
browser.contextMenus.onClicked.addListener(async (info) => {
    if (info.menuItemId !== "filmpeek") return;
    const title = (info.selectionText || "").trim();
    if (!title || [...title].length > 120) return;
    await browser.runtime.sendNativeMessage("com.yaooop.FilmPeek", { action: "lookup", title });
});
