const state = {
  files: [],
  selected: new Set(),
  importing: false,
  loading: false,
};

const elements = {
  importDir: document.querySelector("#import-dir"),
  manifestPath: document.querySelector("#manifest-path"),
  scaleFactor: document.querySelector("#scale-factor"),
  refreshButton: document.querySelector("#refresh-button"),
  selectAllButton: document.querySelector("#select-all-button"),
  clearButton: document.querySelector("#clear-button"),
  importButton: document.querySelector("#import-button"),
  statusLine: document.querySelector("#status-line"),
  fileCount: document.querySelector("#file-count"),
  selectedCount: document.querySelector("#selected-count"),
  filesGrid: document.querySelector("#files-grid"),
  resultsList: document.querySelector("#results-list"),
  resultSummary: document.querySelector("#result-summary"),
  fileCardTemplate: document.querySelector("#file-card-template"),
  resultItemTemplate: document.querySelector("#result-item-template"),
};

elements.refreshButton.addEventListener("click", () => {
  loadFiles();
});

elements.selectAllButton.addEventListener("click", () => {
  state.selected = new Set(state.files.map((file) => file.name));
  renderFiles();
});

elements.clearButton.addEventListener("click", () => {
  state.selected.clear();
  renderFiles();
});

elements.importButton.addEventListener("click", async () => {
  await importSelection();
});

loadFiles();

async function loadFiles() {
  setBusy(true, "Lade Dateien aus dem Import-Ordner...");

  try {
    const response = await fetch("/api/files");
    if (!response.ok) {
      throw new Error(`Dateiliste konnte nicht geladen werden (${response.status}).`);
    }

    const payload = await response.json();
    state.files = Array.isArray(payload.files) ? payload.files : [];

    const validNames = new Set(state.files.map((file) => file.name));
    state.selected = new Set([...state.selected].filter((name) => validNames.has(name)));

    elements.importDir.textContent = payload.importDir ?? "assets/import";
    elements.manifestPath.textContent =
      payload.manifestPath ?? "assets/data/coloring_pages.json";

    if (!state.files.length) {
      elements.statusLine.textContent =
        "Keine PNGs in assets/import gefunden. Lege zuerst neue Dateien dort ab.";
    } else {
      elements.statusLine.textContent =
        "Bilder geladen. Du kannst jetzt eine Auswahl importieren.";
    }

    renderFiles();
  } catch (error) {
    elements.statusLine.textContent = getErrorMessage(error);
    elements.filesGrid.innerHTML = "";
    elements.fileCount.textContent = "0 PNGs";
    updateSelectionCount();
  } finally {
    setBusy(false);
  }
}

function renderFiles() {
  elements.filesGrid.innerHTML = "";

  if (!state.files.length) {
    const empty = document.createElement("p");
    empty.className = "empty-state";
    empty.textContent = "Noch keine importierbaren PNGs gefunden.";
    elements.filesGrid.append(empty);
    elements.fileCount.textContent = "0 PNGs";
    updateSelectionCount();
    updateImportButton();
    return;
  }

  const fragment = document.createDocumentFragment();

  for (const file of state.files) {
    const node = elements.fileCardTemplate.content.firstElementChild.cloneNode(true);
    const checkbox = node.querySelector(".file-checkbox");
    const image = node.querySelector(".preview-image");
    const fileName = node.querySelector(".file-name");
    const fileTitle = node.querySelector(".file-title");
    const fileSize = node.querySelector(".file-size");
    const fileId = node.querySelector(".file-id");
    const importedBadge = node.querySelector(".imported-badge");

    const isSelected = state.selected.has(file.name);
    checkbox.checked = isSelected;
    node.classList.toggle("selected", isSelected);
    image.src = `${file.previewUrl}?t=${encodeURIComponent(file.modifiedAt)}`;
    image.alt = file.title;
    fileName.textContent = file.name;
    fileTitle.textContent = file.title;
    fileSize.textContent = formatBytes(file.sizeBytes);
    fileId.textContent = file.id;
    importedBadge.hidden = !file.alreadyImported;

    checkbox.addEventListener("change", () => {
      if (checkbox.checked) {
        state.selected.add(file.name);
      } else {
        state.selected.delete(file.name);
      }
      renderFiles();
    });

    fragment.append(node);
  }

  elements.filesGrid.append(fragment);
  elements.fileCount.textContent = `${state.files.length} PNG${state.files.length === 1 ? "" : "s"}`;
  updateSelectionCount();
  updateImportButton();
}

