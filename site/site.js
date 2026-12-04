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

const valuesFilter = document.querySelector("#value-filter");

if (valuesFilter) {
  const input = valuesFilter.querySelector("input");
  const summary = valuesFilter.querySelector("[role='status']");
  const groups = [...document.querySelectorAll("[data-value-group]")].map((group) => ({
    group,
    rows: [...group.querySelectorAll("tbody tr")],
  }));

  valuesFilter.hidden = false;
  input.addEventListener("input", () => {
    const query = input.value.trim().toLowerCase();
    let matches = 0;

    for (const { group, rows } of groups) {
      let visibleRows = 0;
      for (const row of rows) {
        row.hidden = !row.textContent.toLowerCase().includes(query);
        if (!row.hidden) visibleRows += 1;
      }
      group.hidden = visibleRows === 0;
      matches += visibleRows;
    }
    summary.textContent = query ? `${matches} matching settings` : "";
  });
}
