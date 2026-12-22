// The site's other Download buttons land here with ?download, so one click fetches the disk image and
// shows the steps. A phone keeps the steps only.
if (new URLSearchParams(location.search).has("download") && navigator.platform.startsWith("Mac")) {
  // Dropped first, so a reload or Back doesn't download again.
  history.replaceState(null, "", location.pathname + location.hash);
  document.getElementById("started").textContent =
    "Your download is starting. If it doesn’t, choose Download for Mac.";
  // The download's navigation cancels the browser's own jump to the steps.
  document.getElementById("disk-image").scrollIntoView();
  location.assign(document.getElementById("dmg").href);
}
