/* I've Moved product site — store status strip + soft language offer.
 * No analytics here; see analytics.js (consent-gated).
 */
(function () {
  "use strict";

  var STATUS_URL = "/store-status.php";
  var SELF = document.currentScript;
  var LANG_KEY = "ivemoved-lang-offer-dismissed";

  function $(sel, root) {
    return (root || document).querySelector(sel);
  }

  function $$(sel, root) {
    return Array.prototype.slice.call((root || document).querySelectorAll(sel));
  }

  function fillStatus(data) {
    var root = $("#store-status");
    if (!root || !data || !data.stores) return;

    var labels = {
      listed: root.getAttribute("data-label-listed") || "Listed",
      coming: root.getAttribute("data-label-coming") || "Coming soon",
      notListed: root.getAttribute("data-label-not-listed") || "Not listed yet",
      version: root.getAttribute("data-label-version") || "Version {version}",
      error: root.getAttribute("data-label-error") || "Could not check right now",
    };

    $$("[data-store]", root).forEach(function (el) {
      var id = el.getAttribute("data-store");
      var store = null;
      for (var i = 0; i < data.stores.length; i++) {
        if (data.stores[i].id === id) {
          store = data.stores[i];
          break;
        }
      }
      var badge = $(".store-badge", el);
      var meta = $(".store-meta", el);
      if (!store) {
        if (meta) meta.textContent = labels.error;
        el.classList.add("is-unknown");
        if (badge) {
          badge.setAttribute("aria-disabled", "true");
          badge.removeAttribute("href");
        }
        return;
      }
      if (store.error && !store.listed) {
        if (meta) meta.textContent = labels.error;
        el.classList.add("is-unknown");
        return;
      }
      if (store.listed) {
        el.classList.add("is-listed");
        el.classList.remove("is-unlisted");
        var ver = store.version
          ? labels.version.replace("{version}", store.version)
          : labels.listed;
        if (meta) meta.textContent = ver;
        if (badge && store.url && !badge.getAttribute("href")) {
          /* keep campaign href from markup */
        }
      } else {
        el.classList.add("is-unlisted");
        el.classList.remove("is-listed");
        if (meta) meta.textContent = labels.notListed;
        /* Footer: an unlisted store stays named but is not a link. */
        var foot = $('[data-foot-store="' + id + '"]');
        var footLink = foot && $("a", foot);
        if (footLink) {
          var plain = document.createElement("span");
          plain.textContent = footLink.textContent + " \u00b7 " + labels.notListed;
          plain.className = "foot-unlisted";
          foot.replaceChild(plain, footLink);
        }
        if (badge) {
          badge.classList.add("is-disabled");
          badge.setAttribute("aria-disabled", "true");
          badge.addEventListener("click", function (e) {
            e.preventDefault();
          });
        }
      }
    });
  }

  /* Pages without store cards (privacy, terms, contact) still carry the
   * footer's store list: name an unlisted store without linking it. */
  function fillFooterOnly(data) {
    if (!data || !data.stores) return;
    var list = $("[data-label-not-listed]");
    var notListed = (list && list.getAttribute("data-label-not-listed")) || "Not listed yet";
    data.stores.forEach(function (store) {
      if (store.listed || store.error) return;
      var foot = $('[data-foot-store="' + store.id + '"]');
      var footLink = foot && $("a", foot);
      if (!footLink) return;
      var plain = document.createElement("span");
      plain.textContent = footLink.textContent + " \u00b7 " + notListed;
      plain.className = "foot-unlisted";
      foot.replaceChild(plain, footLink);
    });
  }

  function loadStatus() {
    var root = $("#store-status");
    if (!root) {
      if (!$("[data-foot-store]")) return;
      fetch(STATUS_URL, { credentials: "same-origin", cache: "no-cache" })
        .then(function (r) { return r.ok ? r.json() : null; })
        .then(fillFooterOnly)
        .catch(function () {});
      return;
    }
    fetch(STATUS_URL, { credentials: "same-origin", cache: "no-cache" })
      .then(function (r) {
        if (!r.ok) throw new Error("status " + r.status);
        return r.json();
      })
      .then(fillStatus)
      .catch(function () {
        $$("[data-store] .store-meta", root).forEach(function (el) {
          el.textContent =
            root.getAttribute("data-label-error") || "Could not check right now";
        });
      });
  }

  /* Screenshot viewer: the step images link to the full-size file, which
   * left visitors on a bare image with no way back. Open it in a dialog
   * instead, closed by the button, Esc, a click outside the image, or Back.
   * Without dialog support the plain link still works. */
  function setupViewer() {
    var frames = $$('a.frame[href$=".webp"]');
    if (!frames.length || typeof HTMLDialogElement !== "function") return;
    var label = (SELF && SELF.getAttribute("data-label-close")) || "Close";
    var dlg = document.createElement("dialog");
    dlg.className = "shot-viewer";
    var btn = document.createElement("button");
    btn.type = "button";
    btn.className = "shot-close";
    btn.setAttribute("aria-label", label);
    btn.title = label;
    btn.textContent = "\u00d7";
    var img = document.createElement("img");
    img.alt = "";
    dlg.appendChild(btn);
    dlg.appendChild(img);
    document.body.appendChild(dlg);
    var opener = null;

    btn.addEventListener("click", function () { dlg.close(); });
    dlg.addEventListener("click", function (e) {
      if (e.target !== img && e.target !== btn) dlg.close();
    });
    dlg.addEventListener("close", function () {
      if (history.state && history.state.ivemovedShot) history.back();
      img.src = "";
      if (opener) opener.focus();
    });
    window.addEventListener("popstate", function () {
      if (dlg.open) dlg.close();
    });

    frames.forEach(function (a) {
      a.addEventListener("click", function (e) {
        if (e.ctrlKey || e.metaKey || e.shiftKey || e.button !== 0) return;
        e.preventDefault();
        opener = a;
        var thumb = a.querySelector("img");
        img.src = a.getAttribute("href");
        img.alt = thumb ? thumb.alt : "";
        dlg.showModal();
        btn.focus();
        try { history.pushState({ ivemovedShot: true }, ""); } catch (err) { /* ignore */ }
      });
    });
  }

  function mapNavLang(nav) {
    if (!nav) return null;
    var raw = String(nav).toLowerCase().replace(/_/g, "-");
    var primary = raw.split("-")[0];
    var aliases = {
      "zh-cn": "zh-hans",
      "zh-sg": "zh-hans",
      "zh-tw": "zh-hant",
      "zh-hk": "zh-hant",
      "zh-mo": "zh-hant",
      nb: "nb",
      "nn": "nb",
      "no": "nb",
      "pt-br": "pt",
      "pt-pt": "pt",
      "en": "en-us",
      "en-gb": "en-us",
      "en-us": "en-us",
    };
    if (aliases[raw]) return aliases[raw];
    if (raw.indexOf("zh-hans") === 0) return "zh-hans";
    if (raw.indexOf("zh-hant") === 0) return "zh-hant";
    if (aliases[primary]) return aliases[primary];
    return primary;
  }

  function softLangOffer() {
    var offer = $("#lang-offer");
    if (!offer) return;
    var current = document.documentElement.getAttribute("data-locale") || "en-us";
    var preferred = mapNavLang(navigator.language || (navigator.languages && navigator.languages[0]));
    if (!preferred || preferred === current) {
      offer.hidden = true;
      return;
    }
    try {
      if (localStorage.getItem(LANG_KEY) === preferred + ">" + current) {
        offer.hidden = true;
        return;
      }
    } catch (e) { /* private mode */ }

    var link = offer.querySelector("[data-lang-target]");
    var stay = offer.querySelector("[data-lang-stay]");
    var nameEl = offer.querySelector("[data-lang-name]");
    var meta = null;
    try {
      meta = JSON.parse(offer.getAttribute("data-locales") || "{}");
    } catch (e2) {
      meta = {};
    }
    var target = meta[preferred];
    if (!target || !target.href) {
      offer.hidden = true;
      return;
    }
    if (nameEl) nameEl.textContent = target.name || preferred;
    if (link) {
      link.href = target.href;
      var tmpl = link.getAttribute("data-tmpl") || "View in {language}";
      link.textContent = tmpl.replace("{language}", target.name || preferred);
    }
    offer.hidden = false;
    if (stay) {
      stay.addEventListener("click", function () {
        try {
          localStorage.setItem(LANG_KEY, preferred + ">" + current);
        } catch (e3) { /* private mode */ }
        offer.hidden = true;
      });
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", function () {
      loadStatus();
      softLangOffer();
      setupViewer();
    });
  } else {
    loadStatus();
    softLangOffer();
    setupViewer();
  }
})();