async function importSelection() {
  if (!state.selected.size || state.importing) {
    return;
  }

  const scaleFactor = Number(elements.scaleFactor.value);
  if (!Number.isFinite(scaleFactor) || scaleFactor <= 0) {
    elements.statusLine.textContent = "Der Skalierungsfaktor muss größer als 0 sein.";
    return;
  }

  setBusy(true, `Importiere ${state.selected.size} Datei${state.selected.size === 1 ? "" : "en"}...`);
  state.importing = true;
  updateImportButton();

  try {
    const response = await fetch("/api/import", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        files: [...state.selected],
        scaleFactor,
      }),
    });

    if (!response.ok) {
      throw new Error(await readErrorMessage(response));
    }

    const payload = await response.json();
    renderResults(payload.results ?? []);

    const successCount = (payload.results ?? []).filter(
      (item) => item.status === "imported",
    ).length;

    const completionMessage =
      `${successCount} von ${state.selected.size} Datei${state.selected.size === 1 ? "" : "en"} importiert.`;

    await loadFiles();
    elements.statusLine.textContent = completionMessage;
  } catch (error) {
    elements.statusLine.textContent = getErrorMessage(error);
  } finally {
    state.importing = false;
    setBusy(false);
    updateImportButton();
  }
}

function renderResults(results) {
  elements.resultsList.innerHTML = "";

  if (!results.length) {
    elements.resultsList.className = "results-list empty-state";
    elements.resultsList.textContent = "Noch keine Ergebnisse.";
    elements.resultSummary.textContent = "Noch kein Import";
    return;
  }

  elements.resultsList.className = "results-list";

  let successCount = 0;
  let errorCount = 0;

  for (const result of results) {
    const node = elements.resultItemTemplate.content.firstElementChild.cloneNode(true);
    const resultName = node.querySelector(".result-name");
    const resultStatus = node.querySelector(".result-status");
    const resultMessage = node.querySelector(".result-message");

    resultName.textContent = result.name;

    if (result.status === "imported") {
      successCount += 1;
      resultStatus.textContent = "Importiert";
      resultStatus.classList.add("badge-success");
      resultMessage.textContent =
        `${result.title} (${result.manifestId})\n` +
        `${result.regionCount} Regionen\n` +
        `${result.replacedExistingEntry ? "Manifest aktualisiert" : "Manifest ergänzt"}\n` +
        `${result.outputSvgPath}\n${result.outputOverlayPath}`;
    } else {
      errorCount += 1;
      resultStatus.textContent = "Fehler";
      resultStatus.classList.add("badge-danger");
      resultMessage.textContent = result.error ?? "Unbekannter Fehler";
    }

    elements.resultsList.append(node);
  }

  elements.resultSummary.textContent =
    `${successCount} ok${errorCount ? `, ${errorCount} Fehler` : ""}`;
}

function updateSelectionCount() {
  elements.selectedCount.textContent = String(state.selected.size);
}

function updateImportButton() {
  elements.importButton.disabled =
    !state.selected.size || state.importing || state.loading;
}

function setBusy(isBusy, message = "") {
  state.loading = isBusy;
  elements.refreshButton.disabled = isBusy;
  elements.selectAllButton.disabled = isBusy;
  elements.clearButton.disabled = isBusy;
  elements.scaleFactor.disabled = isBusy;
  updateImportButton();
  if (message) {
    elements.statusLine.textContent = message;
  }
}

function formatBytes(value) {
  const size = Number(value);
  if (!Number.isFinite(size) || size < 1024) {
    return `${Math.max(0, Math.round(size || 0))} B`;
  }
  if (size < 1024 * 1024) {
    return `${(size / 1024).toFixed(1)} KB`;
  }
  return `${(size / (1024 * 1024)).toFixed(1)} MB`;
}

async function readErrorMessage(response) {
  try {
    const payload = await response.json();
    if (payload && typeof payload.error === "string" && payload.error.trim()) {
      return payload.error;
    }
  } catch (_) {
  }

  return `Import fehlgeschlagen (${response.status}).`;
}

function getErrorMessage(error) {
  if (error instanceof Error && error.message) {
    return error.message;
  }
  return String(error);
}
