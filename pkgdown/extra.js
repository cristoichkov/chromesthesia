document.addEventListener("DOMContentLoaded", () => {
  const $ = id => document.getElementById(id);
  const add = (parent, tag, label = "", cls = "") => {
    const e = document.createElement(tag);
    e.textContent = label;
    if (cls) e.className = cls;
    parent.append(e);
    return e;
  };
  document.querySelectorAll(".navbar .nav-link").forEach(a => {
    if (a.origin === location.origin && a.pathname === location.pathname.replace(/\/$/, "/index.html"))
      a.setAttribute("aria-current", "page");
  });
  // pkgdown 2.1.1 registers "/" even when its online search box is absent.
  window.addEventListener("keydown", event => {
    if (event.key === "/" && !$("search-input") && !event.ctrlKey && !event.metaKey) {
      event.stopPropagation();
      if ($("album") && !event.target.matches("input,textarea,select,[contenteditable]")) {
        event.preventDefault();
        $("album").focus();
      }
    }
  }, true);
  const message = add(document.body, "div", "", "copy-result");
  message.setAttribute("role", "status");
  let hide;
  async function copy(value, source, label = value) {
    try {
      await navigator.clipboard.writeText(value);
      message.textContent = "Copied " + label;
    } catch {
      const data = document.createElement("textarea");
      data.value = value;
      data.setAttribute("aria-label", "Text to copy");
      source.after(data);
      data.select();
      let ok = false;
      try { ok = document.execCommand("copy"); } catch { /* manual fallback */ }
      if (ok) {
        data.remove();
        source.focus({preventScroll: true});
        message.textContent = "Copied " + label;
      } else {
        data.onblur = () => data.remove();
        message.textContent = "Text selected. Press Ctrl+C or ⌘C.";
      }
    }
    clearTimeout(hide);
    hide = setTimeout(() => { message.textContent = ""; }, 2600);
  }
  const action = (parent, value, cls, fn, title) => {
    const button = add(parent, "button", value, cls);
    button.type = "button";
    button.title = title;
    button.setAttribute("aria-label", title);
    button.onclick = () => fn(button);
    return button;
  };
  function parameterLink(album, method, n, paper = "light") {
    return "?" + new URLSearchParams({album, method, n, paper});
  }
  function call(album, method, n) {
    return 'chroma_palette("' + album + '", n = ' + n + ', method = "' + method + '")';
  }
  // WCAG relative luminance of an opaque 8-bit sRGB swatch.
  function luminance(hex) {
    const rgb = hex.slice(1).match(/../g).map(d => parseInt(d, 16) / 255)
      .map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
    return 0.2126*rgb[0] + 0.7152*rgb[1] + 0.0722*rgb[2];
  }
  function strip(grid, colors, pair = [], dark = false) {
    grid.style.setProperty("--n", colors.length);
    grid.style.setProperty("--half", Math.ceil(colors.length/2));
    grid.classList.toggle("many", colors.length > 8);
    grid.classList.toggle("wide", colors.length > 5);
    colors.forEach((hex, index) => {
      const pos = index + 1;
      const marked = pair.includes(pos);
      const lum = luminance(hex);
      const ratio = dark ? (lum + 0.05) / 0.05 : 1.05 / (lum + 0.05);
      const contrast = ratio.toFixed(2) + ":1";
      const label = "Color " + pos + ". Copy " + hex + (pair.length ?
        ". Contrast " + contrast + (marked ? ". Closest pair" : "") : "");
      const button = action(grid, "", "chip", b => copy(hex, b), label);
      const sample = add(button, "span", pair.length ? pos : "", "ink");
      sample.style.backgroundColor = hex;
      sample.style.color = lum > 0.179128785 ? "#000" : "#fff";
      add(button, "span", pair.length ? contrast : hex, "value");
      if (marked) button.classList.add("paired");
    });
  }
  if ($("spotlight")) {
    const records = $("features") ? JSON.parse($("features").textContent) :
      [{album:"Volta", artist:"Björk", year:2007, album_id:"bjork_volta",
        colors:["#D92D1B","#2F3E89","#DADDE0","#F3BB4F","#47BA60"]}];
    records.sort((a, b) => Number(b.album_id === "bjork_volta") - Number(a.album_id === "bjork_volta"));
    let ix = 0;
    function show() {
      const record = records[ix];
      $("record-name").replaceChildren();
      add($("record-name"), "strong", record.album);
      add($("record-name"), "span", record.artist + " · " + record.year + " · M05");
      $("feature-colors").replaceChildren();
      strip($("feature-colors"), record.colors);
      $("counter").textContent = (ix+1) + " / " + records.length;
      $("test").href = "articles/access.html" + parameterLink(record.album_id, "M05", 5);
    }
    document.querySelector(".flip").hidden = records.length < 2;
    $("previous").onclick = () => { ix = (ix + records.length - 1) % records.length; show(); };
    $("next").onclick = () => { ix = (ix + 1) % records.length; show(); };
    show();
  }
  const citation = document.querySelector(".template-citation-authors #main pre");
  if (citation) {
    action(citation.parentElement, "Copy BibTeX", "minor-action",
      b => copy(citation.textContent.trim(), b, "BibTeX"), "Copy BibTeX");
    const line = add(citation.parentElement, "p", "To cite the version installed in R, run ");
    add(line, "code", 'citation("chromesthesia")');
    line.append(".");
  }
  if (!$("catalog-data")) return;
  const {albums, sets} = JSON.parse($("catalog-data").textContent);
  const inspect = !!$("inspect");
  const names = ["RGB", "CIELAB", "Spatial", "Saliency", "Hybrid"];
  const methods = names.map((_, i) => "M0" + (i + 1));
  const params = new URLSearchParams(location.search);
  albums.forEach(a => $("album").add(new Option(a.artist + " · " + a.album, a.album_id)));
  methods.forEach((m, i) => $("method").add(new Option(m + " · " + names[i], m)));
  const sizes = inspect ? Array.from({length:11}, (_, i) => i + 2) : [5, 8, 12];
  sizes.forEach(n => $("size").add(new Option(n, n)));
  for (const [field, key, fallback] of [
    ["album", "album", inspect ? "bjork_volta" : ""],
    ["method", "method", "M05"], ["size", "n", inspect ? "5" : "8"],
    ["paper","paper","light"]
  ]) {
    const el = $(field);
    el.value = Array.from(el.options).some(o => o.value === params.get(key)) ? params.get(key) : fallback;
  }
  function render() {
    const m = $("method").value, n = $("size").value, id = $("album").value;
    const paper = $("paper").value, dark = paper === "dark";
    const query = parameterLink(id, m, n, paper);
    const album = albums.find(a => a.album_id === id);
    const grid = inspect ? $("views") : $("records");
    grid.replaceChildren();
    grid.classList.toggle("black", dark);
    if (location.protocol === "https:" || location.protocol === "http:")
      history.replaceState(null, "", query + location.hash);
    if (inspect) {
      const rows = sets[[id,m,n].join("/")];
      const labels = ["Original", "Protanopia", "Deuteranopia", "Tritanopia"];
      $("summary").textContent = album.album + " · " + m + " · " + n + " colors on " +
        (dark ? "black" : "white") + ([5,8,12].includes(+n) ? "" : " · Derived subset");
      rows.forEach((row,i) => {
        const card = add(grid, "div", "", "comparison");
        const header = add(card, "div", "", "simulation");
        add(header, "strong", labels[i]);
        add(header, "span", "Closest pair " + row.pair.join(" + ") + "  ·  ΔE₀₀ " + row.minimum.toFixed(2));
        strip(add(card,"div","","colors"), row.hex, row.pair, dark);
      });
      const code = 'library(chromesthesia)\np <- ' + call(id,m,n) +
        '\nchroma_check(p, simulate = TRUE)\ncolorspace::contrast_ratio(p, "' + (dark ? "#000000" : "#FFFFFF") + '")';
      $("check-example").replaceChildren();
      const box = add($("check-example"), "div", "", "example");
      add(box, "strong", "Your selection");
      add(box, "pre", code);
      action(box, "Copy R code", "minor-action", b => copy(code, b, "R code"), "Copy code for the selected palette");
      add($("check-example"), "p", "Worked example with five colors from Volta on white");
      return;
    }
    const many = !album;
    const list = many ? albums : [album];
    $("summary").textContent = list.length + (many ? " albums" : " album") + " · " + m + " · " + n + " colors each";
    for (const a of list) {
      const card = add(grid,"div","","record");
      const head = add(card, "div", "", "record-head");
      const meta = add(head,"div");
      add(meta, "div", a.artist + "  /  " + a.year,"eyebrow");
      add(meta, "h3", a.album);
      const url = "access.html" + parameterLink(a.album_id, m, n, paper);
      add(head, "a", "Check contrast →").href = url;
      strip(add(card, "div", "", "colors"), sets[[a.album_id, m, n].join("/")]);
      const code = call(a.album_id, m, n);
      const line = add(card, "div", "", "record-links");
      add(line, "code", code);
      action(line, "Copy R code", "minor-action", b => copy(code, b, "R code for " + a.album), "Copy R code for " + a.album);
      if (!many) {
        add(card, "h4", "Compare the five methods");
        for (const key of methods) {
          const row = add(card, "div", "", "compare-row");
          add(row, "strong", key);
          strip(add(row, "div", "", "colors"), sets[[a.album_id,key,n].join("/")]);
        }
      }
    }
  }
  ($("inspect") || $("crate")).addEventListener("change", render);
  render();
});
