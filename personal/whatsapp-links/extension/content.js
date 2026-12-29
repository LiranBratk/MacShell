// A click on a link in a chat goes to the main profile, without a window opening here first.
// Bubble phase on window: WhatsApp's own handlers run before this. What they handle themselves (group invites, the warning about a
// suspicious link) is left alone; a window they open anyway is caught in background.js.
function onClick(event) {
  if (event.defaultPrevented || event.button === 2) return;
  const link = event.target instanceof Element && event.target.closest("a[href]");
  if (!link || !/^https?:$/.test(link.protocol) || link.hostname === location.hostname || link.hasAttribute("download")) return;
  event.preventDefault();
  chrome.runtime.sendMessage({ url: link.href });
}
window.addEventListener("click", onClick);
window.addEventListener("auxclick", onClick);
