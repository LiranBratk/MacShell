const WHATSAPP = "https://web.whatsapp.com/";

async function openInMain(url) {
  try {
    const reply = await chrome.runtime.sendNativeMessage("macshell.whatsapp_links", { url });
    if (!reply.ok) throw new Error(reply.error);
  } catch (error) {
    console.error(error);
    chrome.tabs.create({ url }); // better in the wrong profile than not at all
  }
}

chrome.runtime.onMessage.addListener((message) => {
  openInMain(message.url);
});

// Links that did not go through content.js: opened by WhatsApp's own code, or from the right-click menu.
chrome.webNavigation.onCreatedNavigationTarget.addListener(async ({ sourceTabId, tabId, url }) => {
  if (!/^https?:/.test(url) || url.startsWith(WHATSAPP)) return;
  const source = await chrome.tabs.get(sourceTabId);
  if (!source.url?.startsWith(WHATSAPP)) return;
  chrome.tabs.remove(tabId);
  openInMain(url);
});
