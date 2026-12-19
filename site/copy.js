for (const button of document.querySelectorAll("[data-copy]")) {
  let reset;
  button.addEventListener("click", async () => {
    const code = document.getElementById(button.dataset.copy);
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = "Copied";
    } catch {
      // Selected, so ⌘C copies it by hand.
      getSelection().selectAllChildren(code);
      button.textContent = "Failed";
    }
    clearTimeout(reset);
    reset = setTimeout(() => (button.textContent = "Copy"), 1600);
  });
}
