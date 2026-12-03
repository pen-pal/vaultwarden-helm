const status = document.querySelector("#copy-status");

if (navigator.clipboard?.writeText) {
  for (const button of document.querySelectorAll("[data-copy]")) {
    const snippet = document.getElementById(button.dataset.copy);
    if (!snippet) continue;
    button.hidden = false;
    button.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(snippet.textContent);
        button.textContent = "Copied";
        status.textContent = "Commands copied.";
      } catch {
        button.textContent = "Copy";
        status.textContent = "Clipboard unavailable. Select and copy the commands.";
      }
    });
  }
}
